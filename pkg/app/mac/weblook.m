// A hidden WKWebView of its own. It waits for a local page to settle, then photographs it.
#import <AppKit/AppKit.h>
#import <ImageIO/ImageIO.h>
#import <QuartzCore/QuartzCore.h>
#import <Security/Security.h>
#import <WebKit/WebKit.h>
#import <objc/message.h>
#include <math.h>
#include <stdint.h>
#include <stdatomic.h>
#include <string.h>

#ifndef HADES_ACCOUNTS_PORT
#define HADES_ACCOUNTS_PORT 4400
#endif

extern bool hades_webview_closing(void);

static const double LOOK_HEIGHT = 900.0;
static const double LOOK_MAX_SIDE = 1568.0;
static const double LOOK_SETTLE_MS = 300.0;
static const double LOOK_EXTRA_MS = 5000.0;
static const double LOOK_TOTAL_S = 20.0;

@class HadesLookShot;
static NSLock *g_look_lock = nil;
static NSLock *g_current_lock = nil;
static HadesLookShot *g_current = nil;
static WKContentRuleList *g_look_rules = nil;
static BOOL g_look_rules_asked = NO;

static void hades_look_init_locks(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        g_look_lock = [[NSLock alloc] init];
        g_current_lock = [[NSLock alloc] init];
    });
}

static BOOL hades_look_local_url(NSURL *url) {
    if (!url || !url.scheme || !url.host) return NO;
    NSString *scheme = url.scheme.lowercaseString;
    if (!([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"])) return NO;
    if (url.user || url.password) return NO;
    if (url.port && url.port.integerValue == HADES_ACCOUNTS_PORT) return NO;
    NSString *host = url.host.lowercaseString;
    return [host isEqualToString:@"localhost"] || [host isEqualToString:@"127.0.0.1"]
        || [host isEqualToString:@"::1"] || [host isEqualToString:@"[::1]"];
}

static BOOL hades_look_url_allowed(NSURL *url, BOOL subframe) {
    if (!url || !url.scheme) return NO;
    NSString *scheme = url.scheme.lowercaseString;
    if ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) return hades_look_local_url(url);
    if (!subframe) return NO;
    if ([scheme isEqualToString:@"about"]) {
        NSString *whole = url.absoluteString.lowercaseString;
        return [whole isEqualToString:@"about:blank"] || [whole isEqualToString:@"about:srcdoc"];
    }
    return [scheme isEqualToString:@"blob"] || [scheme isEqualToString:@"data"];
}

static NSString *hades_look_script(void) {
    static NSString *script = nil;
    if (script) return script;
    script = [@[
        @"(function () {",
        @"  if (window.__hadesLookReady) return; window.__hadesLookReady = true;",
        @"  var errors = [];",
        @"  function add(value) {",
        @"    if (errors.length >= 20) return;",
        @"    var text = '';",
        @"    try { text = String(value); } catch (e) { text = 'Error'; }",
        @"    if (!text) text = 'Error';",
        @"    errors.push(text.slice(0, 300));",
        @"  }",
        @"  window.__hadesLookErrors = errors; window.__hadesLookLastChange = Date.now();",
        @"  try {",
        @"    var observer = new MutationObserver(function () { window.__hadesLookLastChange = Date.now(); });",
        @"    observer.observe(document, { childList: true, subtree: true, attributes: true, characterData: true });",
        @"  } catch (e) {}",
        @"  window.addEventListener('error', function (event) {",
        @"    try {",
        @"      if (event && event.target && event.target !== window && event.target !== document) return;",
        @"      var message = event && event.message ? event.message : 'Script error';",
        @"      add(message);",
        @"    } catch (e) {}",
        @"  }, true);",
        @"  window.addEventListener('unhandledrejection', function (event) {",
        @"    try {",
        @"      var reason = event ? event.reason : 'Unhandled rejection';",
        @"      var message = reason && reason.message ? reason.message : String(reason);",
        @"      add(message);",
        @"    } catch (e) { add('Unhandled rejection'); }",
        @"  }, true);",
        @"  try {",
        @"    var original = console.error;",
        @"    console.error = function () {",
        @"      var parts = [];",
        @"      for (var i = 0; i < arguments.length; i++) {",
        @"        var arg = arguments[i];",
        @"        try { parts.push(typeof arg === 'string' ? arg : String(arg)); } catch (e) { parts.push('[object]'); }",
        @"      }",
        @"      add(parts.join(' '));",
        @"      return original.apply(console, arguments);",
        @"    };",
        @"  } catch (e) {}",
        @"})();"
    ] componentsJoinedByString:@"\n"];
    return script;
}

static NSString *hades_look_poll_script(void) {
    return @"(function(){var last=window.__hadesLookLastChange||0;var now=Date.now();var count=0;try{if(document.getAnimations){var list=document.getAnimations();for(var i=0;i<list.length;i++){var p=list[i].playState;if(p==='running'||p==='pending')count++;}}}catch(e){}return JSON.stringify({ready:String(document.readyState),idle:now-last,anims:count});})()";
}

static NSString *hades_look_read_script(void) {
    return @"(function(){var text='';try{text=String((document.body&&document.body.innerText)||'');}catch(e){}var errs=[];try{var raw=window.__hadesLookErrors;if(raw&&raw.length){for(var i=0;i<raw.length&&errs.length<20;i++){try{errs.push(String(raw[i]));}catch(e){}}}}catch(e){}return JSON.stringify({text:text,errors:errs});})()";
}

static NSString *hades_look_cut(NSString *s, NSUInteger max_chars) {
    if (!s || max_chars == 0) return @"";
    if (s.length <= max_chars) return s;
    NSUInteger count = 0;
    NSUInteger end = 0;
    while (end < s.length && count < max_chars) {
        NSRange r = [s rangeOfComposedCharacterSequenceAtIndex:end];
        if (r.length == 0) break;
        end = NSMaxRange(r);
        count += 1;
    }
    return [s substringToIndex:end];
}

static NSString *hades_look_error_sentence(NSError *error) {
    if (!error) return @"The page could not be opened.";
    if ([error.domain isEqualToString:NSURLErrorDomain]) {
        switch (error.code) {
            case NSURLErrorCannotFindHost:
            case NSURLErrorCannotConnectToHost:
            case NSURLErrorNetworkConnectionLost:
            case NSURLErrorNotConnectedToInternet:
                return @"Nothing answers at that address. Is the server running?";
            case NSURLErrorDNSLookupFailed:
                return @"That address could not be found.";
            case NSURLErrorSecureConnectionFailed:
            case NSURLErrorServerCertificateHasBadDate:
            case NSURLErrorServerCertificateUntrusted:
            case NSURLErrorServerCertificateHasUnknownRoot:
            case NSURLErrorServerCertificateNotYetValid:
            case NSURLErrorClientCertificateRejected:
                return @"The connection to that address is not secure.";
            default:
                break;
        }
    }
    return @"The page could not be opened.";
}

static NSData *hades_look_jpeg(NSImage *image) {
    if (!image) return nil;
    CGImageRef source = [image CGImageForProposedRect:NULL context:NULL hints:NULL];
    if (!source) return nil;
    size_t sw = CGImageGetWidth(source);
    size_t sh = CGImageGetHeight(source);
    if (!sw || !sh) return nil;
    double scale = 1.0;
    size_t longest = sw > sh ? sw : sh;
    if ((double)longest > LOOK_MAX_SIDE) scale = LOOK_MAX_SIDE / (double)longest;
    size_t dw = (size_t)llround((double)sw * scale);
    size_t dh = (size_t)llround((double)sh * scale);
    if (!dw) dw = 1;
    if (!dh) dh = 1;
    if (dw > (size_t)LOOK_MAX_SIDE) dw = (size_t)LOOK_MAX_SIDE;
    if (dh > (size_t)LOOK_MAX_SIDE) dh = (size_t)LOOK_MAX_SIDE;
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(NULL, dw, dh, 8, 0, space,
        kCGBitmapByteOrder32Big | kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!ctx) return nil;
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 1.0);
    CGContextFillRect(ctx, CGRectMake(0.0, 0.0, (double)dw, (double)dh));
    CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
    CGContextDrawImage(ctx, CGRectMake(0.0, 0.0, (double)dw, (double)dh), source);
    CGImageRef scaled = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    if (!scaled) return nil;
    NSMutableData *data = [NSMutableData data];
    CGImageDestinationRef dest = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)data,
        CFSTR("public.jpeg"), 1, NULL);
    if (!dest) { CGImageRelease(scaled); return nil; }
    NSDictionary *props = @{(__bridge NSString *)kCGImageDestinationLossyCompressionQuality: @0.8};
    CGImageDestinationAddImage(dest, scaled, (__bridge CFDictionaryRef)props);
    BOOL ok = CGImageDestinationFinalize(dest);
    CFRelease(dest);
    CGImageRelease(scaled);
    return ok ? data : nil;
}

static uint64_t hades_look_write_error(uint8_t *out, uint64_t cap, NSString *why) {
    if (!out || cap == 0) return 0ULL;
    NSDictionary *reply = @{@"ok": @NO, @"why": why ?: @"The picture could not be taken."};
    NSData *data = [NSJSONSerialization dataWithJSONObject:reply options:0 error:NULL];
    if (!data || data.length > cap) return 0ULL;
    memcpy(out, data.bytes, data.length);
    return (uint64_t)data.length;
}

@interface HadesLookWindow : NSWindow
@end
@implementation HadesLookWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@interface HadesLookShot : NSObject <WKNavigationDelegate, WKUIDelegate> {
@public
    dispatch_semaphore_t done;
    NSURL *startURL;
    NSUInteger widthPoints;
    NSWindow *window;
    WKWebView *hiddenView;
    BOOL finished;
    BOOL signaled;
    BOOL shooting;
    NSInteger generation;
    NSData *jpegData;
    NSString *textResult;
    NSArray<NSString *> *errorsResult;
    NSString *errorResult;
}
- (void)start;
- (void)finishWithError:(NSString *)why;
- (void)finishWithJPEG:(NSData *)jpeg text:(NSString *)text errors:(NSArray<NSString *> *)errors;
- (void)cancelForClose;
@end

@implementation HadesLookShot
- (instancetype)init {
    self = [super init];
    if (self) done = dispatch_semaphore_create(0);
    return self;
}

- (void)cleanUp {
    if (hiddenView) {
        hiddenView.navigationDelegate = nil;
        hiddenView.UIDelegate = nil;
        [hiddenView stopLoading];
        [hiddenView removeFromSuperview];
        hiddenView = nil;
    }
    if (window) {
        window.contentView = nil;
        [window orderOut:nil];
        window = nil;
    }
}

- (void)signalOnce {
    if (signaled) return;
    signaled = YES;
    dispatch_semaphore_signal(done);
}

- (void)clearCurrent {
    [g_current_lock lock];
    if (g_current == self) g_current = nil;
    [g_current_lock unlock];
}

- (void)finishWithError:(NSString *)why {
    if (finished) return;
    finished = YES;
    errorResult = [(why.length ? why : @"The picture could not be taken.") copy];
    [self cleanUp];
    [self clearCurrent];
    [self signalOnce];
}

- (void)finishWithJPEG:(NSData *)jpeg text:(NSString *)text errors:(NSArray<NSString *> *)errors {
    if (finished) return;
    finished = YES;
    jpegData = jpeg;
    textResult = text ? text : @"";
    errorsResult = errors ? errors : @[];
    [self cleanUp];
    [self clearCurrent];
    [self signalOnce];
}

- (void)cancelForClose {
    [self finishWithError:@"Hades is closing."];
}

- (void)start {
    if (finished) return;
    if (hades_webview_closing()) {
        [self finishWithError:@"Hades is closing."];
        return;
    }
    __weak HadesLookShot *weak = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(LOOK_TOTAL_S * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
        HadesLookShot *op = weak;
        if (op && !op->finished) [op finishWithError:@"The page took longer than 20 seconds."];
    });
    [self waitForRules];
}

- (void)waitForRules {
    if (finished) return;
    if (g_look_rules) {
        [self createViewAndLoad];
        return;
    }
    if (g_look_rules_asked) {
        [self finishWithError:@"The page could not be opened safely."];
        return;
    }
    g_look_rules_asked = YES;
    NSString *json = [NSString stringWithFormat:
        @"[{\"trigger\":{\"url-filter\":\"^[^:]+://[^/]*:%d/\"},\"action\":{\"type\":\"block\"}}]", HADES_ACCOUNTS_PORT];
    __weak HadesLookShot *weak = self;
    [[WKContentRuleListStore defaultStore] compileContentRuleListForIdentifier:@"hades-look-accounts-block"
        encodedContentRuleList:json completionHandler:^(WKContentRuleList *list, NSError *error) {
        (void)error;
        dispatch_async(dispatch_get_main_queue(), ^{
            g_look_rules_asked = NO;
            g_look_rules = list;
            HadesLookShot *op = weak;
            if (!op || op->finished) return;
            if (!list) { [op finishWithError:@"The page could not be opened safely."]; return; }
            [op createViewAndLoad];
        });
    }];
}

- (void)createViewAndLoad {
    if (finished) return;
    if (hades_webview_closing()) {
        [self finishWithError:@"Hades is closing."];
        return;
    }
    WKWebViewConfiguration *config = [[WKWebViewConfiguration alloc] init];
    config.websiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
    WKUserContentController *ucc = [[WKUserContentController alloc] init];
    WKUserScript *script = [[WKUserScript alloc] initWithSource:hades_look_script()
        injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES
        inContentWorld:[WKContentWorld pageWorld]];
    [ucc addUserScript:script];
    config.userContentController = ucc;
    if (g_look_rules) [ucc addContentRuleList:g_look_rules];
    CGFloat width = (CGFloat)widthPoints;
    HadesLookWindow *win = [[HadesLookWindow alloc] initWithContentRect:NSMakeRect(-20000.0, -20000.0, width, LOOK_HEIGHT)
        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    win.releasedWhenClosed = NO;
    win.hasShadow = NO;
    win.ignoresMouseEvents = YES;
    win.excludedFromWindowsMenu = YES;
    win.animationBehavior = NSWindowAnimationBehaviorNone;
    win.collectionBehavior = NSWindowCollectionBehaviorTransient | NSWindowCollectionBehaviorIgnoresCycle;
    WKWebView *view = [[WKWebView alloc] initWithFrame:NSMakeRect(0.0, 0.0, width, LOOK_HEIGHT) configuration:config];
    view.navigationDelegate = self;
    view.UIDelegate = self;
    view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    view.allowsLinkPreview = NO;
    if (@available(macOS 13.0, *)) view.inspectable = NO;
    SEL occlusion = NSSelectorFromString(@"_setWindowOcclusionDetectionEnabled:");
    if ([view respondsToSelector:occlusion]) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(view, occlusion, NO);
    }
    win.contentView = view;
    [win orderFrontRegardless];
    window = win;
    hiddenView = view;
    [view loadRequest:[NSURLRequest requestWithURL:startURL]];
}

- (void)pollWithGeneration:(NSInteger)gen since:(CFAbsoluteTime)loadedAt {
    if (finished || gen != generation) return;
    if ((CFAbsoluteTimeGetCurrent() - loadedAt) * 1000.0 >= LOOK_EXTRA_MS) {
        [self takeShot];
        return;
    }
    __weak HadesLookShot *weak = self;
    [hiddenView evaluateJavaScript:hades_look_poll_script() completionHandler:^(id result, NSError *error) {
        HadesLookShot *op = weak;
        if (!op || op->finished || gen != op->generation) return;
        BOOL settled = NO;
        if (!error && [result isKindOfClass:[NSString class]]) {
            NSData *data = [(NSString *)result dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *info = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
            if ([info isKindOfClass:[NSDictionary class]]) {
                NSString *ready = info[@"ready"];
                NSNumber *idle = info[@"idle"];
                NSNumber *anims = info[@"anims"];
                if ([ready isEqualToString:@"complete"] && idle.doubleValue >= LOOK_SETTLE_MS && anims.integerValue == 0) {
                    settled = YES;
                }
            }
        }
        if (settled) { [op takeShot]; return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            HadesLookShot *next = weak;
            if (next) [next pollWithGeneration:gen since:loadedAt];
        });
    }];
}

- (void)takeShot {
    if (finished || shooting) return;
    shooting = YES;
    __weak HadesLookShot *weak = self;
    [hiddenView evaluateJavaScript:hades_look_read_script() completionHandler:^(id result, NSError *error) {
        HadesLookShot *op = weak;
        if (!op || op->finished) return;
        NSString *text = @"";
        NSArray<NSString *> *errors = @[];
        if (!error && [result isKindOfClass:[NSString class]]) {
            NSData *data = [(NSString *)result dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *info = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
            if ([info isKindOfClass:[NSDictionary class]]) {
                id gotText = info[@"text"];
                if ([gotText isKindOfClass:[NSString class]]) text = (NSString *)gotText;
                id gotErrors = info[@"errors"];
                if ([gotErrors isKindOfClass:[NSArray class]]) {
                    NSMutableArray<NSString *> *safe = [NSMutableArray array];
                    for (id item in (NSArray *)gotErrors) {
                        if (safe.count >= 20) break;
                        if (![item isKindOfClass:[NSString class]]) continue;
                        NSString *cut = hades_look_cut((NSString *)item, 300);
                        if (cut.length > 0) [safe addObject:cut];
                    }
                    errors = safe;
                }
            }
        }
        [op snapshotWithText:hades_look_cut(text, 20000) errors:errors];
    }];
}

- (void)snapshotWithText:(NSString *)text errors:(NSArray<NSString *> *)errors {
    if (finished) return;
    WKSnapshotConfiguration *config = [[WKSnapshotConfiguration alloc] init];
    config.rect = NSMakeRect(0.0, 0.0, (CGFloat)widthPoints, LOOK_HEIGHT);
    __weak HadesLookShot *weak = self;
    [hiddenView takeSnapshotWithConfiguration:config completionHandler:^(NSImage *image, NSError *error) {
        (void)error;
        HadesLookShot *op = weak;
        if (!op || op->finished) return;
        NSData *jpeg = hades_look_jpeg(image);
        if (!jpeg || jpeg.length == 0) {
            [op finishWithError:@"The picture could not be taken."];
            return;
        }
        [op finishWithJPEG:jpeg text:text errors:errors];
    }];
}

- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    (void)webView; (void)navigation;
    generation += 1;
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    (void)webView; (void)navigation;
    if (finished) return;
    generation += 1;
    [self pollWithGeneration:generation since:CFAbsoluteTimeGetCurrent()];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    (void)webView; (void)navigation;
    if (finished || error.code == NSURLErrorCancelled) return;
    [self finishWithError:hades_look_error_sentence(error)];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    (void)webView; (void)navigation;
    if (finished || error.code == NSURLErrorCancelled) return;
    [self finishWithError:hades_look_error_sentence(error)];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    (void)webView;
    [self finishWithError:@"The page stopped working."];
}

- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)action
    decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    (void)webView;
    if (finished) { decisionHandler(WKNavigationActionPolicyCancel); return; }
    if (action.shouldPerformDownload) {
        decisionHandler(WKNavigationActionPolicyCancel);
        if (action.targetFrame != nil && action.targetFrame.isMainFrame) {
            [self finishWithError:@"The page tried to download a file."];
        }
        return;
    }
    if (action.targetFrame == nil) {
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }
    BOOL subframe = !action.targetFrame.isMainFrame;
    if (!hades_look_url_allowed(action.request.URL, subframe)) {
        decisionHandler(WKNavigationActionPolicyCancel);
        if (!subframe) [self finishWithError:@"The page went to another computer."];
        return;
    }
    decisionHandler(WKNavigationActionPolicyAllow);
}

- (void)webView:(WKWebView *)webView decidePolicyForNavigationResponse:(WKNavigationResponse *)response
    decisionHandler:(void (^)(WKNavigationResponsePolicy))decisionHandler {
    (void)webView;
    if (finished) { decisionHandler(WKNavigationResponsePolicyCancel); return; }
    BOOL subframe = !response.isForMainFrame;
    if (!hades_look_url_allowed(response.response.URL, subframe)) {
        decisionHandler(WKNavigationResponsePolicyCancel);
        if (!subframe) [self finishWithError:@"The page went to another computer."];
        return;
    }
    if ([response.response isKindOfClass:[NSHTTPURLResponse class]]) {
        NSDictionary *headers = [(NSHTTPURLResponse *)response.response allHeaderFields];
        for (NSString *key in headers) {
            if ([key caseInsensitiveCompare:@"Content-Disposition"] == NSOrderedSame) {
                NSString *disposition = headers[key];
                if (disposition && [disposition.lowercaseString containsString:@"attachment"]) {
                    decisionHandler(WKNavigationResponsePolicyCancel);
                    if (!subframe) [self finishWithError:@"The page tried to download a file."];
                    return;
                }
                break;
            }
        }
    }
    if (!response.canShowMIMEType) {
        decisionHandler(WKNavigationResponsePolicyCancel);
        if (!subframe) [self finishWithError:@"The page could not be shown."];
        return;
    }
    decisionHandler(WKNavigationResponsePolicyAllow);
}

- (void)webView:(WKWebView *)webView didReceiveAuthenticationChallenge:(NSURLAuthenticationChallenge *)challenge
    completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))completionHandler {
    (void)webView;
    if ([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust]) {
        SecTrustRef trust = challenge.protectionSpace.serverTrust;
        if (trust && SecTrustEvaluateWithError(trust, NULL)) {
            completionHandler(NSURLSessionAuthChallengePerformDefaultHandling, nil);
            return;
        }
    }
    completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge, nil);
}

- (WKWebView *)webView:(WKWebView *)webView createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration
    forNavigationAction:(WKNavigationAction *)action windowFeatures:(WKWindowFeatures *)windowFeatures {
    (void)webView; (void)configuration; (void)action; (void)windowFeatures;
    return nil;
}

- (void)webView:(WKWebView *)webView runOpenPanelWithParameters:(WKOpenPanelParameters *)parameters
    initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(NSArray<NSURL *> *))completionHandler {
    (void)webView; (void)parameters; (void)frame;
    completionHandler(nil);
}

- (void)webView:(WKWebView *)webView requestMediaCapturePermissionForOrigin:(WKSecurityOrigin *)origin
    initiatedByFrame:(WKFrameInfo *)frame type:(WKMediaCaptureType)type
    decisionHandler:(void (^)(WKPermissionDecision))decisionHandler {
    (void)webView; (void)origin; (void)frame; (void)type;
    decisionHandler(WKPermissionDecisionDeny);
}

- (void)webView:(WKWebView *)webView requestDeviceOrientationAndMotionPermissionForOrigin:(WKSecurityOrigin *)origin
    initiatedByFrame:(WKFrameInfo *)frame decisionHandler:(void (^)(WKPermissionDecision))decisionHandler {
    (void)webView; (void)origin; (void)frame;
    decisionHandler(WKPermissionDecisionDeny);
}

- (void)webView:(WKWebView *)webView requestGeolocationPermissionForOrigin:(WKSecurityOrigin *)origin
    initiatedByFrame:(WKFrameInfo *)frame decisionHandler:(void (^)(WKPermissionDecision))decisionHandler {
    (void)webView; (void)origin; (void)frame;
    decisionHandler(WKPermissionDecisionDeny);
}

- (void)webView:(WKWebView *)webView runJavaScriptAlertPanelWithMessage:(NSString *)message
    initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(void))completionHandler {
    (void)webView; (void)message; (void)frame;
    completionHandler();
}

- (void)webView:(WKWebView *)webView runJavaScriptConfirmPanelWithMessage:(NSString *)message
    initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(BOOL))completionHandler {
    (void)webView; (void)message; (void)frame;
    completionHandler(NO);
}

- (void)webView:(WKWebView *)webView runJavaScriptTextInputPanelWithPrompt:(NSString *)prompt
    defaultText:(NSString *)defaultText initiatedByFrame:(WKFrameInfo *)frame
    completionHandler:(void (^)(NSString *))completionHandler {
    (void)webView; (void)prompt; (void)defaultText; (void)frame;
    completionHandler(nil);
}
@end

void hades_weblook_shutdown(void) {
    if (![NSThread isMainThread]) return;
    hades_look_init_locks();
    [g_current_lock lock];
    HadesLookShot *op = g_current;
    g_current = nil;
    [g_current_lock unlock];
    if (op) [op cancelForClose];
}

static NSString *hades_look_wait_shot(HadesLookShot *op) {
    CFAbsoluteTime started = CFAbsoluteTimeGetCurrent();
    for (;;) {
        long r = dispatch_semaphore_wait(op->done, dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC));
        if (r == 0) return nil;
        if (hades_webview_closing()) return @"Hades is closing.";
        if (CFAbsoluteTimeGetCurrent() - started >= LOOK_TOTAL_S - 0.1) {
            // The waiting thread keeps the promise even when a late main timer has not run yet.
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!op->finished) [op finishWithError:@"The page took longer than 20 seconds."];
            });
            return @"The page took longer than 20 seconds.";
        }
    }
}

static uint64_t hades_look_write_success(uint8_t *meta, uint64_t meta_cap, uint8_t *jpeg, uint64_t jpeg_cap,
                                         NSData *jpegData, NSString *text, NSArray<NSString *> *errors) {
    if (!jpegData || jpegData.length == 0) {
        return hades_look_write_error(meta, meta_cap, @"The picture could not be taken.");
    }
    if (!jpeg || jpeg_cap < jpegData.length) {
        return hades_look_write_error(meta, meta_cap, @"The picture is too large to bring back.");
    }
    if (!meta || meta_cap == 0) return 0ULL;
    memcpy(jpeg, jpegData.bytes, jpegData.length);
    NSDictionary *reply = @{
        @"ok": @YES, @"text": text ?: @"", @"errors": errors ?: @[],
        @"jpeg_len": @((unsigned long long)jpegData.length)
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:reply options:0 error:NULL];
    if (!data || data.length > meta_cap) {
        return hades_look_write_error(meta, meta_cap, @"The picture could not be taken.");
    }
    memcpy(meta, data.bytes, data.length);
    return (uint64_t)data.length;
}

uint64_t hades_weblook_shot(const uint8_t *url_bytes, uint64_t url_len, uint64_t width,
                            uint8_t *meta, uint64_t meta_cap,
                            uint8_t *jpeg, uint64_t jpeg_cap) {
    @autoreleasepool {
        hades_look_init_locks();
        NSString *urlString = nil;
        if (url_bytes && url_len > 0 && url_len <= 4096) {
            urlString = [[NSString alloc] initWithBytes:url_bytes length:(NSUInteger)url_len encoding:NSUTF8StringEncoding];
        }
        NSURL *url = urlString ? [NSURL URLWithString:urlString] : nil;
        if (!url || !hades_look_local_url(url)) {
            return hades_look_write_error(meta, meta_cap, @"Only pages on this computer can be looked at.");
        }
        if (width == 0 || width > 4096) {
            return hades_look_write_error(meta, meta_cap, @"The page width is not one Hades can show.");
        }
        [g_look_lock lock];
        if (hades_webview_closing()) {
            [g_look_lock unlock];
            return hades_look_write_error(meta, meta_cap, @"Hades is closing.");
        }
        HadesLookShot *op = [[HadesLookShot alloc] init];
        op->startURL = url;
        op->widthPoints = (NSUInteger)width;
        [g_current_lock lock];
        if (hades_webview_closing()) {
            [g_current_lock unlock];
            [g_look_lock unlock];
            return hades_look_write_error(meta, meta_cap, @"Hades is closing.");
        }
        g_current = op;
        [g_current_lock unlock];
        dispatch_async(dispatch_get_main_queue(), ^{ [op start]; });
        NSString *why = hades_look_wait_shot(op);
        NSData *jpegData = nil;
        NSString *text = @"";
        NSArray<NSString *> *errors = @[];
        if (!why) {
            why = op->errorResult;
            jpegData = op->jpegData;
            text = op->textResult ?: @"";
            errors = op->errorsResult ?: @[];
        }
        [g_look_lock unlock];
        if (why) return hades_look_write_error(meta, meta_cap, why);
        return hades_look_write_success(meta, meta_cap, jpeg, jpeg_cap, jpegData, text, errors);
    }
}

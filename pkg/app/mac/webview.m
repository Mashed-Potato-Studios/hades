// One WKWebView over the Browser tool's slot in the window's content view.
#import <AppKit/AppKit.h>
#import <Security/Security.h>
#import <WebKit/WebKit.h>
#import <QuartzCore/QuartzCore.h>
#include <stdint.h>
#include <string.h>

extern void *blood_mac_nswindow(uint64_t host);
extern uint64_t blood_ui_post_event(uint64_t host, uint64_t kind, uint64_t mods, int64_t a, int64_t b);

static const uint64_t HADES_EV_KEY = 7ULL;
static const uint64_t HADES_EV_QUIT = 10ULL;
static const uint64_t HADES_QUIT_APP = 1ULL;
static const uint64_t HADES_MOD_CMD = 1ULL;
static const uint64_t HADES_MOD_OPT = 4ULL;
static WKWebView *g_webview = nil;
static uint64_t g_host = 0ULL;
static id g_monitor = nil;
static WKContentRuleList *g_rules = nil;
static BOOL g_rules_tried = NO;
static NSInteger g_error_code = 0;
static NSString *g_error_url = nil;
static NSString *g_request_url = nil;
static void hades_set_error(NSInteger code, NSString *url) {
    if (code == NSURLErrorCancelled) return;
    g_error_code = code; g_error_url = url ? [url copy] : nil;
}
static void hades_clear_error(void) { g_error_code = 0; g_error_url = nil; }
static BOOL hades_is_blocked(NSURL *url) {
    if (!url) return NO;
    NSString *host = url.host.lowercaseString;
    if (!host) return NO;
    if ([host isEqualToString:@"127.0.0.1"] || [host isEqualToString:@"localhost"] || [host isEqualToString:@"::1"]) return url.port.integerValue == 4400;
    return NO;
}
static BOOL hades_about_allowed(NSURL *url) {
    if (!url || ![url.scheme.lowercaseString isEqualToString:@"about"]) return NO;
    NSString *path = url.absoluteString.lowercaseString;
    return [path isEqualToString:@"about:blank"] || [path isEqualToString:@"about:srcdoc"];
}
static BOOL hades_scheme_allowed(NSURL *url, BOOL subframe) {
    if (!url) return NO;
    NSString *scheme = url.scheme.lowercaseString;
    if (!scheme) return NO;
    if ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) return !hades_is_blocked(url);
    if (!subframe) return NO;
    if ([scheme isEqualToString:@"about"]) return hades_about_allowed(url);
    return [scheme isEqualToString:@"blob"] || [scheme isEqualToString:@"data"];
}
static NSString *hades_cut(NSString *s, NSUInteger max_chars) {
    if (!s) return @"";
    if (s.length <= max_chars) return s;
    return [s substringWithRange:[s rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, max_chars)]];
}

static WKContentRuleList *hades_rules(void) {
    if (g_rules || g_rules_tried) return g_rules;
    g_rules_tried = YES;
    NSArray *rules = @[
        @{ @"trigger": @{ @"url-filter": @"^http://127\\.0\\.0\\.1:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^https://127\\.0\\.0\\.1:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^http://localhost:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^https://localhost:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^http://\\[::1\\]:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^https://\\[::1\\]:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^ws://127\\.0\\.0\\.1:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^ws://localhost:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^wss://127\\.0\\.0\\.1:4400" }, @"action": @{ @"type": @"block" } },
        @{ @"trigger": @{ @"url-filter": @"^wss://localhost:4400" }, @"action": @{ @"type": @"block" } }
    ];
    NSData *json_data = [NSJSONSerialization dataWithJSONObject:rules options:0 error:NULL];
    NSString *json = json_data ? [[NSString alloc] initWithData:json_data encoding:NSUTF8StringEncoding] : nil;
    if (!json) return nil;
    __block BOOL done = NO;
    [[WKContentRuleListStore defaultStore] compileContentRuleListForIdentifier:@"hades-accounts-block"
        encodedContentRuleList:json
        completionHandler:^(WKContentRuleList *list, NSError *error) {
            (void)error;
            g_rules = list;
            done = YES;
        }];
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:5.0];
    while (!done && deadline.timeIntervalSinceNow > 0) {
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                 beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
    return g_rules;
}

@interface HadesWebView : WKWebView <WKNavigationDelegate, WKUIDelegate>
@end

@implementation HadesWebView
- (BOOL)acceptsFirstMouse:(NSEvent *)event { (void)event; return YES; }
- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)action decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    NSURL *url = action.request.URL;
    if (action.targetFrame != nil && action.targetFrame.isMainFrame && hades_scheme_allowed(url, NO)) g_request_url = url.absoluteString;
    if (action.targetFrame == nil) {
        decisionHandler(hades_scheme_allowed(url, NO) ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
        return;
    }
    BOOL subframe = !action.targetFrame.isMainFrame;
    if (action.shouldPerformDownload || !hades_scheme_allowed(url, subframe)) {
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }
    decisionHandler(WKNavigationActionPolicyAllow);
}
- (void)webView:(WKWebView *)webView decidePolicyForNavigationResponse:(WKNavigationResponse *)response decisionHandler:(void (^)(WKNavigationResponsePolicy))decisionHandler {
    NSURL *url = response.response.URL;
    BOOL subframe = !response.isForMainFrame;
    if (!hades_scheme_allowed(url, subframe) || !response.canShowMIMEType) {
        decisionHandler(WKNavigationResponsePolicyCancel);
        return;
    }
    if ([response.response isKindOfClass:[NSHTTPURLResponse class]]) {
        NSDictionary *headers = [(NSHTTPURLResponse *)response.response allHeaderFields];
        NSString *disposition = nil;
        for (NSString *key in headers) {
            if ([key caseInsensitiveCompare:@"Content-Disposition"] == NSOrderedSame) {
                disposition = headers[key];
                break;
            }
        }
        if (disposition && [disposition.lowercaseString containsString:@"attachment"]) {
            decisionHandler(WKNavigationResponsePolicyCancel);
            return;
        }
    }
    decisionHandler(WKNavigationResponsePolicyAllow);
}
- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation { (void)webView; (void)navigation; hades_clear_error(); }
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    (void)webView; (void)navigation;
    NSString *url = error.userInfo[NSURLErrorFailingURLStringErrorKey];
    if (!url) url = webView.URL.absoluteString;
    if (!url || !url.length) url = g_request_url;
    hades_set_error(error.code, url);
}
- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    (void)webView; (void)navigation;
    NSString *url = error.userInfo[NSURLErrorFailingURLStringErrorKey];
    if (!url) url = webView.URL.absoluteString;
    if (!url || !url.length) url = g_request_url;
    hades_set_error(error.code, url);
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView { hades_set_error(-1, webView.URL.absoluteString); }
- (void)webView:(WKWebView *)webView didReceiveAuthenticationChallenge:(NSURLAuthenticationChallenge *)challenge completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))completionHandler {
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
- (WKWebView *)webView:(WKWebView *)webView createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration forNavigationAction:(WKNavigationAction *)action windowFeatures:(WKWindowFeatures *)windowFeatures {
    (void)configuration; (void)windowFeatures;
    NSURL *url = action.request.URL;
    if (hades_scheme_allowed(url, NO)) {
        [webView loadRequest:action.request];
    }
    return nil;
}
- (void)webView:(WKWebView *)webView runOpenPanelWithParameters:(WKOpenPanelParameters *)parameters initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(NSArray<NSURL *> *))completionHandler {
    (void)webView; (void)parameters; (void)frame; completionHandler(nil);
}
- (void)webView:(WKWebView *)webView requestMediaCapturePermissionForOrigin:(WKSecurityOrigin *)origin initiatedByFrame:(WKFrameInfo *)frame type:(WKMediaCaptureType)type decisionHandler:(void (^)(WKPermissionDecision))decisionHandler {
    (void)webView; (void)origin; (void)frame; (void)type; decisionHandler(WKPermissionDecisionDeny);
}
- (void)webView:(WKWebView *)webView requestDeviceOrientationAndMotionPermissionForOrigin:(WKSecurityOrigin *)origin initiatedByFrame:(WKFrameInfo *)frame decisionHandler:(void (^)(WKPermissionDecision))decisionHandler {
    (void)webView; (void)origin; (void)frame; decisionHandler(WKPermissionDecisionDeny);
}
- (void)webView:(WKWebView *)webView requestGeolocationPermissionForOrigin:(WKSecurityOrigin *)origin initiatedByFrame:(WKFrameInfo *)frame decisionHandler:(void (^)(WKPermissionDecision))decisionHandler {
    (void)webView; (void)origin; (void)frame; decisionHandler(WKPermissionDecisionDeny);
}
@end
static BOOL hades_webview_focused(NSEvent *event) {
    if (!g_webview || g_webview.isHidden) return NO;
    NSWindow *win = event.window ?: NSApp.keyWindow;
    if (!win) return NO;
    NSResponder *fr = win.firstResponder;
    if (![fr isKindOfClass:[NSView class]]) return NO;
    NSView *v = (NSView *)fr;
    return v == g_webview || [v isDescendantOf:g_webview];
}
static uint32_t hades_mod_bits(NSEventModifierFlags flags) {
    uint32_t m = 0;
    if (flags & NSEventModifierFlagCommand) m |= 1u;
    if (flags & NSEventModifierFlagShift) m |= 2u;
    if (flags & NSEventModifierFlagOption) m |= 4u;
    if (flags & NSEventModifierFlagControl) m |= 8u;
    return m;
}

static void hades_install_monitor(void) {
    if (g_monitor) return;
    g_monitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event) {
        if (!hades_webview_focused(event)) return event;
        if (event.isARepeat) return event;
        uint32_t mods = hades_mod_bits(event.modifierFlags);
        uint16_t kc = event.keyCode;
        uint64_t kind = 0ULL;
        uint32_t key_mods = 0ULL;
        int32_t a = 0;
        if (mods == (HADES_MOD_CMD | HADES_MOD_OPT)) {
            if (kc >= 18 && kc <= 26) {
                int32_t digits[7] = { 18, 19, 20, 21, 23, 22, 26 };
                for (int i = 0; i < 7; i++) {
                    if (kc == digits[i]) { a = '1' + i; kind = HADES_EV_KEY; key_mods = (uint32_t)mods; }
                }
            } else if (kc == 11) {
                a = 'b'; kind = HADES_EV_KEY; key_mods = (uint32_t)mods;
            }
        } else if (mods == HADES_MOD_CMD) {
            if (kc == 37) { a = 'l'; kind = HADES_EV_KEY; key_mods = (uint32_t)mods; }
            else if (kc == 15) { a = 'r'; kind = HADES_EV_KEY; key_mods = (uint32_t)mods; }
            else if (kc == 12) { kind = HADES_EV_QUIT; key_mods = (uint32_t)HADES_QUIT_APP; }
        }
        if (kind != 0ULL && g_host != 0ULL) {
            (void)blood_ui_post_event(g_host, kind, key_mods, a, 0);
            return nil;
        }
        return event;
    }];
}

static void hades_ensure_webview(uint64_t host) {
    if (g_webview) return;
    WKWebViewConfiguration *config = [[WKWebViewConfiguration alloc] init];
    config.websiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
    WKContentRuleList *rules = hades_rules();
    if (rules) [config.userContentController addContentRuleList:rules];
    HadesWebView *view = [[HadesWebView alloc] initWithFrame:NSMakeRect(0, 0, 0, 0) configuration:config];
    view.navigationDelegate = view;
    view.UIDelegate = view;
    view.autoresizingMask = NSViewNotSizable;
    view.hidden = YES;
    if (@available(macOS 13.0, *)) {
        view.inspectable = NO;
    }
    view.allowsLinkPreview = NO;
    g_webview = view;
    g_host = host;
    hades_install_monitor();
}

void hades_webview_place(uint64_t host, uint32_t slot, float x, float y, float w, float h, uint64_t visible) {
    @autoreleasepool {
        if (host == 0ULL) return;
        if (g_webview && g_host != host) {
            [g_webview removeFromSuperview];
            [g_webview stopLoading];
            g_webview = nil;
            g_host = 0ULL;
            hades_clear_error();
        }
        hades_ensure_webview(host);
        if (!g_webview) return;
        NSWindow *win = (__bridge NSWindow *)blood_mac_nswindow(host);
        NSView *root = win.contentView;
        if (!root) return;
        if (g_webview.superview != root) {
            [g_webview removeFromSuperview];
            [root addSubview:g_webview positioned:NSWindowAbove relativeTo:root.subviews.lastObject];
        }
        CGFloat vw = root.bounds.size.width;
        CGFloat vh = root.bounds.size.height;
        double dx = x;
        double dy = y;
        double dw = w;
        double dh = h;
        if (dx < 0.0) dx = 0.0;
        if (dy < 0.0) dy = 0.0;
        if (dx + dw > (double)vw) dw = (double)vw - dx;
        if (dy + dh > (double)vh) dh = (double)vh - dy;
        if (dw < 0.0) dw = 0.0;
        if (dh < 0.0) dh = 0.0;
        CGFloat ny = root.isFlipped ? (CGFloat)dy : vh - (CGFloat)(dy + dh);
        NSRect frame = NSMakeRect((CGFloat)dx, ny, (CGFloat)dw, (CGFloat)dh);
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        g_webview.frame = frame;
        [CATransaction commit];
        g_webview.hidden = (visible == 0ULL);
        (void)slot;
    }
}

void hades_webview_load(uint64_t host, const uint8_t *url_bytes, uint64_t url_len) {
    @autoreleasepool {
        if (host == 0ULL || host != g_host || !g_webview || !url_bytes || url_len == 0ULL) return;
        NSString *s = [[NSString alloc] initWithBytes:url_bytes length:(NSUInteger)url_len encoding:NSUTF8StringEncoding];
        if (!s) return;
        NSURL *url = [NSURL URLWithString:s];
        if (!hades_scheme_allowed(url, NO)) {
            hades_set_error(-1008, s);
            return;
        }
        hades_clear_error();
        g_request_url = s;
        [g_webview loadRequest:[NSURLRequest requestWithURL:url]];
    }
}
void hades_webview_back(uint64_t host) {
    if (host != g_host || !g_webview) return;
    hades_clear_error(); if (g_webview.canGoBack) [g_webview goBack];
}
void hades_webview_forward(uint64_t host) {
    if (host != g_host || !g_webview) return;
    hades_clear_error(); if (g_webview.canGoForward) [g_webview goForward];
}
void hades_webview_reload(uint64_t host) {
    if (host != g_host || !g_webview) return;
    hades_clear_error(); if (g_webview.URL) [g_webview reload];
}
void hades_webview_stop(uint64_t host) { if (host == g_host && g_webview) [g_webview stopLoading]; }

uint64_t hades_webview_state(uint64_t host, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        NSString *url = @"";
        NSString *title = @"";
        BOOL loading = NO;
        BOOL back = NO;
        BOOL forward = NO;
        NSInteger err = 0;
        NSString *err_url = @"";
        if (host == g_host && g_webview) {
            url = g_webview.URL.absoluteString ?: @"";
            title = hades_cut(g_webview.title ?: @"", 200);
            loading = g_webview.isLoading;
            back = g_webview.canGoBack;
            forward = g_webview.canGoForward;
            err = g_error_code;
            err_url = g_error_url ?: @"";
        }
        url = hades_cut(url, 2048);
        err_url = hades_cut(err_url, 2048);
        d[@"url"] = url;
        d[@"title"] = title;
        d[@"loading"] = @(loading);
        d[@"back"] = @(back);
        d[@"forward"] = @(forward);
        d[@"error"] = @(err);
        d[@"error_url"] = err_url;
        NSData *data = [NSJSONSerialization dataWithJSONObject:d options:0 error:NULL];
        if (!data || !out || cap == 0ULL) return 0ULL;
        uint64_t n = (uint64_t)data.length;
        if (n > cap) return 0ULL;
        memcpy(out, data.bytes, (size_t)n);
        return n;
    }
}

void hades_webview_close(uint64_t host) {
    @autoreleasepool {
        if (host != 0ULL && host != g_host) return;
        if (g_webview) {
            [g_webview stopLoading];
            g_webview.navigationDelegate = nil;
            g_webview.UIDelegate = nil;
            [g_webview removeFromSuperview];
            g_webview = nil;
        }
        if (g_monitor) {
            [NSEvent removeMonitor:g_monitor];
            g_monitor = nil;
        }
        g_host = 0ULL;
        g_request_url = nil;
        hades_clear_error();
    }
}
uint64_t hades_webview_works(void) { return 1ULL; }

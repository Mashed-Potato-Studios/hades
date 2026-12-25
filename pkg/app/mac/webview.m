// One WKWebView over the Browser tool's slot in the window's content view.
#import <AppKit/AppKit.h>
#import <Security/Security.h>
#import <WebKit/WebKit.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include <stdatomic.h>
#include <stdint.h>
#include <string.h>

extern void *blood_mac_nswindow(uint64_t host);
extern uint64_t blood_ui_post_event(uint64_t host, uint64_t kind, uint64_t mods, int64_t a, int64_t b);
extern void hades_weblook_shutdown(void);

// The port of Hades's accounts server, which no page may reach.
#ifndef HADES_ACCOUNTS_PORT
#define HADES_ACCOUNTS_PORT 4400
#endif

static const uint64_t HADES_EV_KEY = 7ULL;
static const uint64_t HADES_EV_QUIT = 10ULL;
static const uint64_t HADES_QUIT_APP = 1ULL;
static const uint64_t HADES_MOD_CMD = 1ULL;
static const uint64_t HADES_MOD_OPT = 4ULL;
static WKWebView *g_webview = nil;
static uint64_t g_host = 0ULL;
static id g_monitor = nil;
static WKContentRuleList *g_rules = nil;
static BOOL g_rules_asked = NO;
static NSString *g_waiting_url = nil;
static NSInteger g_error_code = 0;
static NSString *g_error_url = nil;
static NSString *g_request_url = nil;
static _Atomic bool g_closing = false;
static BOOL g_pointing = NO;
static NSData *g_picked_data = nil;
static WKContentWorld *g_picker_world = nil;
static id g_picker_handler = nil;

bool hades_webview_closing(void) { return atomic_load(&g_closing); }
static void hades_set_error(NSInteger code, NSString *url) {
    if (code == NSURLErrorCancelled) return;
    g_error_code = code; g_error_url = url ? [url copy] : nil;
}
static void hades_clear_error(void) { g_error_code = 0; g_error_url = nil; }
static BOOL hades_is_blocked(NSURL *url) {
    if (!url) return NO;
    // Under every name, because any host name can point to this computer.
    return url.port.integerValue == HADES_ACCOUNTS_PORT;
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

static NSString *hades_picker_core_script(void) {
    static NSString *part = nil;
    if (part) return part;
    part = [@[
        @"(function () {",
        @"  if (window.__hadesPickerReady) return;",
        @"  window.__hadesPickerReady = true;",
        @"  var active = false;",
        @"  var outlined = null;",
        @"  var savedValue = '';",
        @"  var savedPriority = '';",
        @"  function post(value) {",
        @"    try { window.webkit.messageHandlers.hades.postMessage(value); } catch (e) {}",
        @"  }",
        @"  function cut(value, max) {",
        @"    if (typeof value !== 'string') return '';",
        @"    try { return Array.from(value.replace(/\\s+/g, ' ').trim()).slice(0, max).join(''); } catch (e) { return ''; }",
        @"  }",
        @"  function elementOf(event) {",
        @"    var path = event.composedPath ? event.composedPath() : null;",
        @"    var el = path && path.length ? path[0] : event.target;",
        @"    while (el && el.nodeType !== 1) el = el.parentNode;",
        @"    if (!el && typeof document.elementFromPoint === 'function') {",
        @"      el = document.elementFromPoint(event.clientX, event.clientY);",
        @"    }",
        @"    return el && el.nodeType === 1 ? el : null;",
        @"  }",
        @"  function clearOutline() {",
        @"    if (outlined && outlined.style) {",
        @"      try {",
        @"        if (savedValue) outlined.style.setProperty('outline', savedValue, savedPriority);",
        @"        else outlined.style.removeProperty('outline');",
        @"      } catch (e) {}",
        @"    }",
        @"    outlined = null;",
        @"    savedValue = '';",
        @"    savedPriority = '';",
        @"  }",
        @"  function outline(el) {",
        @"    if (el === outlined) return;",
        @"    clearOutline();",
        @"    if (!el || !el.style) return;",
        @"    outlined = el;",
        @"    savedValue = el.style.getPropertyValue('outline');",
        @"    savedPriority = el.style.getPropertyPriority('outline');",
        @"    el.style.setProperty('outline', '2px solid #0a84ff', 'important');",
        @"  }",
    ] componentsJoinedByString:@"\n"];
    return part;
}

static NSString *hades_picker_describe_script(void) {
    static NSString *part = nil;
    if (part) return part;
    part = [@[
        @"  function tagOf(el) { return String(el.tagName || '').toLowerCase(); }",
        @"  function isPassword(el) {",
        @"    return tagOf(el) === 'input' && String(el.getAttribute('type') || '').toLowerCase() === 'password';",
        @"  }",
        @"  function describe(el) {",
        @"    var tag = tagOf(el);",
        @"    var text = '';",
        @"    if (tag !== 'input' && tag !== 'textarea' && tag !== 'select') {",
        @"      try { text = el.innerText; } catch (e) { text = ''; }",
        @"      if (typeof text !== 'string' || !text) {",
        @"        try { text = el.textContent || ''; } catch (e) { text = ''; }",
        @"      }",
        @"    }",
        @"    var id = '';",
        @"    try { id = el.id && typeof el.id === 'string' ? el.id : (el.getAttribute('id') || ''); } catch (e) {}",
        @"    var classes = '';",
        @"    try { classes = el.getAttribute('class') || (typeof el.className === 'string' ? el.className : ''); } catch (e) {}",
        @"    var path = '/';",
        @"    try { path = location.pathname || '/'; } catch (e) {}",
        @"    var rect = el.getBoundingClientRect();",
        @"    var sx = window.scrollX || window.pageXOffset || 0;",
        @"    var sy = window.scrollY || window.pageYOffset || 0;",
        @"    var round = function (v) { return Math.round(v * 100) / 100; };",
        @"    return {",
        @"      tag: cut(tag, 32),",
        @"      text: cut(text, 200),",
        @"      id: cut(String(id), 200),",
        @"      classes: cut(String(classes), 200),",
        @"      path: cut(String(path), 2048),",
        @"      x: round(rect.left + sx),",
        @"      y: round(rect.top + sy),",
        @"      w: round(rect.width),",
        @"      h: round(rect.height)",
        @"    };",
        @"  }",
    ] componentsJoinedByString:@"\n"];
    return part;
}

static NSString *hades_picker_events_script(void) {
    static NSString *part = nil;
    if (part) return part;
    part = [@[
        @"  window.__hadesPickerSet = function (on) {",
        @"    active = !!on;",
        @"    if (!active) clearOutline();",
        @"  };",
        @"  function trusted(event) { return event && event.isTrusted === true; }",
        @"  function swallow(event) {",
        @"    event.preventDefault();",
        @"    event.stopPropagation();",
        @"    if (event.stopImmediatePropagation) event.stopImmediatePropagation();",
        @"  }",
        @"  function hover(event) {",
        @"    if (!active || !trusted(event)) return;",
        @"    var el = elementOf(event);",
        @"    if (el) outline(el); else clearOutline();",
        @"  }",
        @"  window.addEventListener('mousemove', hover, true);",
        @"  window.addEventListener('pointermove', hover, true);",
        @"  window.addEventListener('mouseout', function (event) {",
        @"    if (active && trusted(event) && !event.relatedTarget) clearOutline();",
        @"  }, true);",
    ] componentsJoinedByString:@"\n"];
    return part;
}

static NSString *hades_picker_listeners_script(void) {
    static NSString *part = nil;
    if (part) return part;
    part = [@[
        @"  window.addEventListener('click', function (event) {",
        @"    if (!active) return;",
        @"    swallow(event);",
        @"    if (!trusted(event)) return;",
        @"    var el = elementOf(event);",
        @"    active = false;",
        @"    clearOutline();",
        @"    if (!el) { post('cancel'); return; }",
        @"    if (isPassword(el)) post({ tag: tagOf(el) });",
        @"    else post(describe(el));",
        @"  }, true);",
        @"  ['mousedown', 'mouseup', 'pointerdown', 'pointerup', 'auxclick', 'contextmenu'].forEach(function (name) {",
        @"    window.addEventListener(name, function (event) {",
        @"      if (!active) return;",
        @"      swallow(event);",
        @"    }, true);",
        @"  });",
        @"  window.addEventListener('submit', function (event) {",
        @"    if (!active) return;",
        @"    swallow(event);",
        @"  }, true);",
        @"  window.addEventListener('keydown', function (event) {",
        @"    if (!active || !trusted(event)) return;",
        @"    if (event.key === 'Escape' || event.keyCode === 27) {",
        @"      swallow(event);",
        @"      active = false;",
        @"      clearOutline();",
        @"      post('cancel');",
        @"    }",
        @"  }, true);",
        @"})();"
    ] componentsJoinedByString:@"\n"];
    return part;
}

static NSString *hades_picker_script(void) {
    static NSString *script = nil;
    if (script) return script;
    script = [NSString stringWithFormat:@"%@\n%@\n%@\n%@",
        hades_picker_core_script(), hades_picker_describe_script(),
        hades_picker_events_script(), hades_picker_listeners_script()];
    return script;
}

static NSString *hades_text_field(id value, NSUInteger max_chars) {
    if (![value isKindOfClass:[NSString class]]) return @"";
    return hades_cut((NSString *)value, max_chars);
}

static double hades_number_field(id value) {
    if (![value isKindOfClass:[NSNumber class]]) return 0.0;
    double n = [(NSNumber *)value doubleValue];
    return isfinite(n) ? n : 0.0;
}

@interface HadesPickerHandler : NSObject <WKScriptMessageHandler>
@end

@implementation HadesPickerHandler
- (void)userContentController:(WKUserContentController *)userContentController didReceiveScriptMessage:(WKScriptMessage *)message {
    (void)userContentController;
    if (!g_pointing) return;
    id body = message.body;
    if ([body isKindOfClass:[NSString class]] && [(NSString *)body isEqualToString:@"cancel"]) {
        g_pointing = NO;
        return;
    }
    if (![body isKindOfClass:[NSDictionary class]]) return;
    NSDictionary *d = (NSDictionary *)body;
    NSString *tag = hades_text_field(d[@"tag"], 64);
    if (tag.length == 0) return;
    if ([d count] == 1) {
        NSData *justTag = [NSJSONSerialization dataWithJSONObject:@{@"tag": tag} options:0 error:NULL];
        if (justTag) {
            g_picked_data = justTag;
            g_pointing = NO;
        }
        return;
    }
    NSMutableDictionary *safe = [NSMutableDictionary dictionary];
    safe[@"tag"] = tag;
    safe[@"text"] = hades_text_field(d[@"text"], 200);
    safe[@"id"] = hades_text_field(d[@"id"], 200);
    safe[@"classes"] = hades_text_field(d[@"classes"], 200);
    safe[@"path"] = hades_text_field(d[@"path"], 2048);
    safe[@"x"] = @(hades_number_field(d[@"x"]));
    safe[@"y"] = @(hades_number_field(d[@"y"]));
    safe[@"w"] = @(hades_number_field(d[@"w"]));
    safe[@"h"] = @(hades_number_field(d[@"h"]));
    NSData *data = [NSJSONSerialization dataWithJSONObject:safe options:0 error:NULL];
    if (!data) return;
    g_picked_data = data;
    g_pointing = NO;
}
@end

static void hades_install_picker(WKWebView *view) {
    if (@available(macOS 11.0, *)) {
        WKUserContentController *ucc = view.configuration.userContentController;
        g_picker_world = [WKContentWorld worldWithName:@"hades"];
        g_picker_handler = [[HadesPickerHandler alloc] init];
        [ucc addScriptMessageHandler:g_picker_handler contentWorld:g_picker_world name:@"hades"];
        WKUserScript *script = [[WKUserScript alloc] initWithSource:hades_picker_script()
            injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES inContentWorld:g_picker_world];
        [ucc addUserScript:script];
    }
}

static void hades_remove_picker(WKWebView *view) {
    if (@available(macOS 11.0, *)) {
        if (view && g_picker_world) {
            [view.configuration.userContentController removeScriptMessageHandlerForName:@"hades" contentWorld:g_picker_world];
        }
    }
    g_picker_handler = nil;
    g_picker_world = nil;
    g_pointing = NO;
    g_picked_data = nil;
}

static BOOL hades_page_local(NSURL *url) {
    if (!url || !url.scheme || !url.host) return NO;
    NSString *scheme = url.scheme.lowercaseString;
    if (!([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"])) return NO;
    if (url.user || url.password || hades_is_blocked(url)) return NO;
    NSString *host = url.host.lowercaseString;
    return [host isEqualToString:@"localhost"] || [host isEqualToString:@"127.0.0.1"]
        || [host isEqualToString:@"::1"] || [host isEqualToString:@"[::1]"];
}

/// Asks WebKit for the rule that keeps pages, and everything they load, away from the accounts server.
/// The first page waits for it. Without the rule no page loads.
static void hades_ask_rules(void) {
    if (g_rules || g_rules_asked) return;
    g_rules_asked = YES;
    NSString *json = [NSString stringWithFormat:
        @"[{\"trigger\":{\"url-filter\":\"^[^:]+://[^/]*:%d/\"},\"action\":{\"type\":\"block\"}}]", HADES_ACCOUNTS_PORT];
    [[WKContentRuleListStore defaultStore] compileContentRuleListForIdentifier:@"hades-accounts-block"
        encodedContentRuleList:json
        completionHandler:^(WKContentRuleList *list, NSError *error) {
            (void)error;
            g_rules_asked = NO;
            g_rules = list;
            NSString *waiting = g_waiting_url;
            g_waiting_url = nil;
            if (!g_webview) return;
            if (!list) { if (waiting) hades_set_error(-2, waiting); return; }
            [g_webview.configuration.userContentController addContentRuleList:list];
            NSURL *url = waiting ? [NSURL URLWithString:waiting] : nil;
            if (url) [g_webview loadRequest:[NSURLRequest requestWithURL:url]];
        }];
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
- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    (void)webView; (void)navigation;
    hades_clear_error();
    g_pointing = NO;
    g_picked_data = nil;
}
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
/// Gives the keyboard back to Hades. A hidden page must not keep it, and a shortcut of Hades must type there.
static void hades_give_keys_back(void) {
    NSWindow *win = g_webview.window;
    NSResponder *fr = win.firstResponder;
    if (!win || ![fr isKindOfClass:[NSView class]] || ![(NSView *)fr isDescendantOf:g_webview]) return;
    NSView *root = win.contentView;
    if (root.acceptsFirstResponder) { [win makeFirstResponder:root]; return; }
    for (NSView *v in root.subviews) {
        if (v != g_webview && v.acceptsFirstResponder) { [win makeFirstResponder:v]; return; }
    }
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
            // Everything but Reload goes on in Hades.
            if (a != 'r') hades_give_keys_back();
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
    HadesWebView *view = [[HadesWebView alloc] initWithFrame:NSMakeRect(0, 0, 0, 0) configuration:config];
    view.navigationDelegate = view;
    view.UIDelegate = view;
    view.autoresizingMask = NSViewNotSizable;
    view.hidden = YES;
    if (@available(macOS 13.0, *)) {
        view.inspectable = NO;
    }
    view.allowsLinkPreview = NO;
    if (g_rules) [view.configuration.userContentController addContentRuleList:g_rules];
    g_webview = view;
    g_host = host;
    g_pointing = NO;
    g_picked_data = nil;
    hades_install_picker(view);
    hades_install_monitor();
}

void hades_webview_place(uint64_t host, uint32_t slot, float x, float y, float w, float h, uint64_t visible) {
    @autoreleasepool {
        if (host == 0ULL) return;
        if (g_webview && g_host != host) {
            hades_remove_picker(g_webview);
            [g_webview removeFromSuperview];
            [g_webview stopLoading];
            g_webview = nil;
            g_waiting_url = nil;
            g_host = 0ULL;
            hades_clear_error();
        }
        // No web view, and none of its processes, before a page is wanted.
        if (!g_webview && visible == 0ULL) return;
        hades_ensure_webview(host);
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
        if (visible == 0ULL && !g_webview.isHidden) hades_give_keys_back();
        g_webview.hidden = (visible == 0ULL);
        (void)slot;
    }
}

void hades_webview_load(uint64_t host, const uint8_t *url_bytes, uint64_t url_len) {
    @autoreleasepool {
        if (host == 0ULL || !url_bytes || url_len == 0ULL) return;
        hades_ensure_webview(host);
        if (host != g_host) return;
        g_pointing = NO;
        g_picked_data = nil;
        NSString *s = [[NSString alloc] initWithBytes:url_bytes length:(NSUInteger)url_len encoding:NSUTF8StringEncoding];
        if (!s) return;
        NSURL *url = [NSURL URLWithString:s];
        if (!hades_scheme_allowed(url, NO)) {
            hades_set_error(-1008, s);
            return;
        }
        hades_clear_error();
        g_request_url = s;
        if (g_rules) { [g_webview loadRequest:[NSURLRequest requestWithURL:url]]; return; }
        g_waiting_url = s;
        hades_ask_rules();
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
    g_pointing = NO;
    g_picked_data = nil;
    hades_clear_error(); if (g_webview.URL) [g_webview reload];
}
void hades_webview_stop(uint64_t host) {
    if (host != g_host || !g_webview) return;
    g_waiting_url = nil;
    [g_webview stopLoading];
}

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
        if (host == 0ULL) {
            atomic_store(&g_closing, true);
            hades_weblook_shutdown();
        }
        g_waiting_url = nil;
        if (g_webview) {
            hades_give_keys_back();
            hades_remove_picker(g_webview);
            [g_webview stopLoading];
            g_webview.navigationDelegate = nil;
            g_webview.UIDelegate = nil;
            [g_webview removeFromSuperview];
            g_webview = nil;
        } else {
            hades_remove_picker(nil);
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

void hades_webview_point(uint64_t host, uint64_t on) {
    @autoreleasepool {
        if (host == 0ULL || host != g_host || !g_webview) return;
        if (@available(macOS 11.0, *)) {
            BOOL want = on != 0ULL && g_picker_world != nil && !g_webview.isLoading && !hades_webview_closing() && hades_page_local(g_webview.URL);
            g_pointing = want;
            WKWebView *view = g_webview;
            NSString *call = want ? @"window.__hadesPickerSet && window.__hadesPickerSet(true)"
                                  : @"window.__hadesPickerSet && window.__hadesPickerSet(false)";
            [view evaluateJavaScript:call inFrame:nil inContentWorld:g_picker_world completionHandler:^(id result, NSError *error) {
                (void)result;
                if (error && view == g_webview) g_pointing = NO;
            }];
        }
    }
}

uint64_t hades_webview_pointing(uint64_t host) {
    if (host == 0ULL || host != g_host || !g_webview) return 0ULL;
    return g_pointing ? 1ULL : 0ULL;
}

uint64_t hades_webview_picked(uint64_t host, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        if (host == 0ULL || host != g_host || !g_webview || !g_picked_data) return 0ULL;
        NSUInteger n = g_picked_data.length;
        if (!out || cap == 0ULL || (uint64_t)n > cap) return 0ULL;
        memcpy(out, g_picked_data.bytes, n);
        g_picked_data = nil;
        return (uint64_t)n;
    }
}

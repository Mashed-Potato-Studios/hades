#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

// The window library asks for 80 to 120 frames a second while anything moves, and an agent at work always
// moves something. 60 is smooth enough here and draws half as often on a 120 Hz screen. The library has no setting
// for it, so its request is capped where it reaches the system.
// ponytail: this caps scrolling too. Ask for more only while scrolling if 60 ever looks rough.
static const float MAX_FPS = 60.0f;

static void cap_links_of(Class kind) {
    SEL name = @selector(setPreferredFrameRateRange:);
    Method method = class_getInstanceMethod(kind, name);
    if (!method) return;
    void (*ask)(id, SEL, CAFrameRateRange) = (void *)method_getImplementation(method);
    method_setImplementation(method, imp_implementationWithBlock(^(id link, CAFrameRateRange r) {
        ask(link, name, CAFrameRateRangeMake(MIN(r.minimum, MAX_FPS / 2), MIN(r.maximum, MAX_FPS), MIN(r.preferred, MAX_FPS)));
    }));
}

// The system hands out its own kind of link, so the kind is known only once a window has made one.
__attribute__((constructor)) static void cap_frame_rate(void) {
    if (@available(macOS 14.0, *)) {
        SEL name = @selector(displayLinkWithTarget:selector:);
        Method method = class_getInstanceMethod([NSWindow class], name);
        if (!method) return;
        id (*make)(id, SEL, id, SEL) = (void *)method_getImplementation(method);
        method_setImplementation(method, imp_implementationWithBlock(^id(id window, id target, SEL action) {
            id link = make(window, name, target, action);
            static dispatch_once_t once;
            if (link) dispatch_once(&once, ^{ cap_links_of(object_getClass(link)); });
            return link;
        }));
    }
}

void hades_titlebar_double_click(void) {
    NSWindow *window = NSApp.keyWindow;
    if (!window || (window.styleMask & NSWindowStyleMaskFullScreen)) return;

    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *action = [defaults stringForKey:@"AppleActionOnDoubleClick"];
    if ([action isEqualToString:@"None"]) return;

    if ([action isEqualToString:@"Minimize"] ||
        (!action && [defaults boolForKey:@"AppleMiniaturizeOnDoubleClick"])) {
        [window performMiniaturize:nil];
    } else {
        [window performZoom:nil];
    }
}

// In full screen the system draws the window's empty toolbar as a solid strip over Hades' own top bar.
// So the toolbar is away while the window fills the screen, and back with the window's three buttons.
__attribute__((constructor)) static void keep_top_bar_clear(void) {
    void (^show)(NSNotificationName, BOOL) = ^(NSNotificationName name, BOOL visible) {
        [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
            ((NSWindow *)note.object).toolbar.visible = visible;
        }];
    };
    show(NSWindowWillEnterFullScreenNotification, NO);
    show(NSWindowDidExitFullScreenNotification, YES);
}

// The window library asks for the tall kind of toolbar, whose three buttons sit lower than the tabs beside
// them. The compact kind is about as tall as Hades' top bar, so the buttons are on the same line.
__attribute__((constructor)) static void center_window_buttons(void) {
    SEL name = @selector(setToolbarStyle:);
    Method method = class_getInstanceMethod([NSWindow class], name);
    if (!method) return;
    void (*set)(id, SEL, NSWindowToolbarStyle) = (void *)method_getImplementation(method);
    method_setImplementation(method, imp_implementationWithBlock(^(id window, NSWindowToolbarStyle style) {
        set(window, name, style == NSWindowToolbarStyleUnified ? NSWindowToolbarStyleUnifiedCompact : style);
    }));
}

// After the system's folder window closes, no window of Hades has the keyboard until somebody clicks, so
// Escape and typing would go nowhere. The frontmost window that can take it gets it back.
__attribute__((constructor)) static void take_keyboard_back(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidResignKeyNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (![note.object isKindOfClass:[NSSavePanel class]]) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!NSApp.active || NSApp.keyWindow || NSApp.modalWindow) return;
            for (NSWindow *window in NSApp.orderedWindows) {
                if (!window.visible || !window.canBecomeKeyWindow || [window isKindOfClass:[NSPanel class]]) continue;
                [window makeKeyAndOrderFront:nil];
                return;
            }
        });
    }];
}

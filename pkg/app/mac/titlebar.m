#import <AppKit/AppKit.h>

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

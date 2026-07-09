#import "AppDelegate.h"

#import <AppKit/AppKit.h>

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        CRDAppDelegate *delegate = [[CRDAppDelegate alloc] init];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}

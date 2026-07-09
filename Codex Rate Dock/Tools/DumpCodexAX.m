#import "../Sources/CodexRateDock/RateLimitParser.h"

#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#import <Foundation/Foundation.h>

static void AppendClean(NSMutableArray<NSString *> *strings, NSString *value) {
    NSString *clean = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (clean.length > 0) {
        [strings addObject:clean];
    }
}

static void AppendAttribute(AXUIElementRef element, CFStringRef attribute, NSMutableArray<NSString *> *strings) {
    CFTypeRef value = NULL;
    AXError error = AXUIElementCopyAttributeValue(element, attribute, &value);
    if (error != kAXErrorSuccess || !value) {
        return;
    }

    id object = CFBridgingRelease(value);
    if ([object isKindOfClass:[NSString class]]) {
        AppendClean(strings, object);
    } else if ([object isKindOfClass:[NSAttributedString class]]) {
        AppendClean(strings, [object string]);
    }
}

static void Collect(AXUIElementRef element, NSInteger depth, NSMutableArray<NSString *> *strings, NSMutableSet<NSNumber *> *visited, NSInteger *remaining) {
    if (depth > 22 || *remaining <= 0) {
        return;
    }

    NSNumber *key = @((NSUInteger)CFHash(element));
    if ([visited containsObject:key]) {
        return;
    }
    [visited addObject:key];
    *remaining -= 1;

    AppendAttribute(element, kAXTitleAttribute, strings);
    AppendAttribute(element, kAXValueAttribute, strings);
    AppendAttribute(element, kAXDescriptionAttribute, strings);
    AppendAttribute(element, kAXHelpAttribute, strings);

    NSArray *attributes = @[
        (__bridge NSString *)kAXChildrenAttribute,
        (__bridge NSString *)kAXVisibleChildrenAttribute,
        (__bridge NSString *)kAXWindowsAttribute,
        (__bridge NSString *)kAXFocusedWindowAttribute,
        (__bridge NSString *)kAXRowsAttribute,
        (__bridge NSString *)kAXColumnsAttribute,
        (__bridge NSString *)kAXContentsAttribute
    ];

    for (NSString *attribute in attributes) {
        CFTypeRef value = NULL;
        AXError error = AXUIElementCopyAttributeValue(element, (__bridge CFStringRef)attribute, &value);
        if (error != kAXErrorSuccess || !value) {
            continue;
        }

        id object = CFBridgingRelease(value);
        if ([object isKindOfClass:[NSArray class]]) {
            for (id child in object) {
                Collect((__bridge AXUIElementRef)child, depth + 1, strings, visited, remaining);
            }
        } else {
            Collect((__bridge AXUIElementRef)object, depth + 1, strings, visited, remaining);
        }
    }
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (!AXIsProcessTrusted()) {
            fprintf(stderr, "Accessibility permission is not enabled for this terminal/app.\n");
            return 2;
        }

        NSMutableArray<NSRunningApplication *> *apps = [NSMutableArray array];
        NSMutableSet<NSNumber *> *seenPIDs = [NSMutableSet set];
        for (NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications) {
            NSString *path = app.executableURL.path ?: @"";
            NSString *name = app.localizedName ?: @"";
            if ([path containsString:@"/Applications/Codex.app/"] ||
                [name containsString:@"Codex Helper"] ||
                [name isEqualToString:@"Codex"]) {
                if (![seenPIDs containsObject:@(app.processIdentifier)]) {
                    [seenPIDs addObject:@(app.processIdentifier)];
                    [apps addObject:app];
                }
            }
        }
        if (apps.count == 0) {
            fprintf(stderr, "Codex is not running.\n");
            return 3;
        }

        NSMutableArray<NSString *> *strings = [NSMutableArray array];
        for (NSRunningApplication *app in apps) {
            [strings addObject:[NSString stringWithFormat:@"__PROCESS__ %@ %@", @(app.processIdentifier), app.localizedName ?: app.executableURL.path ?: @"unknown"]];
            AXUIElementRef appElement = AXUIElementCreateApplication(app.processIdentifier);
            NSMutableSet<NSNumber *> *visited = [NSMutableSet set];
            NSInteger remaining = 8000;
            Collect(appElement, 0, strings, visited, &remaining);
            CFRelease(appElement);
        }

        NSString *joined = [strings componentsJoinedByString:@"\n"];
        puts(joined.UTF8String);

        CRDRateLimitSnapshot *snapshot = [CRDRateLimitParser parseText:joined];
        if (snapshot) {
            fprintf(stderr, "\nPARSED: %s\n", snapshot.menuBarTitle.UTF8String);
        } else {
            fprintf(stderr, "\nPARSED: no\n");
        }
    }
    return 0;
}

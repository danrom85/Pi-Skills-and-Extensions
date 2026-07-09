#import "AppDelegate.h"
#import "AccessibilityReader.h"
#import "RateLimitParser.h"

@interface CRDAppDelegate ()
@property(nonatomic, strong) NSStatusItem *statusItem;
@property(nonatomic, strong) NSMenu *menu;
@property(nonatomic, strong) CRDAccessibilityReader *reader;
@property(nonatomic, strong, nullable) NSTimer *timer;
@property(nonatomic, strong, nullable) CRDRateLimitSnapshot *lastSnapshot;
@property(nonatomic, strong, nullable) NSDate *lastUpdated;
@property(nonatomic, strong) CRDReaderResult *currentResult;
@property(nonatomic, assign) BOOL refreshInProgress;
@end

@implementation CRDAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];

    self.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    self.menu = [[NSMenu alloc] init];
    self.reader = [[CRDAccessibilityReader alloc] init];
    self.currentResult = [CRDReaderResult resultWithState:CRDReaderStateHidden snapshot:nil];

    [self updateStatusTitle];
    [self configureMenu];
    [self refresh:nil];

    self.timer = [NSTimer scheduledTimerWithTimeInterval:30
                                                  target:self
                                                selector:@selector(refresh:)
                                                userInfo:nil
                                                 repeats:YES];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    [self.timer invalidate];
}

- (void)refresh:(id)sender {
    if (self.refreshInProgress) {
        return;
    }
    self.refreshInProgress = YES;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        CRDReaderResult *result = [self.reader read];

        dispatch_async(dispatch_get_main_queue(), ^{
            self.refreshInProgress = NO;
            self.currentResult = result;

            if (self.currentResult.state == CRDReaderStateOK && self.currentResult.snapshot) {
                self.lastSnapshot = self.currentResult.snapshot;
                self.lastUpdated = [NSDate date];
            }

            [self writeStateLog];
            [self writeDebugDumpIfUseful];

            [self updateStatusTitle];
            [self configureMenu];
        });
    });
}

- (void)openCodex:(id)sender {
    NSURL *url = [NSURL fileURLWithPath:@"/Applications/Codex.app"];
    [[NSWorkspace sharedWorkspace] openApplicationAtURL:url
                                          configuration:[NSWorkspaceOpenConfiguration configuration]
                                      completionHandler:nil];
}

- (void)quit:(id)sender {
    [NSApp terminate:nil];
}

- (void)updateStatusTitle {
    NSStatusBarButton *button = self.statusItem.button;
    button.font = [NSFont monospacedDigitSystemFontOfSize:NSFont.systemFontSize weight:NSFontWeightRegular];
    button.title = [self statusTitle];
}

- (NSString *)statusTitle {
    switch (self.currentResult.state) {
        case CRDReaderStateOK:
            return [self.currentResult.snapshot menuBarTitle];
        case CRDReaderStatePermissionMissing:
            return [self lastOrFallback:@"Codex: unavailable"];
        case CRDReaderStateCodexClosed:
            return [self lastOrFallback:@"Codex: closed"];
        case CRDReaderStateHidden:
            return [self lastOrFallback:@"Codex: unavailable"];
    }
}

- (NSString *)lastOrFallback:(NSString *)fallback {
    if (!self.lastSnapshot) {
        return fallback;
    }

    if ([self isStale]) {
        return [NSString stringWithFormat:@"%@ stale", [self.lastSnapshot menuBarTitle]];
    }

    return [self.lastSnapshot menuBarTitle];
}

- (BOOL)isStale {
    if (!self.lastUpdated) {
        return YES;
    }
    return [[NSDate date] timeIntervalSinceDate:self.lastUpdated] > 120;
}

- (void)configureMenu {
    [self.menu removeAllItems];

    NSMenuItem *summary = [[NSMenuItem alloc] initWithTitle:[self summaryTitle] action:nil keyEquivalent:@""];
    summary.enabled = NO;
    [self.menu addItem:summary];

    NSMenuItem *updated = [[NSMenuItem alloc] initWithTitle:[self updatedTitle] action:nil keyEquivalent:@""];
    updated.enabled = NO;
    [self.menu addItem:updated];

    if (self.lastSnapshot.hourlyResetAt) {
        NSMenuItem *hourlyReset = [[NSMenuItem alloc] initWithTitle:[self resetTitleForDate:self.lastSnapshot.hourlyResetAt label:self.lastSnapshot.hourlyWindow] action:nil keyEquivalent:@""];
        hourlyReset.enabled = NO;
        [self.menu addItem:hourlyReset];
    }
    if (self.lastSnapshot.weeklyResetAt) {
        NSMenuItem *weeklyReset = [[NSMenuItem alloc] initWithTitle:[self resetTitleForDate:self.lastSnapshot.weeklyResetAt label:@"Weekly"] action:nil keyEquivalent:@""];
        weeklyReset.enabled = NO;
        [self.menu addItem:weeklyReset];
    }

    [self.menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *refresh = [[NSMenuItem alloc] initWithTitle:@"Refresh Now" action:@selector(refresh:) keyEquivalent:@"r"];
    refresh.target = self;
    [self.menu addItem:refresh];

    NSMenuItem *openCodex = [[NSMenuItem alloc] initWithTitle:@"Open Codex" action:@selector(openCodex:) keyEquivalent:@"o"];
    openCodex.target = self;
    [self.menu addItem:openCodex];

    NSMenuItem *debug = [[NSMenuItem alloc] initWithTitle:@"Save Debug Log" action:@selector(saveDebugDump:) keyEquivalent:@"d"];
    debug.target = self;
    [self.menu addItem:debug];

    [self.menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"Quit" action:@selector(quit:) keyEquivalent:@"q"];
    quit.target = self;
    [self.menu addItem:quit];

    self.statusItem.menu = self.menu;
}

- (void)saveDebugDump:(id)sender {
    [self writeDebugDumpIfUseful];
}

- (void)writeDebugDumpIfUseful {
    NSString *text = self.reader.lastCollectedText ?: @"";
    if (text.length == 0) {
        return;
    }

    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Logs/codex-rate-dock-appserver.txt"];
    [[self redactedDebugText:text] writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

- (NSString *)redactedDebugText:(NSString *)text {
    NSMutableString *redacted = [text mutableCopy];
    NSArray<NSString *> *patterns = @[
        @"\\\"installationId\\\"\\s*:\\s*\\\"[^\\\"]+\\\"",
        @"\\\"serverName\\\"\\s*:\\s*\\\"[^\\\"]+\\\"",
        @"\\\"codexHome\\\"\\s*:\\s*\\\"[^\\\"]+\\\"",
        @"/Users/[^/\\\"]+",
        @"RateLimitResetCredit_[A-Za-z0-9_]+"
    ];

    for (NSString *pattern in patterns) {
        NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:pattern options:0 error:nil];
        [regex replaceMatchesInString:redacted options:0 range:NSMakeRange(0, redacted.length) withTemplate:@"[redacted]"];
    }
    return redacted;
}

- (void)writeStateLog {
    NSString *state = @"unknown";
    switch (self.currentResult.state) {
        case CRDReaderStateOK:
            state = @"ok";
            break;
        case CRDReaderStatePermissionMissing:
            state = @"permission";
            break;
        case CRDReaderStateCodexClosed:
            state = @"closed";
            break;
        case CRDReaderStateHidden:
            state = @"hidden";
            break;
    }

    NSString *body = [NSString stringWithFormat:
        @"time=%@\nstate=%@\nrequests=%ld\nlines=%ld\nlastTitle=%@\n",
        [NSDate date],
        state,
        (long)self.reader.lastCandidateCount,
        (long)self.reader.lastCollectedStringCount,
        self.lastSnapshot ? self.lastSnapshot.menuBarTitle : @"none"
    ];

    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Logs/codex-rate-dock-state.txt"];
    [body writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

- (NSString *)summaryTitle {
    switch (self.currentResult.state) {
        case CRDReaderStateOK:
            return [self.currentResult.snapshot detailTitle];
        case CRDReaderStatePermissionMissing:
            return @"Codex usage unavailable";
        case CRDReaderStateCodexClosed:
            return @"Codex is not running";
        case CRDReaderStateHidden:
            if (self.lastSnapshot) {
                return [NSString stringWithFormat:@"Could not refresh. Last: %@", [self.lastSnapshot detailTitle]];
            }
            return @"Could not read Codex usage";
    }
}

- (NSString *)resetTitleForDate:(NSDate *)date label:(NSString *)label {
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.dateStyle = NSDateFormatterMediumStyle;
    formatter.timeStyle = NSDateFormatterShortStyle;
    return [NSString stringWithFormat:@"%@ resets: %@", label, [formatter stringFromDate:date]];
}

- (NSString *)updatedTitle {
    if (!self.lastUpdated) {
        return @"Last updated: never";
    }

    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.timeStyle = NSDateFormatterShortStyle;
    formatter.dateStyle = NSDateFormatterNoStyle;

    NSString *suffix = [self isStale] ? @" (stale)" : @"";
    return [NSString stringWithFormat:@"Last updated: %@%@", [formatter stringFromDate:self.lastUpdated], suffix];
}

@end

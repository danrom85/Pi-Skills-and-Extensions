#import "AccessibilityReader.h"
#import "RateLimitParser.h"

#import <AppKit/AppKit.h>

@implementation CRDReaderResult

+ (instancetype)resultWithState:(CRDReaderState)state snapshot:(CRDRateLimitSnapshot *)snapshot {
    CRDReaderResult *result = [[CRDReaderResult alloc] init];
    result->_state = state;
    result->_snapshot = snapshot;
    return result;
}

@end

@interface CRDAccessibilityReader ()
@property(nonatomic, copy, readwrite) NSString *lastCollectedText;
@property(nonatomic, assign, readwrite) NSInteger lastCandidateCount;
@property(nonatomic, assign, readwrite) NSInteger lastCollectedStringCount;
@end

@implementation CRDAccessibilityReader

- (CRDReaderResult *)read {
    NSString *codexPath = [self codexExecutablePath];
    if (!codexPath) {
        self.lastCollectedText = @"Codex executable not found. Checked /Applications/Codex.app, /Applications/ChatGPT.app, and ~/.codex/plugins/.plugin-appserver.";
        self.lastCandidateCount = 0;
        self.lastCollectedStringCount = 0;
        return [CRDReaderResult resultWithState:CRDReaderStateCodexClosed snapshot:nil];
    }

    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:codexPath];
    task.arguments = @[@"app-server", @"--analytics-default-enabled"];

    NSPipe *input = [NSPipe pipe];
    NSPipe *output = [NSPipe pipe];
    NSPipe *error = [NSPipe pipe];
    task.standardInput = input;
    task.standardOutput = output;
    task.standardError = error;

    NSDictionary *initialize = @{
        @"jsonrpc": @"2.0",
        @"id": @"init",
        @"method": @"initialize",
        @"params": @{
            @"clientInfo": @{@"name": @"Codex Rate Dock", @"version": @"2.0"},
            @"capabilities": [NSNull null]
        }
    };
    NSDictionary *rateLimits = @{
        @"jsonrpc": @"2.0",
        @"id": @"rate-limits",
        @"method": @"account/rateLimits/read",
        @"params": [NSNull null]
    };

    @try {
        [task launch];
    } @catch (NSException *exception) {
        self.lastCollectedText = exception.reason ?: @"Failed to launch Codex app-server";
        self.lastCandidateCount = 0;
        self.lastCollectedStringCount = 0;
        return [CRDReaderResult resultWithState:CRDReaderStateHidden snapshot:nil];
    }

    NSString *initializeLine = [[self jsonLineForObject:initialize] stringByAppendingString:@"\n"];
    [input.fileHandleForWriting writeData:[initializeLine dataUsingEncoding:NSUTF8StringEncoding]];
    [NSThread sleepForTimeInterval:0.5];

    NSString *rateLimitsLine = [[self jsonLineForObject:rateLimits] stringByAppendingString:@"\n"];
    [input.fileHandleForWriting writeData:[rateLimitsLine dataUsingEncoding:NSUTF8StringEncoding]];
    [NSThread sleepForTimeInterval:2.0];
    [input.fileHandleForWriting closeFile];

    NSData *stdoutData = [output.fileHandleForReading readDataToEndOfFile];
    NSData *stderrData = [error.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];

    NSString *stdoutText = [[NSString alloc] initWithData:stdoutData encoding:NSUTF8StringEncoding] ?: @"";
    NSString *stderrText = [[NSString alloc] initWithData:stderrData encoding:NSUTF8StringEncoding] ?: @"";
    self.lastCollectedText = [NSString stringWithFormat:@"%@\n%@", stdoutText, stderrText];

    NSArray<NSString *> *lines = [stdoutText componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet];
    self.lastCandidateCount = 1;
    self.lastCollectedStringCount = lines.count;

    for (NSString *line in lines) {
        CRDRateLimitSnapshot *snapshot = [CRDRateLimitParser parseAppServerJSONLine:line];
        if (snapshot) {
            return [CRDReaderResult resultWithState:CRDReaderStateOK snapshot:snapshot];
        }
    }

    if ([stderrText containsString:@"Sign in"] || [stdoutText containsString:@"requiresOpenaiAuth"]) {
        return [CRDReaderResult resultWithState:CRDReaderStateHidden snapshot:nil];
    }
    return [CRDReaderResult resultWithState:CRDReaderStateHidden snapshot:nil];
}

- (nullable NSString *)codexExecutablePath {
    NSArray<NSString *> *candidates = @[
        @"/Applications/Codex.app/Contents/Resources/codex",
        @"/Applications/ChatGPT.app/Contents/Resources/codex",
        [NSHomeDirectory() stringByAppendingPathComponent:@".codex/plugins/.plugin-appserver/codex"]
    ];

    NSFileManager *fileManager = [NSFileManager defaultManager];
    for (NSString *path in candidates) {
        if ([fileManager isExecutableFileAtPath:path]) {
            return path;
        }
    }
    return nil;
}

- (NSString *)jsonLineForObject:(id)object {
    NSData *data = [NSJSONSerialization dataWithJSONObject:object options:0 error:nil];
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"{}";
}

@end

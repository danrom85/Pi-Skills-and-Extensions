#import "../Sources/CodexRateDock/RateLimitParser.h"

#import <Foundation/Foundation.h>

static BOOL AssertEqual(CRDRateLimitSnapshot *actual, CRDRateLimitSnapshot *expected, NSString *name) {
    if ([actual isEqual:expected]) {
        printf("PASS %s\n", name.UTF8String);
        return YES;
    }

    printf("FAIL %s: expected %s, got %s\n",
           name.UTF8String,
           expected.description.UTF8String,
           actual.description.UTF8String);
    return NO;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        BOOL passed = YES;

        passed = AssertEqual(
            [CRDRateLimitParser parseText:@"Rate limits remaining 5h 97% 8:21 PM Weekly 84% May 12"],
            [[CRDRateLimitSnapshot alloc] initWithHourlyWindow:@"5h" hourlyPercent:97 weeklyPercent:84],
            @"compact sidebar text"
        ) && passed;

        passed = AssertEqual(
            [CRDRateLimitParser parseText:@"Rate limits remaining\n5h\n97%\n8:21 PM\nWeekly\n84%\nMay 12"],
            [[CRDRateLimitSnapshot alloc] initWithHourlyWindow:@"5h" hourlyPercent:97 weeklyPercent:84],
            @"newline separated accessibility text"
        ) && passed;

        passed = AssertEqual(
            [CRDRateLimitParser parseText:@"Something else Rate limits remaining 12 h 100% reset soon Weekly resets May 12 4%"],
            [[CRDRateLimitSnapshot alloc] initWithHourlyWindow:@"12h" hourlyPercent:100 weeklyPercent:4],
            @"spaced hour label and reset words"
        ) && passed;

        passed = AssertEqual(
            [CRDRateLimitParser parseText:@"5h 3% Weekly 88%"],
            [[CRDRateLimitSnapshot alloc] initWithHourlyWindow:@"5h" hourlyPercent:3 weeklyPercent:88],
            @"fallback without header"
        ) && passed;

        NSString *json = @"{\"id\":\"rate-limits\",\"result\":{\"rateLimits\":{\"limitId\":\"codex\",\"primary\":{\"usedPercent\":70,\"windowDurationMins\":300,\"resetsAt\":1778026882},\"secondary\":{\"usedPercent\":26,\"windowDurationMins\":10080,\"resetsAt\":1778593997}},\"rateLimitsByLimitId\":{\"codex\":{\"limitId\":\"codex\",\"primary\":{\"usedPercent\":70,\"windowDurationMins\":300,\"resetsAt\":1778026882},\"secondary\":{\"usedPercent\":26,\"windowDurationMins\":10080,\"resetsAt\":1778593997}}}}}";
        passed = AssertEqual(
            [CRDRateLimitParser parseAppServerJSONLine:json],
            [[CRDRateLimitSnapshot alloc] initWithHourlyWindow:@"5h" hourlyPercent:30 weeklyPercent:74],
            @"app-server rate limits json"
        ) && passed;

        return passed ? 0 : 1;
    }
}

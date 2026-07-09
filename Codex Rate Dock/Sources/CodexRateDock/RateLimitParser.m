#import "RateLimitParser.h"

@implementation CRDRateLimitSnapshot

- (instancetype)initWithHourlyWindow:(NSString *)hourlyWindow
                        hourlyPercent:(NSInteger)hourlyPercent
                         weeklyPercent:(NSInteger)weeklyPercent {
    return [self initWithHourlyWindow:hourlyWindow
                        hourlyPercent:hourlyPercent
                         weeklyPercent:weeklyPercent
                        hourlyResetAt:nil
                        weeklyResetAt:nil];
}

- (instancetype)initWithHourlyWindow:(NSString *)hourlyWindow
                        hourlyPercent:(NSInteger)hourlyPercent
                         weeklyPercent:(NSInteger)weeklyPercent
                        hourlyResetAt:(NSDate *)hourlyResetAt
                        weeklyResetAt:(NSDate *)weeklyResetAt {
    self = [super init];
    if (self) {
        _hourlyWindow = [hourlyWindow copy];
        _hourlyPercent = hourlyPercent;
        _weeklyPercent = weeklyPercent;
        _hourlyResetAt = hourlyResetAt;
        _weeklyResetAt = weeklyResetAt;
    }
    return self;
}

- (NSString *)menuBarTitle {
    return [NSString stringWithFormat:@"%@ %ld%% | W %ld%%",
            self.hourlyWindow,
            (long)self.hourlyPercent,
            (long)self.weeklyPercent];
}

- (NSString *)detailTitle {
    return [NSString stringWithFormat:@"Hourly: %@ %ld%%   Weekly: %ld%%",
            self.hourlyWindow,
            (long)self.hourlyPercent,
            (long)self.weeklyPercent];
}

- (BOOL)isEqual:(id)object {
    if (![object isKindOfClass:[CRDRateLimitSnapshot class]]) {
        return NO;
    }
    CRDRateLimitSnapshot *other = (CRDRateLimitSnapshot *)object;
    return [self.hourlyWindow isEqualToString:other.hourlyWindow] &&
        self.hourlyPercent == other.hourlyPercent &&
        self.weeklyPercent == other.weeklyPercent;
}

- (NSUInteger)hash {
    return self.hourlyWindow.hash ^ self.hourlyPercent ^ self.weeklyPercent;
}

- (NSString *)description {
    return [self menuBarTitle];
}

@end

@implementation CRDRateLimitParser

+ (nullable CRDRateLimitSnapshot *)parseText:(NSString *)text {
    NSString *normalized = [self normalizedText:text];
    NSString *searchArea = [self sectionAfterHeaderInText:normalized] ?: normalized;

    NSArray<NSString *> *hourly = [self firstMatchInText:searchArea
                                                 pattern:@"(?i)\\b(\\d+\\s*h)\\b[\\s\\S]{0,120}?\\b(\\d{1,3})\\s*%"];
    NSArray<NSString *> *weekly = [self firstMatchInText:searchArea
                                                 pattern:@"(?i)\\bWeekly\\b[\\s\\S]{0,120}?\\b(\\d{1,3})\\s*%"];

    if (hourly.count < 3 || weekly.count < 2) {
        return nil;
    }

    NSString *hourlyWindow = [hourly[1] stringByReplacingOccurrencesOfString:@" " withString:@""];
    NSInteger hourlyPercent = [self clampedPercent:[hourly[2] integerValue]];
    NSInteger weeklyPercent = [self clampedPercent:[weekly[1] integerValue]];

    return [[CRDRateLimitSnapshot alloc] initWithHourlyWindow:hourlyWindow
                                                hourlyPercent:hourlyPercent
                                                 weeklyPercent:weeklyPercent];
}

+ (nullable CRDRateLimitSnapshot *)parseAppServerJSONLine:(NSString *)line {
    NSString *trimmed = [line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (trimmed.length == 0) {
        return nil;
    }

    NSData *data = [trimmed dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) {
        return nil;
    }

    id object = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![object isKindOfClass:[NSDictionary class]]) {
        return nil;
    }

    NSDictionary *message = (NSDictionary *)object;
    if (![message[@"id"] isEqual:@"rate-limits"]) {
        return nil;
    }

    NSDictionary *result = [message[@"result"] isKindOfClass:[NSDictionary class]] ? message[@"result"] : nil;
    NSDictionary *rateLimits = nil;
    NSDictionary *byId = [result[@"rateLimitsByLimitId"] isKindOfClass:[NSDictionary class]] ? result[@"rateLimitsByLimitId"] : nil;
    if ([byId[@"codex"] isKindOfClass:[NSDictionary class]]) {
        rateLimits = byId[@"codex"];
    } else if ([result[@"rateLimits"] isKindOfClass:[NSDictionary class]]) {
        rateLimits = result[@"rateLimits"];
    }

    NSDictionary *primary = [rateLimits[@"primary"] isKindOfClass:[NSDictionary class]] ? rateLimits[@"primary"] : nil;
    NSDictionary *secondary = [rateLimits[@"secondary"] isKindOfClass:[NSDictionary class]] ? rateLimits[@"secondary"] : nil;
    if (!primary || !secondary) {
        return nil;
    }

    NSInteger primaryUsed = [self clampedPercent:[primary[@"usedPercent"] integerValue]];
    NSInteger secondaryUsed = [self clampedPercent:[secondary[@"usedPercent"] integerValue]];
    NSInteger windowMins = [primary[@"windowDurationMins"] integerValue];
    NSString *windowLabel = [self labelForWindowMinutes:windowMins];
    NSDate *primaryReset = [self dateFromUnixTimestamp:primary[@"resetsAt"]];
    NSDate *secondaryReset = [self dateFromUnixTimestamp:secondary[@"resetsAt"]];

    return [[CRDRateLimitSnapshot alloc] initWithHourlyWindow:windowLabel
                                                hourlyPercent:[self clampedPercent:100 - primaryUsed]
                                                 weeklyPercent:[self clampedPercent:100 - secondaryUsed]
                                                hourlyResetAt:primaryReset
                                                weeklyResetAt:secondaryReset];
}

+ (NSString *)normalizedText:(NSString *)text {
    NSString *withoutNBSP = [[text stringByReplacingOccurrencesOfString:@"\u00a0" withString:@" "]
        stringByReplacingOccurrencesOfString:@"\u202f" withString:@" "];
    NSArray<NSString *> *parts = [withoutNBSP componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSMutableArray<NSString *> *clean = [NSMutableArray array];

    for (NSString *part in parts) {
        if (part.length > 0) {
            [clean addObject:part];
        }
    }

    return [clean componentsJoinedByString:@" "];
}

+ (nullable NSString *)sectionAfterHeaderInText:(NSString *)text {
    NSRange range = [text rangeOfString:@"Rate limits remaining" options:NSCaseInsensitiveSearch];
    if (range.location == NSNotFound) {
        return nil;
    }
    NSUInteger start = NSMaxRange(range);
    return [text substringFromIndex:start];
}

+ (nullable NSArray<NSString *> *)firstMatchInText:(NSString *)text pattern:(NSString *)pattern {
    NSError *error = nil;
    NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:pattern options:0 error:&error];
    if (!regex) {
        return nil;
    }

    NSTextCheckingResult *match = [regex firstMatchInString:text options:0 range:NSMakeRange(0, text.length)];
    if (!match) {
        return nil;
    }

    NSMutableArray<NSString *> *captures = [NSMutableArray arrayWithCapacity:match.numberOfRanges];
    for (NSUInteger index = 0; index < match.numberOfRanges; index++) {
        NSRange range = [match rangeAtIndex:index];
        if (range.location == NSNotFound) {
            [captures addObject:@""];
        } else {
            [captures addObject:[text substringWithRange:range]];
        }
    }
    return captures;
}

+ (NSInteger)clampedPercent:(NSInteger)value {
    return MIN(100, MAX(0, value));
}

+ (nullable NSDate *)dateFromUnixTimestamp:(id)value {
    if (![value respondsToSelector:@selector(doubleValue)]) {
        return nil;
    }
    NSTimeInterval timestamp = [value doubleValue];
    return timestamp > 0 ? [NSDate dateWithTimeIntervalSince1970:timestamp] : nil;
}

+ (NSString *)labelForWindowMinutes:(NSInteger)minutes {
    if (minutes >= 10079) {
        return @"Weekly";
    }
    if (minutes > 0 && minutes % 60 == 0) {
        return [NSString stringWithFormat:@"%ldh", (long)(minutes / 60)];
    }
    return [NSString stringWithFormat:@"%ldm", (long)minutes];
}

@end

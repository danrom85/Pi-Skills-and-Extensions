#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface CRDRateLimitSnapshot : NSObject

@property(nonatomic, copy, readonly) NSString *hourlyWindow;
@property(nonatomic, assign, readonly) NSInteger hourlyPercent;
@property(nonatomic, assign, readonly) NSInteger weeklyPercent;
@property(nonatomic, strong, nullable, readonly) NSDate *hourlyResetAt;
@property(nonatomic, strong, nullable, readonly) NSDate *weeklyResetAt;

- (instancetype)initWithHourlyWindow:(NSString *)hourlyWindow
                        hourlyPercent:(NSInteger)hourlyPercent
                         weeklyPercent:(NSInteger)weeklyPercent;
- (instancetype)initWithHourlyWindow:(NSString *)hourlyWindow
                        hourlyPercent:(NSInteger)hourlyPercent
                         weeklyPercent:(NSInteger)weeklyPercent
                        hourlyResetAt:(nullable NSDate *)hourlyResetAt
                        weeklyResetAt:(nullable NSDate *)weeklyResetAt NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

- (NSString *)menuBarTitle;
- (NSString *)detailTitle;

@end

@interface CRDRateLimitParser : NSObject

+ (nullable CRDRateLimitSnapshot *)parseText:(NSString *)text;
+ (nullable CRDRateLimitSnapshot *)parseAppServerJSONLine:(NSString *)line;

@end

NS_ASSUME_NONNULL_END

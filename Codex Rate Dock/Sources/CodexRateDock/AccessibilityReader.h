#import <Foundation/Foundation.h>

@class CRDRateLimitSnapshot;

typedef NS_ENUM(NSInteger, CRDReaderState) {
    CRDReaderStatePermissionMissing,
    CRDReaderStateCodexClosed,
    CRDReaderStateHidden,
    CRDReaderStateOK
};

NS_ASSUME_NONNULL_BEGIN

@interface CRDReaderResult : NSObject

@property(nonatomic, assign, readonly) CRDReaderState state;
@property(nonatomic, strong, nullable, readonly) CRDRateLimitSnapshot *snapshot;

+ (instancetype)resultWithState:(CRDReaderState)state snapshot:(nullable CRDRateLimitSnapshot *)snapshot;

@end

@interface CRDAccessibilityReader : NSObject

@property(nonatomic, copy, readonly) NSString *lastCollectedText;
@property(nonatomic, assign, readonly) NSInteger lastCandidateCount;
@property(nonatomic, assign, readonly) NSInteger lastCollectedStringCount;

- (CRDReaderResult *)read;

@end

NS_ASSUME_NONNULL_END

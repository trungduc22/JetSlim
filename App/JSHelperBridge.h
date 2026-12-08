#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface JSHelperBridge : NSObject
+ (void)runCommand:(NSArray<NSString *> *)arguments completion:(void (^)(NSDictionary * _Nullable result, NSString * _Nullable error))completion;
+ (NSDictionary *)localMemoryFallback;
@end

NS_ASSUME_NONNULL_END

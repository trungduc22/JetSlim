#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface JSTheme : NSObject
+ (UIColor *)groupedBackground;
+ (UIColor *)cardBackground;
+ (UIColor *)pillBackground;
+ (UIColor *)separatorColor;
+ (UIColor *)accentBlue;
+ (UIColor *)accentTeal;
+ (UIColor *)accentGreen;
+ (UIColor *)accentAmber;
+ (UIColor *)accentRed;
+ (UIColor *)textPrimary;
+ (UIColor *)textSecondary;
+ (UIColor *)textTertiary;
+ (UIImage *)tabIconNamed:(NSString *)name selected:(BOOL)selected;
+ (void)styleNavigationBar:(UINavigationBar *)bar;
+ (void)styleTabBar:(UITabBar *)bar;
@end

NS_ASSUME_NONNULL_END

#import "JSTheme.h"

__attribute__((weak))
int32_t __isOSVersionAtLeast(int32_t major, int32_t minor, int32_t subminor) {
    NSOperatingSystemVersion ver = { major, minor, subminor };
    return [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:ver] ? 1 : 0;
}

@implementation JSTheme

+ (UIColor *)groupedBackground {
    if (@available(iOS 13.0, *)) return [UIColor systemGroupedBackgroundColor];
    return [UIColor colorWithRed:0.937 green:0.937 blue:0.957 alpha:1.0];
}

+ (UIColor *)cardBackground {
    if (@available(iOS 13.0, *)) return [UIColor secondarySystemGroupedBackgroundColor];
    return [UIColor whiteColor];
}

+ (UIColor *)pillBackground {
    if (@available(iOS 13.0, *)) return [UIColor secondarySystemFillColor];
    return [UIColor colorWithRed:0.46 green:0.46 blue:0.50 alpha:0.14];
}

+ (UIColor *)separatorColor {
    if (@available(iOS 13.0, *)) return [UIColor separatorColor];
    return [UIColor colorWithRed:0.24 green:0.24 blue:0.26 alpha:0.22];
}

+ (UIColor *)accentBlue {
    if (@available(iOS 13.0, *)) return [UIColor systemBlueColor];
    return [UIColor colorWithRed:0.0 green:0.478 blue:1.0 alpha:1.0];
}

+ (UIColor *)accentTeal {
    if (@available(iOS 13.0, *)) return [UIColor systemTealColor];
    return [UIColor colorWithRed:0.19 green:0.69 blue:0.78 alpha:1.0];
}

+ (UIColor *)accentGreen {
    if (@available(iOS 13.0, *)) return [UIColor systemGreenColor];
    return [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:1.0];
}

+ (UIColor *)accentAmber {
    if (@available(iOS 13.0, *)) return [UIColor systemOrangeColor];
    return [UIColor colorWithRed:1.0 green:0.58 blue:0.0 alpha:1.0];
}

+ (UIColor *)accentRed {
    if (@available(iOS 13.0, *)) return [UIColor systemRedColor];
    return [UIColor colorWithRed:1.0 green:0.23 blue:0.19 alpha:1.0];
}

+ (UIColor *)textPrimary {
    if (@available(iOS 13.0, *)) return [UIColor labelColor];
    return [UIColor blackColor];
}

+ (UIColor *)textSecondary {
    if (@available(iOS 13.0, *)) return [UIColor secondaryLabelColor];
    return [UIColor colorWithRed:0.42 green:0.42 blue:0.44 alpha:1.0];
}

+ (UIColor *)textTertiary {
    if (@available(iOS 13.0, *)) return [UIColor tertiaryLabelColor];
    return [UIColor colorWithRed:0.56 green:0.56 blue:0.58 alpha:1.0];
}

+ (UIImage *)tabIconNamed:(NSString *)name selected:(BOOL)selected {
    if (@available(iOS 13.0, *)) {
        NSString *sfName = selected ? @"memorychip.fill" : @"memorychip";
        if ([name isEqualToString:@"daemons"]) {
            sfName = selected ? @"slider.horizontal.3" : @"slider.horizontal.3";
        } else if ([name isEqualToString:@"jetsam"]) {
            sfName = selected ? @"gauge.high" : @"gauge";
        } else if ([name isEqualToString:@"sys"]) {
            sfName = selected ? @"gearshape.fill" : @"gearshape";
        } else if ([name isEqualToString:@"battery"]) {
            sfName = selected ? @"battery.100.bolt" : @"battery.100";
        }
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:(selected ? UIImageSymbolWeightSemibold : UIImageSymbolWeightRegular)];
        UIImage *sf = [UIImage systemImageNamed:sfName withConfiguration:cfg];
        if (sf) return sf;
    }

    CGFloat s = 25.0;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(s, s) format:fmt];
    UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        [[UIColor blackColor] setStroke];
        [[UIColor blackColor] setFill];
        CGFloat lw = 1.65;

        if ([name isEqualToString:@"ram"]) {
            CGRect chip = CGRectMake(5.5, 5.5, 14.0, 14.0);
            UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:chip cornerRadius:2.6];
            body.lineWidth = lw;
            if (selected) [body fill]; else [body stroke];
            CGContextSetLineWidth(c, lw);
            CGFloat ys[3] = { 8.5, 12.5, 16.5 };
            for (int i = 0; i < 3; i++) {
                CGContextMoveToPoint(c, 2.5, ys[i]); CGContextAddLineToPoint(c, 5.5, ys[i]);
                CGContextMoveToPoint(c, 19.5, ys[i]); CGContextAddLineToPoint(c, 22.5, ys[i]);
                CGContextMoveToPoint(c, ys[i], 2.5); CGContextAddLineToPoint(c, ys[i], 5.5);
                CGContextMoveToPoint(c, ys[i], 19.5); CGContextAddLineToPoint(c, ys[i], 22.5);
            }
            CGContextStrokePath(c);
        } else if ([name isEqualToString:@"daemons"]) {
            CGFloat ys[3] = { 6.5, 12.5, 18.5 };
            CGFloat knobs[3] = { 9.0, 16.5, 11.0 };
            for (int i = 0; i < 3; i++) {
                CGContextSetLineWidth(c, lw);
                CGContextMoveToPoint(c, 3.0, ys[i]);
                CGContextAddLineToPoint(c, 22.0, ys[i]);
                CGContextStrokePath(c);
                UIBezierPath *dot = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(knobs[i] - 2.3, ys[i] - 2.3, 4.6, 4.6)];
                if (selected) [dot fill];
                else {
                    [[UIColor whiteColor] setFill];
                    [dot fill];
                    [dot stroke];
                }
            }
        } else if ([name isEqualToString:@"sys"]) {
            CGPoint center = CGPointMake(12.5, 12.5);
            CGFloat innerR = 3.2;
            CGFloat outerR = 6.8;
            UIBezierPath *ring = [UIBezierPath bezierPathWithArcCenter:center radius:outerR startAngle:0 endAngle:(CGFloat)(M_PI * 2.0) clockwise:YES];
            ring.lineWidth = selected ? 2.2 : lw;
            [ring stroke];
            UIBezierPath *core = [UIBezierPath bezierPathWithArcCenter:center radius:innerR startAngle:0 endAngle:(CGFloat)(M_PI * 2.0) clockwise:YES];
            if (selected) [core fill]; else { core.lineWidth = lw; [core stroke]; }
            CGContextSetLineWidth(c, 2.0);
            for (int t = 0; t < 8; t++) {
                CGFloat a = (CGFloat)(t * M_PI / 4.0);
                CGContextMoveToPoint(c, center.x + cos(a) * (outerR - 0.3), center.y + sin(a) * (outerR - 0.3));
                CGContextAddLineToPoint(c, center.x + cos(a) * (outerR + 2.6), center.y + sin(a) * (outerR + 2.6));
            }
            CGContextStrokePath(c);
        } else if ([name isEqualToString:@"battery"]) {
            UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(2.5, 6.5, 17.5, 12.0) cornerRadius:2.4];
            body.lineWidth = lw;
            [body stroke];
            UIBezierPath *tip = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(20.5, 10.0, 2.0, 5.0) cornerRadius:0.8];
            [tip fill];
            UIBezierPath *fill = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4.8, 8.8, selected ? 12.9 : 9.5, 7.4) cornerRadius:1.1];
            [fill fill];
        } else {
            UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(12.5, 14.5) radius:9.0 startAngle:(CGFloat)(M_PI * 0.85) endAngle:(CGFloat)(M_PI * 2.15) clockwise:YES];
            arc.lineWidth = selected ? 2.2 : lw;
            arc.lineCapStyle = kCGLineCapRound;
            [arc stroke];
            CGContextSetLineWidth(c, 1.8);
            CGContextMoveToPoint(c, 12.5, 14.5);
            CGContextAddLineToPoint(c, 17.5, 9.0);
            CGContextStrokePath(c);
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.7, 12.7, 3.6, 3.6)] fill];
        }
    }];
    return [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

+ (void)styleNavigationBar:(UINavigationBar *)bar {
    if (!bar) return;
    bar.prefersLargeTitles = YES;
    bar.tintColor = [self accentBlue];
    if (@available(iOS 13.0, *)) {
        UINavigationBarAppearance *app = [UINavigationBarAppearance new];
        [app configureWithDefaultBackground];
        bar.standardAppearance = app;
        bar.scrollEdgeAppearance = app;
        bar.compactAppearance = app;
    } else {
        bar.translucent = YES;
    }
}

+ (void)styleTabBar:(UITabBar *)bar {
    if (!bar) return;
    bar.tintColor = [self accentBlue];
    if (@available(iOS 13.0, *)) {
        UITabBarAppearance *app = [UITabBarAppearance new];
        [app configureWithDefaultBackground];
        bar.standardAppearance = app;
#if defined(__IPHONE_15_0) && __IPHONE_OS_VERSION_MAX_ALLOWED >= __IPHONE_15_0
        if (@available(iOS 15.0, *)) {
            bar.scrollEdgeAppearance = app;
        }
#endif
    } else {
        bar.translucent = YES;
    }
}

@end

#import "JSAppDelegate.h"
#import "JSTheme.h"
#import "JSRamViewController.h"
#import "JSDaemonsViewController.h"
#import "JSJetsamViewController.h"
#import "JSSystemTweaksViewController.h"
#import "JSBatteryDeskViewController.h"

@implementation JSAppDelegate

- (UINavigationController *)wrapped:(UIViewController *)vc title:(NSString *)title icon:(NSString *)icon tag:(NSInteger)tag {
    vc.title = title;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [JSTheme styleNavigationBar:nav.navigationBar];
    nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:title
                                                   image:[JSTheme tabIconNamed:icon selected:NO]
                                           selectedImage:[JSTheme tabIconNamed:icon selected:YES]];
    nav.tabBarItem.tag = tag;
    return nav;
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application; (void)launchOptions;

    JSRamViewController *ramVC = [[JSRamViewController alloc] initWithNativeStyle];
    JSDaemonsViewController *daemonsVC = [[JSDaemonsViewController alloc] initWithNativeStyle];
    JSJetsamViewController *jetsamVC = [[JSJetsamViewController alloc] initWithNativeStyle];
    JSSystemTweaksViewController *sysVC = [[JSSystemTweaksViewController alloc] initWithNativeStyle];
    JSBatteryDeskViewController *batteryVC = [[JSBatteryDeskViewController alloc] initWithNativeStyle];

    UITabBarController *tabs = [UITabBarController new];
    [JSTheme styleTabBar:tabs.tabBar];
    tabs.viewControllers = @[
        [self wrapped:ramVC title:@"RAM" icon:@"ram" tag:0],
        [self wrapped:daemonsVC title:@"Daemons" icon:@"daemons" tag:1],
        [self wrapped:jetsamVC title:@"Jetsam" icon:@"jetsam" tag:2],
        [self wrapped:sysVC title:@"Hệ thống" icon:@"sys" tag:3],
        [self wrapped:batteryVC title:@"Pin & Bàn" icon:@"battery" tag:4],
    ];

    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    return YES;
}

@end

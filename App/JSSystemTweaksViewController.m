#import "JSSystemTweaksViewController.h"
#import "JSTheme.h"
#import "JSHelperBridge.h"

@implementation JSSystemTweaksViewController {
    NSArray<NSDictionary *> *_tweaks;
    NSString *_lastError;
    BOOL _busy;
}

- (instancetype)initWithNativeStyle {
    UITableViewStyle style = UITableViewStyleGrouped;
#if defined(__IPHONE_13_0) && __IPHONE_OS_VERSION_MAX_ALLOWED >= __IPHONE_13_0
    if (@available(iOS 13.0, *)) {
        style = UITableViewStyleInsetGrouped;
    }
#endif
    return [super initWithStyle:style];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Hệ thống";
    self.view.backgroundColor = [JSTheme groupedBackground];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Khôi phục"
                                                                               style:UIBarButtonItemStylePlain
                                                                              target:self
                                                                              action:@selector(restoreDefaultsTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Respring"
                                                                                style:UIBarButtonItemStyleDone
                                                                               target:self
                                                                               action:@selector(respringTapped)];
    _tweaks = @[];
    [self refreshTweaks];
}

- (void)refreshTweaks {
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"sys-status"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSSystemTweaksViewController *strong = weakSelf;
        if (!strong) return;
        if (err) {
            strong->_lastError = err;
        } else if ([res[@"sysTweaks"] isKindOfClass:NSArray.class]) {
            strong->_lastError = nil;
            strong->_tweaks = res[@"sysTweaks"];
        }
        [strong.tableView reloadData];
    }];
}

- (void)applyLitePresetTapped {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"sys-preset", @"lite"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSSystemTweaksViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if (err) {
            [strong showAlert:@"Lỗi" message:err];
        } else if ([res[@"sysTweaks"] isKindOfClass:NSArray.class]) {
            strong->_tweaks = res[@"sysTweaks"];
            [strong.tableView reloadData];
            [strong showAlert:@"Đã tối ưu hệ thống" message:@"Đã bật Giảm chuyển động, Giảm độ trong suốt (tắt Blur GPU), tắt gợi ý bàn phím, Spotlight/Siri nền, tự tải App Store, Analytics & Handoff.\n\nHãy bấm 'Respring' góc phải trên để hiệu lực đầy đủ."];
        }
    }];
}

- (void)restoreDefaultsTapped {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"sys-preset", @"restore"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSSystemTweaksViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if (err) {
            [strong showAlert:@"Lỗi" message:err];
        } else if ([res[@"sysTweaks"] isKindOfClass:NSArray.class]) {
            strong->_tweaks = res[@"sysTweaks"];
            [strong.tableView reloadData];
            [strong showAlert:@"Đã khôi phục mặc định" message:@"Các cài đặt hiệu năng hệ thống đã về mặc định ban đầu."];
        }
    }];
}

- (void)respringTapped {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Respring thiết bị?"
                                                                   message:@"Khởi động lại SpringBoard để áp dụng ngay các cài đặt giảm mờ/giảm chuyển động (không mất jailbreak)."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Respring" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *act) {
        (void)act;
        [JSHelperBridge runCommand:@[@"respring"] completion:^(NSDictionary *res, NSString *err) {
            (void)res; (void)err;
        }];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)showAlert:(NSString *)title message:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)switchToggled:(UISwitch *)sender {
    NSInteger row = sender.tag;
    if (row < 0 || row >= (NSInteger)_tweaks.count) return;
    NSDictionary *item = _tweaks[(NSUInteger)row];
    NSString *key = item[@"key"];
    BOOL target = sender.isOn;

    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"sys-set", key, target ? @"1" : @"0"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSSystemTweaksViewController *strong = weakSelf;
        if (!strong) return;
        if (err) {
            [sender setOn:!target animated:YES];
            [strong showAlert:@"Không lưu được cài đặt" message:err];
        } else if ([res[@"sysTweaks"] isKindOfClass:NSArray.class]) {
            strong->_tweaks = res[@"sysTweaks"];
            [strong.tableView reloadData];
        }
    }];
}

#pragma mark - TableView

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return 2;
    return MAX((NSInteger)1, (NSInteger)_tweaks.count);
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? @"Tối ưu nhanh" : @"Thiết lập giảm tải iOS";
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (section == 1) {
        return @"Các tùy chỉnh giao diện (Giảm độ trong suốt / Giảm chuyển động) cần Respring để SpringBoard nhận ngay. Bấm 'Khôi phục' bất kỳ lúc nào để hoàn tác 100%.";
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    if (indexPath.section == 0) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        cell.backgroundColor = [JSTheme cardBackground];
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Bật tất cả tùy chỉnh Siêu nhẹ (Khuyên dùng)";
            cell.textLabel.textColor = [JSTheme accentBlue];
            cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
            cell.detailTextLabel.text = @"Tắt Blur GPU, giảm hiệu ứng, tắt gợi ý bàn phím/Siri/Analytics/Handoff.";
            cell.detailTextLabel.textColor = [JSTheme textSecondary];
        } else {
            cell.textLabel.text = @"Respring để áp dụng thay đổi giao diện";
            cell.textLabel.textColor = [JSTheme accentGreen];
            cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
            cell.detailTextLabel.text = @"Khởi động lại SpringBoard (~3 giây), giữ nguyên Jailbreak.";
            cell.detailTextLabel.textColor = [JSTheme textSecondary];
        }
        return cell;
    }

    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.backgroundColor = [JSTheme cardBackground];
    if (_tweaks.count == 0) {
        cell.textLabel.text = _lastError ?: @"Đang tải thiết lập…";
        cell.textLabel.textColor = [JSTheme textSecondary];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    NSDictionary *item = _tweaks[(NSUInteger)indexPath.row];
    cell.textLabel.text = item[@"title"];
    cell.textLabel.textColor = [JSTheme textPrimary];
    cell.textLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    cell.detailTextLabel.text = item[@"detail"];
    cell.detailTextLabel.textColor = [JSTheme textSecondary];
    cell.detailTextLabel.numberOfLines = 2;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    UISwitch *sw = [UISwitch new];
    sw.onTintColor = [JSTheme accentBlue];
    sw.on = [item[@"enabled"] boolValue];
    sw.tag = indexPath.row;
    [sw addTarget:self action:@selector(switchToggled:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (indexPath.row == 0) [self applyLitePresetTapped];
        else [self respringTapped];
    }
}

@end

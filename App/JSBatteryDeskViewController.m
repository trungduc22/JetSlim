#import "JSBatteryDeskViewController.h"
#import "JSTheme.h"
#import "JSHelperBridge.h"

@implementation JSBatteryDeskViewController {
    NSDictionary *_telemetry;
    NSDictionary *_config;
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
    self.title = @"Pin & Bàn";
    self.view.backgroundColor = [JSTheme groupedBackground];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                                           target:self
                                                                                           action:@selector(refreshStatus)];
    [self refreshStatus];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshStatus];
}

- (void)refreshStatus {
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"charge-status"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSBatteryDeskViewController *strong = weakSelf;
        if (!strong) return;
        if (err) {
            strong->_lastError = err;
        } else {
            strong->_lastError = nil;
            strong->_telemetry = [res[@"telemetry"] isKindOfClass:NSDictionary.class] ? res[@"telemetry"] : nil;
            strong->_config = [res[@"config"] isKindOfClass:NSDictionary.class] ? res[@"config"] : nil;
        }
        [strong.tableView reloadData];
    }];
}

- (void)applyChargeConfigEnabled:(BOOL)enabled low:(NSInteger)low high:(NSInteger)high maxTemp:(NSInteger)maxTemp {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[
        @"charge-config",
        enabled ? @"1" : @"0",
        [NSString stringWithFormat:@"%ld", (long)low],
        [NSString stringWithFormat:@"%ld", (long)high],
        [NSString stringWithFormat:@"%ld", (long)maxTemp]
    ] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSBatteryDeskViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if ([res[@"telemetry"] isKindOfClass:NSDictionary.class]) strong->_telemetry = res[@"telemetry"];
        if ([res[@"config"] isKindOfClass:NSDictionary.class]) strong->_config = res[@"config"];
        [strong.tableView reloadData];
        if (err) {
            [strong showAlert:@"Thông báo IOKit / PMU" message:err];
        }
    }];
}

- (void)deskSwitchChanged:(UISwitch *)sender {
    if (_busy) {
        [sender setOn:!sender.isOn animated:YES];
        return;
    }
    _busy = YES;
    BOOL target = sender.isOn;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"desk-mode", target ? @"1" : @"0"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSBatteryDeskViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if ([res[@"telemetry"] isKindOfClass:NSDictionary.class]) strong->_telemetry = res[@"telemetry"];
        if ([res[@"config"] isKindOfClass:NSDictionary.class]) strong->_config = res[@"config"];
        [strong.tableView reloadData];
        if (err) {
            [strong showAlert:@"Desk Mode" message:err];
        } else if (target) {
            [strong showAlert:@"Đã bật Desk Mode 24/7" message:@"Đã kích hoạt Charge Limiter 40–80% (ngưỡng nhiệt 39°C), giảm tải daemon an toàn, giảm blur GPU và giữ RAM 512 MB cho BackThread."];
        }
    }];
}

- (void)limiterSwitchChanged:(UISwitch *)sender {
    NSInteger low = _config[@"lowPct"] ? [_config[@"lowPct"] integerValue] : 40;
    NSInteger high = _config[@"highPct"] ? [_config[@"highPct"] integerValue] : 80;
    NSInteger maxTemp = _config[@"maxTempC"] ? [_config[@"maxTempC"] integerValue] : 39;
    [self applyChargeConfigEnabled:sender.isOn low:low high:high maxTemp:maxTemp];
}

- (void)runTickNow {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"charge-tick"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSBatteryDeskViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if ([res[@"telemetry"] isKindOfClass:NSDictionary.class]) strong->_telemetry = res[@"telemetry"];
        if ([res[@"config"] isKindOfClass:NSDictionary.class]) strong->_config = res[@"config"];
        [strong.tableView reloadData];
        if (err) [strong showAlert:@"Kết quả Charge Tick" message:err];
    }];
}

- (void)emergencyRestoreCharging {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"charge-restore"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSBatteryDeskViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if ([res[@"telemetry"] isKindOfClass:NSDictionary.class]) strong->_telemetry = res[@"telemetry"];
        if ([res[@"config"] isKindOfClass:NSDictionary.class]) strong->_config = res[@"config"];
        [strong.tableView reloadData];
        if (err) {
            [strong showAlert:@"Lỗi khôi phục sạc" message:err];
        } else {
            [strong showAlert:@"Đã mở lại sạc" message:@"Charge Limiter & Desk Mode đã tắt và IsCharging được đặt về mặc định."];
        }
    }];
}

- (void)showAlert:(NSString *)title message:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return 3;
    if (section == 1) return 1;
    if (section == 2) return 4;
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    switch (section) {
        case 0: return @"Cảm biến Pin & IOKit PMU";
        case 1: return @"Desk Mode (BackThread 24/7)";
        case 2: return @"Charge Limiter (40–80%)";
        default: return @"Tác vụ & An toàn";
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (section == 3) {
        return @"Lưu ý phần cứng: Việc ghi IOKit AppleARMPMUCharger (IsCharging / ExternalChargeCapable) phụ thuộc vào kernel/PMU từng đời iPhone (iPhone 7/6s/6 iOS 10–12). LaunchDaemon kiểm tra mỗi 60 giây và tự mở lại sạc khi tắt chế độ, quá nhiệt hoặc gỡ gói JetSlim.";
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.backgroundColor = [JSTheme cardBackground];

    if (indexPath.section == 0) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        if (!_telemetry || ![_telemetry[@"available"] boolValue]) {
            cell.textLabel.text = _lastError ?: _telemetry[@"error"] ?: @"Đang đọc IOKit PMU…";
            cell.textLabel.textColor = [JSTheme textSecondary];
            return cell;
        }
        if (indexPath.row == 0) {
            NSInteger pct = [_telemetry[@"batteryPct"] integerValue];
            BOOL chg = [_telemetry[@"isCharging"] boolValue];
            BOOL ext = [_telemetry[@"externalConnected"] boolValue];
            cell.textLabel.text = [NSString stringWithFormat:@"Pin: %ld%% · %@", (long)pct, chg ? @"Đang sạc" : (ext ? @"Cắm nguồn (Tạm ngắt sạc)" : @"Dùng pin")];
            cell.textLabel.textColor = chg ? [JSTheme accentGreen] : [JSTheme textPrimary];
            cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
            cell.detailTextLabel.text = [NSString stringWithFormat:@"Driver: %@", _telemetry[@"service"] ?: @"IOKit"];
            cell.detailTextLabel.textColor = [JSTheme textSecondary];
        } else if (indexPath.row == 1) {
            double tempC = [_telemetry[@"tempC"] doubleValue];
            NSInteger mv = [_telemetry[@"voltageMv"] integerValue];
            NSInteger ma = [_telemetry[@"amperageMa"] integerValue];
            cell.textLabel.text = [NSString stringWithFormat:@"Nhiệt độ: %.1f°C · Điện áp: %ld mV", tempC, (long)mv];
            cell.textLabel.textColor = tempC >= 39.0 ? [JSTheme accentRed] : [JSTheme textPrimary];
            cell.detailTextLabel.text = [NSString stringWithFormat:@"Dòng tức thời: %ld mA", (long)ma];
            cell.detailTextLabel.textColor = [JSTheme textSecondary];
        } else {
            NSString *lastAct = [_config[@"lastAction"] isKindOfClass:NSString.class] ? _config[@"lastAction"] : @"Chưa chạy tick";
            cell.textLabel.text = @"Trạng thái vòng lặp 60s";
            cell.textLabel.textColor = [JSTheme textPrimary];
            cell.detailTextLabel.text = lastAct.length ? lastAct : @"Sẵn sàng";
            cell.detailTextLabel.textColor = [JSTheme textSecondary];
            cell.detailTextLabel.numberOfLines = 2;
        }
        return cell;
    }

    if (indexPath.section == 1) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.text = @"Bật Desk Mode cho máy cắm bàn";
        cell.textLabel.textColor = [JSTheme textPrimary];
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        cell.detailTextLabel.text = @"Giới hạn sạc 40–80%, ngắt sạc khi ≥39°C, giữ RAM 512MB cho BackThread, tắt blur GPU.";
        cell.detailTextLabel.textColor = [JSTheme textSecondary];
        cell.detailTextLabel.numberOfLines = 2;
        UISwitch *sw = [UISwitch new];
        sw.onTintColor = [JSTheme accentBlue];
        sw.on = [_config[@"deskModeEnabled"] boolValue];
        [sw addTarget:self action:@selector(deskSwitchChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }

    if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            NSInteger low = _config[@"lowPct"] ? [_config[@"lowPct"] integerValue] : 40;
            NSInteger high = _config[@"highPct"] ? [_config[@"highPct"] integerValue] : 80;
            NSInteger maxTemp = _config[@"maxTempC"] ? [_config[@"maxTempC"] integerValue] : 39;
            cell.textLabel.text = [NSString stringWithFormat:@"Tự động ngắt sạc (%ld–%ld%%, ≤%ld°C)", (long)low, (long)high, (long)maxTemp];
            cell.textLabel.textColor = [JSTheme textPrimary];
            cell.detailTextLabel.text = [_config[@"daemonInstalled"] boolValue] ? @"LaunchDaemon 60s sẵn sàng" : @"Chưa cài LaunchDaemon nền";
            cell.detailTextLabel.textColor = [JSTheme textSecondary];
            UISwitch *sw = [UISwitch new];
            sw.onTintColor = [JSTheme accentBlue];
            sw.on = [_config[@"enabled"] boolValue];
            [sw addTarget:self action:@selector(limiterSwitchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else {
            NSArray *presets = @[
                @{@"title": @"Ngưỡng 40–80% · Tối đa 39°C (Khuyên dùng 24/7)", @"low": @40, @"high": @80},
                @{@"title": @"Ngưỡng 50–80% · Tối đa 39°C (Cân bằng)", @"low": @50, @"high": @80},
                @{@"title": @"Ngưỡng 60–75% · Tối đa 38°C (Bảo vệ pin tối đa)", @"low": @60, @"high": @75},
            ];
            NSDictionary *p = presets[(NSUInteger)(indexPath.row - 1)];
            cell.textLabel.text = p[@"title"];
            cell.textLabel.textColor = [JSTheme accentBlue];
            cell.textLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        }
        return cell;
    }

    if (indexPath.row == 0) {
        cell.textLabel.text = @"Chạy kiểm tra ngưỡng sạc ngay";
        cell.textLabel.textColor = [JSTheme accentBlue];
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    } else {
        cell.textLabel.text = @"Mở lại sạc ngay (Khẩn cấp)";
        cell.textLabel.textColor = [JSTheme accentRed];
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        cell.detailTextLabel.text = @"Tắt Desk Mode & Charge Limiter và khôi phục IsCharging = YES.";
        cell.detailTextLabel.textColor = [JSTheme textSecondary];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 2 && indexPath.row >= 1) {
        if (indexPath.row == 1) [self applyChargeConfigEnabled:YES low:40 high:80 maxTemp:39];
        else if (indexPath.row == 2) [self applyChargeConfigEnabled:YES low:50 high:80 maxTemp:39];
        else if (indexPath.row == 3) [self applyChargeConfigEnabled:YES low:60 high:75 maxTemp:38];
    } else if (indexPath.section == 3) {
        if (indexPath.row == 0) [self runTickNow];
        else [self emergencyRestoreCharging];
    }
}

@end

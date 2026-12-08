#import "JSDaemonsViewController.h"
#import "JSTheme.h"
#import "JSHelperBridge.h"

@implementation JSDaemonsViewController {
    NSArray<NSDictionary *> *_daemons;
    NSArray<NSString *> *_sections;
    NSDictionary<NSString *, NSArray<NSDictionary *> *> *_grouped;
    NSString *_lastError;
    BOOL _busy;
}

- (instancetype)initWithNativeStyle {
    if (@available(iOS 13.0, *)) {
        return [super initWithStyle:UITableViewStyleInsetGrouped];
    }
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Daemons";
    self.view.backgroundColor = [JSTheme groupedBackground];

    UIBarButtonItem *modeBtn = [[UIBarButtonItem alloc] initWithTitle:@"Chế độ…"
                                                                style:UIBarButtonItemStyleDone
                                                               target:self
                                                               action:@selector(modesSheetTapped)];
    UIBarButtonItem *restoreBtn = [[UIBarButtonItem alloc] initWithTitle:@"Khôi phục"
                                                                   style:UIBarButtonItemStylePlain
                                                                  target:self
                                                                  action:@selector(restoreAllTapped)];
    self.navigationItem.rightBarButtonItem = modeBtn;
    self.navigationItem.leftBarButtonItem = restoreBtn;

    _daemons = @[];
    _sections = @[];
    _grouped = @{};
    _lastError = nil;
    [self refreshDaemons];
}

- (void)rebuildGroups {
    NSMutableArray *secOrder = [NSMutableArray new];
    NSMutableDictionary<NSString *, NSMutableArray *> *buckets = [NSMutableDictionary new];
    for (NSDictionary *d in _daemons) {
        NSString *cat = d[@"category"] ?: @"Khác";
        if (!buckets[cat]) {
            buckets[cat] = [NSMutableArray new];
            [secOrder addObject:cat];
        }
        [buckets[cat] addObject:d];
    }
    _sections = [secOrder copy];
    _grouped = [buckets copy];
}

- (void)refreshDaemons {
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"status"] completion:^(NSDictionary * _Nullable result, NSString * _Nullable error) {
        JSDaemonsViewController *strong = weakSelf;
        if (!strong) return;
        if (error) {
            strong->_lastError = error;
            [strong.tableView reloadData];
            return;
        }
        strong->_lastError = nil;
        if ([result[@"daemons"] isKindOfClass:NSArray.class]) {
            strong->_daemons = result[@"daemons"];
            [strong rebuildGroups];
            [strong.tableView reloadData];
        }
    }];
}

- (void)modesSheetTapped {
    if (_busy) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Chọn chế độ tối ưu Daemon"
                                                                   message:@"Có thể bật lại từng cái hoặc bấm Khôi phục bất cứ lúc nào."
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"Máy Bypass (Không SIM / Nghe gọi)" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        (void)a;
        [weakSelf bypassDisableTapped];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"An toàn (Máy có SIM)" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        (void)a;
        [weakSelf safeDisableTapped];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Khôi phục tất cả mặc định" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        (void)a;
        [weakSelf restoreAllTapped];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)runDaemonPreset:(NSString *)preset successTitle:(NSString *)successTitle summaryFormat:(NSString *)summaryFormat {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"daemon-preset", preset] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSDaemonsViewController *inner = weakSelf;
        if (!inner) return;
        inner->_busy = NO;
        if (err) {
            inner->_lastError = err;
            [inner showAlert:@"Lỗi" message:err];
            [inner.tableView reloadData];
        } else if ([res[@"daemons"] isKindOfClass:NSArray.class]) {
            inner->_lastError = nil;
            inner->_daemons = res[@"daemons"];
            [inner rebuildGroups];
            [inner.tableView reloadData];
            [inner showAlert:successTitle message:[NSString stringWithFormat:summaryFormat, (long)[res[@"changed"] integerValue]]];
        }
    }];
}

- (void)bypassDisableTapped {
    if (_busy) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Chế độ Máy Bypass (Không SIM / Sóng)?"
                                                                   message:@"Sẽ tắt CommCenter (Baseband/SIM), CallKit (Nghe gọi), SMS/iMessage, FaceTime, Voicemail, Hotspot, Find My + Analytics/Crash/OTA để tiết kiệm tối đa RAM.\n\nVẫn GIỮ NGUYÊN: Wi-Fi, Bluetooth, Âm thanh, Cydia/Sileo & hệ thống Bypass. Khuyến nghị respring hoặc khởi động lại sau khi tắt."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Kích hoạt Bypass" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        (void)a;
        [weakSelf runDaemonPreset:@"bypass"
                     successTitle:@"Đã bật chế độ Bypass"
                    summaryFormat:@"Đã tắt %ld daemon không cần thiết (Sóng/Nghe gọi/SMS/Log). Bấm Khôi phục bất kỳ lúc nào để bật lại."];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)safeDisableTapped {
    if (_busy) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Chế độ An toàn (Máy có SIM)?"
                                                                   message:@"Chỉ tắt nhóm daemon theo dõi/Analytics/Crash/OTA update không cần thiết (giữ nguyên Sóng, Nghe gọi, SMS, Ví, iCloud và mạng). Luôn bấm Khôi phục để bật lại bất cứ lúc nào."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Tắt ngay" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        (void)a;
        [weakSelf runDaemonPreset:@"safe"
                     successTitle:@"Hoàn tất"
                    summaryFormat:@"Đã tắt %ld daemon an toàn."];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)restoreAllTapped {
    [self runDaemonPreset:@"restore"
             successTitle:@"Đã khôi phục"
            summaryFormat:@"Đã bật lại %ld daemon."];
}

- (void)showAlert:(NSString *)title message:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)switchToggled:(UISwitch *)sender {
    NSInteger catIdx = sender.tag / 1000;
    NSInteger row = sender.tag % 1000;
    if (catIdx < 0 || catIdx >= (NSInteger)_sections.count) return;
    NSArray *items = _grouped[_sections[(NSUInteger)catIdx]];
    if (row < 0 || row >= (NSInteger)items.count) return;
    NSDictionary *d = items[(NSUInteger)row];
    NSString *ident = d[@"id"];
    BOOL targetOn = sender.isOn;

    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"daemon-set", ident, targetOn ? @"1" : @"0"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSDaemonsViewController *strong = weakSelf;
        if (!strong) return;
        if (err) {
            [sender setOn:!targetOn animated:YES];
            [strong showAlert:@"Không đổi được daemon" message:err];
        } else if ([res[@"daemons"] isKindOfClass:NSArray.class]) {
            strong->_lastError = nil;
            strong->_daemons = res[@"daemons"];
            [strong rebuildGroups];
            [strong.tableView reloadData];
        }
    }];
}

#pragma mark - TableView

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 1 + MAX(1, (NSInteger)_sections.count);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return 2;
    if (_sections.count == 0) return 1;
    NSInteger catIdx = section - 1;
    if (catIdx >= (NSInteger)_sections.count) return 0;
    return (NSInteger)_grouped[_sections[(NSUInteger)catIdx]].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return @"Chế độ tối ưu nhanh";
    if (_sections.count == 0) return @"Danh sách an toàn";
    return _sections[(NSUInteger)(section - 1)];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (_sections.count > 0 && section == (NSInteger)_sections.count) {
        return @"Chế độ Máy Bypass tắt toàn bộ sóng/baseband, nghe gọi, SMS/iMessage, FaceTime, Hotspot & Find My nhưng vẫn giữ nguyên Wi-Fi, Bluetooth, Âm thanh, Cydia/Sileo và hệ thống Bypass. Khuyến nghị respring hoặc khởi động lại sau khi tắt nhiều daemon.";
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"preset"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"preset"];
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Chế độ Máy Bypass (Không SIM / Sóng)";
            cell.detailTextLabel.text = @"Tắt CommCenter, Nghe gọi, SMS, FaceTime, Find My + Log/OTA · Giữ Wi-Fi, BT, Âm thanh & Bypass";
            cell.textLabel.textColor = [JSTheme accentAmber];
        } else {
            cell.textLabel.text = @"Chế độ An toàn (Máy có SIM)";
            cell.detailTextLabel.text = @"Chỉ tắt Analytics, Crash, Log & OTA update · Giữ nguyên sóng, nghe gọi & SIM";
            cell.textLabel.textColor = [JSTheme accentBlue];
        }
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        cell.detailTextLabel.textColor = [JSTheme textSecondary];
        cell.detailTextLabel.numberOfLines = 2;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return cell;
    }

    if (_sections.count == 0) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        empty.textLabel.numberOfLines = 0;
        if (_lastError.length > 0) {
            empty.textLabel.text = [NSString stringWithFormat:@"Lỗi helper: %@", _lastError];
            empty.textLabel.textColor = [JSTheme accentRed];
        } else {
            empty.textLabel.text = @"Đang đọc danh sách LaunchDaemons…";
            empty.textLabel.textColor = [JSTheme textSecondary];
        }
        return empty;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"daemon"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"daemon"];

    NSInteger catIdx = indexPath.section - 1;
    NSDictionary *d = _grouped[_sections[(NSUInteger)catIdx]][(NSUInteger)indexPath.row];
    BOOL enabled = [d[@"enabled"] boolValue];
    BOOL running = [d[@"running"] boolValue];

    cell.textLabel.text = [NSString stringWithFormat:@"%@%@", d[@"title"], running ? @" · Đang chạy" : @""];
    cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    cell.textLabel.textColor = enabled ? [JSTheme textPrimary] : [JSTheme textSecondary];
    cell.detailTextLabel.text = d[@"detail"];
    cell.detailTextLabel.textColor = [JSTheme textSecondary];
    cell.detailTextLabel.numberOfLines = 2;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    UISwitch *sw = [UISwitch new];
    sw.on = enabled;
    sw.tag = catIdx * 1000 + indexPath.row;
    [sw addTarget:self action:@selector(switchToggled:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (indexPath.row == 0) [self bypassDisableTapped];
        else [self safeDisableTapped];
    } else if (_sections.count == 0 && _lastError.length > 0) {
        [self refreshDaemons];
    }
}

@end

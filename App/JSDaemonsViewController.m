#import "JSDaemonsViewController.h"
#import "JSTheme.h"
#import "JSHelperBridge.h"

@implementation JSDaemonsViewController {
    NSArray<NSDictionary *> *_daemons;
    NSArray<NSString *> *_sections;
    NSDictionary<NSString *, NSArray<NSDictionary *> *> *_grouped;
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

    UIBarButtonItem *safeBtn = [[UIBarButtonItem alloc] initWithTitle:@"Tắt An toàn"
                                                                style:UIBarButtonItemStyleDone
                                                               target:self
                                                               action:@selector(safeDisableTapped)];
    UIBarButtonItem *restoreBtn = [[UIBarButtonItem alloc] initWithTitle:@"Khôi phục"
                                                                   style:UIBarButtonItemStylePlain
                                                                  target:self
                                                                  action:@selector(restoreAllTapped)];
    self.navigationItem.rightBarButtonItem = safeBtn;
    self.navigationItem.leftBarButtonItem = restoreBtn;

    _daemons = @[];
    _sections = @[];
    _grouped = @{};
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
        (void)error;
        JSDaemonsViewController *strong = weakSelf;
        if (!strong) return;
        if ([result[@"daemons"] isKindOfClass:NSArray.class]) {
            strong->_daemons = result[@"daemons"];
            [strong rebuildGroups];
            [strong.tableView reloadData];
        }
    }];
}

- (void)safeDisableTapped {
    if (_busy) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Tắt nhanh nhóm An toàn?"
                                                                   message:@"Sẽ tắt 12 daemon theo dõi/Analytics/Crash/OTA update không cần thiết (không đụng AssistiveTouch, Ví, iCloud hay mạng). Luôn bấm Khôi phục để bật lại bất cứ lúc nào."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Tắt ngay" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        (void)a;
        JSDaemonsViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = YES;
        [JSHelperBridge runCommand:@[@"daemon-preset", @"safe"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
            JSDaemonsViewController *inner = weakSelf;
            if (!inner) return;
            inner->_busy = NO;
            if (err) {
                [inner showAlert:@"Lỗi" message:err];
            } else if ([res[@"daemons"] isKindOfClass:NSArray.class]) {
                inner->_daemons = res[@"daemons"];
                [inner rebuildGroups];
                [inner.tableView reloadData];
                [inner showAlert:@"Hoàn tất" message:[NSString stringWithFormat:@"Đã tắt %ld daemon an toàn.", (long)[res[@"changed"] integerValue]]];
            }
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)restoreAllTapped {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"daemon-preset", @"restore"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSDaemonsViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if (err) {
            [strong showAlert:@"Lỗi" message:err];
        } else if ([res[@"daemons"] isKindOfClass:NSArray.class]) {
            strong->_daemons = res[@"daemons"];
            [strong rebuildGroups];
            [strong.tableView reloadData];
            [strong showAlert:@"Đã khôi phục" message:[NSString stringWithFormat:@"Đã bật lại %ld daemon.", (long)[res[@"changed"] integerValue]]];
        }
    }];
}

- (void)showAlert:(NSString *)title message:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)switchToggled:(UISwitch *)sender {
    NSInteger sec = sender.tag / 1000;
    NSInteger row = sender.tag % 1000;
    if (sec >= (NSInteger)_sections.count) return;
    NSArray *items = _grouped[_sections[sec]];
    if (row >= (NSInteger)items.count) return;
    NSDictionary *d = items[row];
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
            strong->_daemons = res[@"daemons"];
            [strong rebuildGroups];
            [strong.tableView reloadData];
        }
    }];
}

#pragma mark - TableView

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return MAX(1, (NSInteger)_sections.count);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (_sections.count == 0) return 1;
    return (NSInteger)_grouped[_sections[section]].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (_sections.count == 0) return @"Danh sách an toàn";
    return _sections[section];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (_sections.count > 0 && section == (NSInteger)_sections.count - 1) {
        return @"Chỉ các daemon đã kiểm duyệt an toàn mới được hiển thị để tránh treo SpringBoard hoặc mất sóng/Wi-Fi. Khuyến nghị respring hoặc khởi động lại sau khi tắt nhiều daemon.";
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (_sections.count == 0) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        empty.textLabel.text = @"Đang đọc danh sách LaunchDaemons…";
        empty.textLabel.textColor = [JSTheme textSecondary];
        return empty;
    }
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"daemon"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"daemon"];

    NSDictionary *d = _grouped[_sections[indexPath.section]][indexPath.row];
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
    sw.tag = indexPath.section * 1000 + indexPath.row;
    [sw addTarget:self action:@selector(switchToggled:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

@end

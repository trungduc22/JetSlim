#import "JSRamViewController.h"
#import "JSTheme.h"
#import "JSHelperBridge.h"

@implementation JSRamViewController {
    NSDictionary *_memory;
    NSArray<NSDictionary *> *_processes;
    NSTimer *_pollTimer;
    BOOL _busy;
    NSString *_bannerText;
    BOOL _bannerSuccess;

    UIView *_gaugeHeader;
    UILabel *_availBigLabel;
    UILabel *_detailLineLabel;
    UIView *_barTrack;
    UIView *_barActive;
    UIView *_barWired;
    UIView *_barCompressed;
    UILabel *_bannerLabel;
}

- (instancetype)initWithNativeStyle {
    if (@available(iOS 13.0, *)) {
        return [super initWithStyle:UITableViewStyleInsetGrouped];
    }
    return [super initWithStyle:UITableViewStyleGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"RAM";
    self.view.backgroundColor = [JSTheme groupedBackground];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                                            target:self
                                                                                            action:@selector(refreshAll)];
    _memory = [JSHelperBridge localMemoryFallback];
    _processes = @[];

    [self buildHeaderView];
    [self updateHeaderUI];
    [self refreshAll];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refreshAll];
    [_pollTimer invalidate];
    __weak typeof(self) weakSelf = self;
    _pollTimer = [NSTimer scheduledTimerWithTimeInterval:2.5 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        [weakSelf refreshMemoryOnly];
    }];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_pollTimer invalidate];
    _pollTimer = nil;
}

- (void)dealloc {
    [_pollTimer invalidate];
}

- (void)buildHeaderView {
    UIView *wrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 136)];
    UIView *card = [UIView new];
    card.backgroundColor = [JSTheme cardBackground];
    card.layer.cornerRadius = 14.0;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:card];

    _availBigLabel = [UILabel new];
    _availBigLabel.font = [UIFont monospacedDigitSystemFontOfSize:28.0 weight:UIFontWeightBold];
    _availBigLabel.textColor = [JSTheme textPrimary];
    _availBigLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:_availBigLabel];

    _detailLineLabel = [UILabel new];
    _detailLineLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
    _detailLineLabel.textColor = [JSTheme textSecondary];
    _detailLineLabel.numberOfLines = 2;
    _detailLineLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:_detailLineLabel];

    _barTrack = [UIView new];
    _barTrack.backgroundColor = [JSTheme pillBackground];
    _barTrack.layer.cornerRadius = 6.0;
    _barTrack.clipsToBounds = YES;
    _barTrack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:_barTrack];

    _barActive = [UIView new];
    _barActive.backgroundColor = [JSTheme accentBlue];
    [_barTrack addSubview:_barActive];

    _barWired = [UIView new];
    _barWired.backgroundColor = [JSTheme accentAmber];
    [_barTrack addSubview:_barWired];

    _barCompressed = [UIView new];
    _barCompressed.backgroundColor = [JSTheme accentTeal];
    [_barTrack addSubview:_barCompressed];

    _bannerLabel = [UILabel new];
    _bannerLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold];
    _bannerLabel.numberOfLines = 2;
    _bannerLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:_bannerLabel];

    [NSLayoutConstraint activateConstraints:@[
        [card.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:16],
        [card.trailingAnchor constraintEqualToAnchor:wrap.trailingAnchor constant:-16],
        [card.topAnchor constraintEqualToAnchor:wrap.topAnchor constant:10],
        [card.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor constant:-6],

        [_availBigLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [_availBigLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [_availBigLabel.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],

        [_barTrack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [_barTrack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [_barTrack.topAnchor constraintEqualToAnchor:_availBigLabel.bottomAnchor constant:10],
        [_barTrack.heightAnchor constraintEqualToConstant:12],

        [_detailLineLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [_detailLineLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [_detailLineLabel.topAnchor constraintEqualToAnchor:_barTrack.bottomAnchor constant:8],

        [_bannerLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [_bannerLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [_bannerLabel.topAnchor constraintEqualToAnchor:_detailLineLabel.bottomAnchor constant:4],
    ]];

    _gaugeHeader = wrap;
    self.tableView.tableHeaderView = _gaugeHeader;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutBarSegments];
}

- (void)layoutBarSegments {
    CGFloat w = _barTrack.bounds.size.width;
    CGFloat h = _barTrack.bounds.size.height;
    if (w <= 1.0) return;

    double total = MAX(256.0, [_memory[@"totalMB"] doubleValue]);
    double active = MAX(0.0, [_memory[@"activeMB"] doubleValue]);
    double wired = MAX(0.0, [_memory[@"wiredMB"] doubleValue]);
    double comp = MAX(0.0, [_memory[@"compressedMB"] doubleValue]);

    CGFloat wAct = (CGFloat)MIN(w, w * (active / total));
    CGFloat wWired = (CGFloat)MIN(w - wAct, w * (wired / total));
    CGFloat wComp = (CGFloat)MIN(w - wAct - wWired, w * (comp / total));

    _barWired.frame = CGRectMake(0, 0, wWired, h);
    _barActive.frame = CGRectMake(wWired, 0, wAct, h);
    _barCompressed.frame = CGRectMake(wWired + wAct, 0, wComp, h);
}

- (void)updateHeaderUI {
    double avail = [_memory[@"availableMB"] doubleValue];
    double total = [_memory[@"totalMB"] doubleValue];
    double active = [_memory[@"activeMB"] doubleValue];
    double wired = [_memory[@"wiredMB"] doubleValue];
    double comp = [_memory[@"compressedMB"] doubleValue];

    _availBigLabel.text = [NSString stringWithFormat:@"%.0f MB trống / %.0f MB", avail, total];
    _availBigLabel.textColor = (avail < 120.0) ? [JSTheme accentRed] : ((avail < 220.0) ? [JSTheme accentAmber] : [JSTheme accentGreen]);
    _detailLineLabel.text = [NSString stringWithFormat:@"Wired %.0f MB · Active %.0f MB · Compressed %.0f MB", wired, active, comp];
    _bannerLabel.text = _bannerText ?: @"";
    _bannerLabel.textColor = _bannerSuccess ? [JSTheme accentGreen] : [JSTheme accentRed];
    [self layoutBarSegments];
}

- (void)refreshMemoryOnly {
    NSDictionary *snap = [JSHelperBridge localMemoryFallback];
    _memory = snap;
    [self updateHeaderUI];
}

- (void)refreshAll {
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"procs"] completion:^(NSDictionary * _Nullable result, NSString * _Nullable error) {
        JSRamViewController *strong = weakSelf;
        if (!strong) return;
        if (error) {
            strong->_bannerSuccess = NO;
            strong->_bannerText = error;
            [strong updateHeaderUI];
            return;
        }
        if (!strong->_bannerSuccess) {
            strong->_bannerText = nil;
        }
        if ([result[@"memory"] isKindOfClass:NSDictionary.class]) {
            strong->_memory = result[@"memory"];
        }
        if ([result[@"processes"] isKindOfClass:NSArray.class]) {
            strong->_processes = result[@"processes"];
        }
        [strong updateHeaderUI];
        [strong.tableView reloadData];
    }];
}

- (void)runPurgeNow {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"purge"] completion:^(NSDictionary * _Nullable result, NSString * _Nullable error) {
        JSRamViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if (error) {
            strong->_bannerSuccess = NO;
            strong->_bannerText = error;
        } else {
            if ([result[@"memory"] isKindOfClass:NSDictionary.class]) strong->_memory = result[@"memory"];
            double freed = [result[@"freedMB"] doubleValue];
            NSInteger kb = [result[@"cleanedKB"] integerValue];
            NSInteger stopped = [result[@"stoppedDaemons"] integerValue];
            strong->_bannerSuccess = YES;
            strong->_bannerText = [NSString stringWithFormat:@"Đã dọn: +%.0f MB khả dụng · %ld KB cache · %ld daemon", freed, (long)kb, (long)stopped];
        }
        [strong updateHeaderUI];
        [strong refreshAll];
    }];
}

- (void)boostOpenApps {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"boost-apps", @"512"] completion:^(NSDictionary * _Nullable result, NSString * _Nullable error) {
        JSRamViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if (error) {
            strong->_bannerSuccess = NO;
            strong->_bannerText = error;
        } else {
            NSInteger count = [result[@"boosted"] integerValue];
            strong->_bannerSuccess = YES;
            strong->_bannerText = [NSString stringWithFormat:@"Đã nới Jetsam lên 512 MB cho %ld app đang chạy (không cần reboot)", (long)count];
        }
        [strong updateHeaderUI];
    }];
}

#pragma mark - TableView

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? 2 : (NSInteger)_processes.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? @"Tác vụ nhanh" : @"Tiến trình nổi bật (CPU / RAM)";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"action"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"action"];
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Giải phóng RAM & Dọn Cache WebKit";
            cell.detailTextLabel.text = @"Xóa cache WebKit/Crash & dọn daemon đã tắt đang sót lại";
            cell.textLabel.textColor = [JSTheme accentBlue];
        } else {
            cell.textLabel.text = @"Nới Jetsam tức thì cho App đang mở (512 MB)";
            cell.detailTextLabel.text = @"Cho phép Reynard, BackThread, Safari ăn thêm RAM không bị văng";
            cell.textLabel.textColor = [JSTheme accentTeal];
        }
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        cell.detailTextLabel.textColor = [JSTheme textSecondary];
        cell.detailTextLabel.numberOfLines = 2;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"proc"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"proc"];
    NSDictionary *p = _processes[indexPath.row];
    NSString *name = p[@"name"] ?: @"?";
    int pid = [p[@"pid"] intValue];
    double rss = [p[@"rssMB"] doubleValue];
    double cpuPct = [p[@"cpuPct"] doubleValue];
    BOOL killable = [p[@"killable"] boolValue];

    cell.textLabel.text = [NSString stringWithFormat:@"%@ (%d)", name, pid];
    cell.textLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    cell.textLabel.textColor = (cpuPct >= 25.0) ? [JSTheme accentRed] : [JSTheme textPrimary];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"CPU %.0f%% · %.1f MB", cpuPct, rss];
    cell.detailTextLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.5 weight:UIFontWeightSemibold];
    if (cpuPct >= 25.0) {
        cell.detailTextLabel.textColor = [JSTheme accentRed];
    } else if (cpuPct >= 10.0 || rss >= 80.0) {
        cell.detailTextLabel.textColor = [JSTheme accentAmber];
    } else {
        cell.detailTextLabel.textColor = [JSTheme textSecondary];
    }
    cell.selectionStyle = killable ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (indexPath.row == 0) [self runPurgeNow];
        else [self boostOpenApps];
        return;
    }

    NSDictionary *p = _processes[indexPath.row];
    NSString *name = p[@"name"] ?: @"Process";
    int pid = [p[@"pid"] intValue];
    double rss = [p[@"rssMB"] doubleValue];
    double cpuPct = [p[@"cpuPct"] doubleValue];
    BOOL killable = [p[@"killable"] boolValue];

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"%@ (PID %d)", name, pid]
                                                                   message:[NSString stringWithFormat:@"CPU %.1f%% · %.1f MB RAM", cpuPct, rss]
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"Nới Jetsam lên 512 MB" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        (void)a;
        [JSHelperBridge runCommand:@[@"boost-pid", [NSString stringWithFormat:@"%d", pid], @"512"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
            (void)res;
            JSRamViewController *strong = weakSelf;
            if (!strong) return;
            strong->_bannerSuccess = (err == nil);
            strong->_bannerText = err ?: [NSString stringWithFormat:@"Đã nới Jetsam 512 MB cho %@ (%d)", name, pid];
            [strong updateHeaderUI];
        }];
    }]];
    if (killable) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"Tắt tiến trình (giải phóng RAM)" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
            (void)a;
            [JSHelperBridge runCommand:@[@"kill-pid", [NSString stringWithFormat:@"%d", pid]] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
                (void)res;
                JSRamViewController *strong = weakSelf;
                if (!strong) return;
                strong->_bannerSuccess = (err == nil);
                strong->_bannerText = err ?: [NSString stringWithFormat:@"Đã gửi tắt %@ (%d)", name, pid];
                [strong updateHeaderUI];
                [strong refreshAll];
            }];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}

@end

#import "JSJetsamViewController.h"
#import "JSTheme.h"
#import "JSHelperBridge.h"

@implementation JSJetsamViewController {
    NSString *_model;
    NSString *_jetsamPath;
    NSString *_activePreset;
    BOOL _hasBackup;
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
    self.title = @"Jetsam";
    self.view.backgroundColor = [JSTheme groupedBackground];
    _model = @"--";
    _jetsamPath = @"";
    _activePreset = @"default";
    [self refreshJetsamState];
}

- (void)refreshJetsamState {
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"status"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        (void)err;
        JSJetsamViewController *strong = weakSelf;
        if (!strong || !res) return;
        strong->_model = res[@"model"] ?: @"--";
        strong->_jetsamPath = res[@"jetsamPath"] ?: @"";
        strong->_activePreset = res[@"jetsamPreset"] ?: @"default";
        strong->_hasBackup = [res[@"hasJetsamBackup"] boolValue];
        [strong.tableView reloadData];
    }];
}

- (void)applyPreset:(NSString *)preset label:(NSString *)label {
    if (_busy) return;
    _busy = YES;
    __weak typeof(self) weakSelf = self;
    [JSHelperBridge runCommand:@[@"jetsam-preset", preset] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
        JSJetsamViewController *strong = weakSelf;
        if (!strong) return;
        strong->_busy = NO;
        if (err) {
            [strong showAlert:@"Lỗi Jetsam" message:err];
        } else {
            strong->_activePreset = res[@"jetsamPreset"] ?: preset;
            strong->_hasBackup = [res[@"hasJetsamBackup"] boolValue];
            [strong.tableView reloadData];
            NSString *note = [preset isEqualToString:@"default"]
                ? @"Đã khôi phục cấu hình Jetsam gốc của Apple. Reboot hoặc userspace reboot để kernel nạp lại."
                : [NSString stringWithFormat:@"Đã áp dụng \"%@\" (đã tự giữ bản sao lưu gốc .orig.bak). Reboot hoặc userspace reboot để áp dụng toàn hệ thống.", label];
            [strong showAlert:@"Thành công" message:note];
        }
    }];
}

- (void)promptCustomBundleOverride {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Nới Jetsam theo Bundle ID"
                                                                   message:@"Ví dụ: com.minhton.reynard hoặc app.backthread.companion"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"Bundle ID (vd: com.minhton.reynard)";
        tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
        tf.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"Giới hạn RAM (MB), mặc định 512";
        tf.keyboardType = UIKeyboardTypeNumberPad;
        tf.text = @"512";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"Lưu" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        (void)a;
        JSJetsamViewController *strong = weakSelf;
        UIAlertController *sa = weakAlert;
        if (!strong || !sa) return;
        NSString *bid = [sa.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSInteger mb = [sa.textFields[1].text integerValue];
        if (mb <= 0) mb = 512;
        if (!bid.length) return;
        [JSHelperBridge runCommand:@[@"jetsam-override", bid, [NSString stringWithFormat:@"%ld", (long)mb]] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
            (void)res;
            if (err) [strong showAlert:@"Lỗi" message:err];
            else [strong showAlert:@"Đã lưu Override" message:[NSString stringWithFormat:@"%@ -> %ld MB trong jetsamproperties.", bid, (long)mb]];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showAlert:(NSString *)title message:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - TableView

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return 3;
    if (section == 1) return 2;
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return @"Chế độ Jetsam lâu dài (jetsamproperties)";
    if (section == 1) return @"Nới Jetsam Tức Thì (Không cần Reboot)";
    return @"Thông tin thiết bị";
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) {
        return @"Bản gốc của Apple được tự động sao lưu lần đầu sang .jetslim.orig.bak để khôi phục an toàn bất cứ lúc nào.";
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"jsCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"jsCell"];
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.textLabel.textColor = [JSTheme textPrimary];
    cell.detailTextLabel.textColor = [JSTheme textSecondary];
    cell.detailTextLabel.numberOfLines = 2;

    if (indexPath.section == 0) {
        NSArray *keys = @[@"default", @"lenient", @"max1gb"];
        NSArray *titles = @[@"Mặc định Apple (Khôi phục gốc)", @"Dễ tính (+40% hạn mức App)", @"Siêu thoáng cho máy 1GB RAM (+65%)"];
        NSArray *subs = @[
            @"Khôi phục nguyên bản com.apple.jetsamproperties từ .orig.bak",
            @"Nới hạn mức soft/hard cho app người dùng, giữ ổn định hệ thống",
            @"Ưu tiên Reynard / Safari / BackThread lên 512–600 MB, siết nhẹ daemon nền"
        ];
        cell.textLabel.text = titles[indexPath.row];
        cell.detailTextLabel.text = subs[indexPath.row];
        if ([_activePreset isEqualToString:keys[indexPath.row]]) {
            cell.accessoryType = UITableViewCellAccessoryCheckmark;
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Nới mọi App đang chạy lên 512 MB ngay";
            cell.detailTextLabel.text = @"Gọi memorystatus_control trực tiếp kernel (tác dụng ngay lập tức)";
            cell.textLabel.textColor = [JSTheme accentBlue];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = @"Thêm Override riêng theo Bundle ID";
            cell.detailTextLabel.text = @"Ghi hạn mức ưu tiên lâu dài cho app cụ thể";
            cell.textLabel.textColor = [JSTheme accentTeal];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else {
        if (indexPath.row == 0) {
            cell.textLabel.text = [NSString stringWithFormat:@"Model: %@", _model];
            cell.detailTextLabel.text = _jetsamPath.length ? _jetsamPath.lastPathComponent : @"Đang quét…";
        } else {
            cell.textLabel.text = _hasBackup ? @"Đã có Backup gốc Apple" : @"Chưa tạo Backup gốc";
            cell.detailTextLabel.text = _hasBackup ? @"An toàn: có thể quay về Mặc định bất kỳ lúc nào" : @"Sẽ tự tạo khi chọn chế độ lần đầu";
            cell.textLabel.textColor = _hasBackup ? [JSTheme accentGreen] : [JSTheme textSecondary];
        }
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        NSArray *keys = @[@"default", @"lenient", @"max1gb"];
        NSArray *titles = @[@"Mặc định Apple", @"Dễ tính (+40%)", @"Siêu thoáng 1GB RAM"];
        [self applyPreset:keys[indexPath.row] label:titles[indexPath.row]];
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            __weak typeof(self) weakSelf = self;
            [JSHelperBridge runCommand:@[@"boost-apps", @"512"] completion:^(NSDictionary * _Nullable res, NSString * _Nullable err) {
                JSJetsamViewController *strong = weakSelf;
                if (!strong) return;
                if (err) [strong showAlert:@"Lỗi" message:err];
                else [strong showAlert:@"Đã nới tức thì" message:[NSString stringWithFormat:@"Đã nâng giới hạn Jetsam lên 512 MB cho %ld tiến trình app.", (long)[res[@"boosted"] integerValue]]];
            }];
        } else {
            [self promptCustomBundleOverride];
        }
    }
}

@end

#import <Foundation/Foundation.h>
#import <mach/mach.h>
#import <mach/mach_host.h>
#import <mach/mach_time.h>
#import <sys/sysctl.h>
#import <sys/stat.h>
#import <spawn.h>
#import <signal.h>
#import <dlfcn.h>
#import <unistd.h>
#import <dirent.h>

extern char **environ;

#define JS_MEMCTRL_SET_HWM        5
#define JS_MEMCTRL_SET_TASK_LIMIT 6
#define JS_PROC_PIDTASKINFO       4

typedef int (*js_memctrl_fn)(uint32_t command, int32_t pid, uint32_t flags, void *buffer, size_t buffersize);
typedef int (*js_proc_pidinfo_fn)(int pid, int flavor, uint64_t arg, void *buffer, int buffersize);
typedef int (*js_proc_pidpath_fn)(int pid, void *buffer, uint32_t buffersize);

struct js_proc_taskinfo {
    uint64_t pti_virtual_size;
    uint64_t pti_resident_size;
    uint64_t pti_total_user;
    uint64_t pti_total_system;
    uint64_t pti_threads_user;
    uint64_t pti_threads_system;
    int32_t  pti_policy;
    int32_t  pti_faults;
    int32_t  pti_pageins;
    int32_t  pti_cow_faults;
    int32_t  pti_messages_sent;
    int32_t  pti_messages_received;
    int32_t  pti_syscalls_mach;
    int32_t  pti_syscalls_unix;
    int32_t  pti_csw;
    int32_t  pti_threadnum;
    int32_t  pti_numrunning;
    int32_t  pti_priority;
};

typedef struct {
    const char *identifier;
    const char *title;
    const char *category;
    const char *detail;
    BOOL safeAutoDisable;
    BOOL bypassAutoDisable;
    BOOL heatRisk;
} JSDaemonSpec;

static const JSDaemonSpec kAllowedDaemons[] = {
    // Máy Bypass (Không SIM / Sóng / Nghe gọi / Nhắn tin) - Giữ nguyên Wi-Fi, Bluetooth, Audio, Cydia/Sileo
    {"com.apple.vmd",                           "Voicemail Daemon",             "Máy Bypass (Không SIM)", "Hộp thư thoại nhà mạng",                                 NO,  YES, NO},
    {"com.apple.MobileInternetSharing",         "Personal Hotspot (4G)",        "Máy Bypass (Không SIM)", "Phát Wi-Fi từ mạng di động",                            NO,  YES, NO},
    {"com.apple.carkitd",                       "CarPlay / CarKit",             "Máy Bypass (Không SIM)", "Kết nối xe hơi CarPlay",                                NO,  YES, NO},
    {"com.apple.findmydeviced",                 "Find My iPhone",               "Máy Bypass (Không SIM)", "Dịch vụ Tìm iPhone nền",                                NO,  YES, NO},
    {"com.apple.icloud.fmfd",                   "Find My Friends",              "Máy Bypass (Không SIM)", "Chia sẻ vị trí Find My Friends",                        NO,  YES, NO},
    {"com.apple.familycircled",                 "Family Sharing",               "Máy Bypass (Không SIM)", "Đồng bộ Chia sẻ trong gia đình iCloud",                 NO,  YES, NO},

    // Cập nhật iOS & Theo dõi / Log (An toàn cho mọi máy)
    {"com.apple.mobile.softwareupdated",        "OTA Software Update",   "Cập nhật iOS",     "Tải & kiểm tra cập nhật iOS tự động",   YES, NO,  NO},
    {"com.apple.OTATaskingAgent",               "OTA Tasking Agent",     "Cập nhật iOS",     "Tác vụ nền kiểm tra firmware OTA",      YES, NO,  NO},
    {"com.apple.softwareupdateservicesd",       "Software Update Svcs",  "Cập nhật iOS",     "Dịch vụ nền kiểm tra bản nâng cấp",     YES, NO,  NO},
    {"com.apple.mobile.obliterated",            "Remote Wipe / Obliterate","Cập nhật iOS",   "Dịch vụ xóa máy từ xa khi reset",       YES, NO,  NO},
    {"com.apple.analyticsd",                    "Apple Analytics",       "Theo dõi & Log",   "Thu thập thống kê phân tích nền",       YES, NO,  NO},
    {"com.apple.osanalytics.osanalyticshelper", "OS Analytics Helper",   "Theo dõi & Log",   "Ghi nhật ký chẩn đoán hệ thống",       YES, NO,  NO},
    {"com.apple.rtcreportingd",                 "RTC Reporting",         "Theo dõi & Log",   "Gửi thống kê chất lượng media/call",    YES, NO,  NO},
    {"com.apple.parsec-fbf",                    "Parsec Feedback",       "Theo dõi & Log",   "Gửi thống kê tìm kiếm Spotlight/Siri",  YES, NO,  NO},
    {"com.apple.ap.adprivacyd",                 "Ad Privacy Daemon",     "Theo dõi & Log",   "Theo dõi quảng cáo App Store nền",      YES, NO,  NO},
    {"com.apple.adid",                          "Advertising ID Daemon", "Theo dõi & Log",   "Cấp ID quảng cáo Apple nền",            YES, NO,  NO},
    {"com.apple.ReportCrash",                   "ReportCrash",           "Theo dõi & Log",   "Tạo file báo cáo khi app lỗi",          YES, NO,  NO},
    {"com.apple.CrashReporterSupportHelper",    "Crash Support Helper",  "Theo dõi & Log",   "Hỗ trợ thu thập file crash",            YES, NO,  NO},
    {"com.apple.CrashHousekeeping",             "Crash Housekeeping",    "Theo dõi & Log",   "Dọn dẹp báo cáo crash nền",             YES, NO,  NO},
    {"com.apple.logd_reporter",                 "Logd Reporter",         "Theo dõi & Log",   "Tổng hợp & đẩy nhật ký hệ thống",       YES, NO,  NO},
    {"com.apple.spindump",                      "Spindump",              "Theo dõi & Log",   "Ghi dump khi tiến trình phản hồi chậm", YES, NO,  NO},

    // Siri, AI & Quét nền (Ăn nhiều RAM/CPU ngầm)
    {"com.apple.suggestd",                      "Siri Suggestions AI",   "Siri, AI & iCloud nền", "Quét Mail/Tin nhắn để gợi ý (ngốn RAM/CPU)",   YES, NO,  NO},
    {"com.apple.parsecd",                       "Spotlight Web / Parsec","Siri, AI & iCloud nền", "Gợi ý tìm kiếm web cho Spotlight/Safari",    YES, NO,  NO},
    {"com.apple.photoanalysisd",                "Photo Analysis AI",     "Siri, AI & iCloud nền", "Quét khuôn mặt/vật thể trong Ảnh (rất nặng)", YES, NO,  NO},
    {"com.apple.mediaanalysisd",                "Media Analysis AI",     "Siri, AI & iCloud nền", "Phân tích video trong thư viện Ảnh",         YES, NO,  NO},
    {"com.apple.assistantd",                    "Siri Assistant",        "Siri, AI & iCloud nền", "Tắt trợ lý ảo Siri nếu không dùng",          NO,  NO,  NO},
    {"com.apple.assistant_service",             "Siri Service Helper",   "Siri, AI & iCloud nền", "Tiến trình phụ của Siri",                    NO,  NO,  NO},
    {"com.apple.cloudphotod",                   "iCloud Photos",         "Siri, AI & iCloud nền", "Đồng bộ Thư viện ảnh iCloud nền",            NO,  NO,  NO},

    // Dịch vụ phụ
    {"com.apple.tipsd",                         "Tips Daemon",           "Dịch vụ phụ",      "Thông báo & gợi ý mẹo iOS",             YES, NO,  NO},
    {"com.apple.duetexpertd",                   "Duet Suggestions",      "Dịch vụ phụ",      "Gợi ý Siri & dự đoán mở app",           YES, NO,  NO},
    {"com.apple.gamed",                         "Game Center",           "Dịch vụ phụ",      "Dịch vụ Game Center nền",               NO,  YES, NO},
    {"com.apple.passd",                         "Wallet / Passbook",     "Dịch vụ phụ",      "Quản lý thẻ & Apple Pay nền",           NO,  NO,  NO},
    {"com.apple.homed",                         "HomeKit Daemon",        "Dịch vụ phụ",      "Đồng bộ thiết bị nhà thông minh",       NO,  NO,  NO},
    {"com.apple.healthd",                       "HealthKit Daemon",      "Dịch vụ phụ",      "Thu thập & đồng bộ dữ liệu Sức khỏe",   NO,  NO,  NO},
    {"com.apple.GameController.gamecontrollerd","Game Controller",       "Dịch vụ phụ",      "Hỗ trợ tay cầm chơi game",              NO,  NO,  NO},
    {"com.apple.assistivetouchd",               "AssistiveTouch",        "Dịch vụ phụ",      "Nút Home ảo AssistiveTouch",            NO,  NO,  NO},
    {"com.apple.voiced",                        "Voice Control",         "Dịch vụ phụ",      "Điều khiển bằng giọng nói cũ",          NO,  NO,  NO},
    {"com.apple.printd",                        "AirPrint Daemon",       "Dịch vụ phụ",      "Tiến trình hàng đợi in AirPrint",       NO,  YES, NO},
    {"com.apple.PrintUITool",                   "AirPrint UI Service",   "Dịch vụ phụ",      "Giao diện tìm máy in AirPrint",         NO,  NO,  NO},
    {"com.apple.AirPlayXPCHelper",              "AirPlay XPC Helper",    "Dịch vụ phụ",      "Chiếu màn hình/âm thanh AirPlay",       NO,  NO,  NO},
    {"com.apple.airplayd",                      "AirPlay Daemon",        "Dịch vụ phụ",      "Dịch vụ AirPlay nền",                   NO,  NO,  NO},
    {"com.apple.itunescloudd",                  "iTunes Cloud",          "Dịch vụ phụ",      "Đồng bộ thư viện iTunes / Apple Music", NO,  NO,  NO},
    {"com.apple.ScreenTimeAgent",               "Screen Time",           "Dịch vụ phụ",      "Thống kê Thời gian sử dụng",            NO,  NO,  NO},

    // Cảnh báo xung đột XPC (Tắt đi dễ làm SpringBoard/wifid/launchd retry vòng lặp gây NÓNG MÁY & hao pin)
    {"com.apple.CommCenter",                    "CommCenter (Sóng & SIM)",    "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Tắt dễ làm SpringBoard/Wi-Fi/locationd treo hoặc retry XPC gây nóng máy", NO, NO, YES},
    {"com.apple.CommCenterClassic",             "CommCenter Classic",         "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Dịch vụ lõi sóng baseband, tắt dễ gây vòng lặp XPC",                     NO, NO, YES},
    {"com.apple.CommCenterRootHelper",          "CommCenter Root Helper",     "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Hỗ trợ CommCenter, tắt dễ gây retry gây nóng CPU",                       NO, NO, YES},
    {"com.apple.CommCenterMobileHelper",        "CommCenter Mobile Helper",   "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Hỗ trợ CommCenter, tắt dễ gây retry XPC",                                NO, NO, YES},
    {"com.apple.callservicesd",                 "CallServices (Nghe gọi)",    "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "SpringBoard thường xuyên gọi XPC; tắt dễ gây treo/nóng máy",             NO, NO, YES},
    {"com.apple.imagent",                       "iMessage / SMS Agent",       "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Tin nhắn/FaceTime ping XPC liên tục nếu bị tắt",                         NO, NO, YES},
    {"com.apple.imavagent",                     "FaceTime Audio/Video Agent", "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Dịch vụ liên kết chặt với imagent/IDS, dễ gây XPC loop",                NO, NO, YES},
    {"com.apple.imtransferagent",               "iMessage File Transfer",     "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Phụ thuộc imagent/IDS, không khuyến khích tắt",                        NO, NO, YES},
    {"com.apple.identityservicesd",             "Identity Services (IDS)",    "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "iCloud/FaceTime/iMessage ping liên tục; tắt là nguyên nhân chính gây nóng", NO, NO, YES},
    {"com.apple.avconferenced",                 "FaceTime / AV Conference",   "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "mediaserverd liên hệ XPC thường xuyên, nên giữ bật",                     NO, NO, YES},
    {"com.apple.PerfPowerServices",             "PerfPower Services",         "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Kernel/iOS gọi XPC đo hiệu năng; tắt dễ làm watchdogd/log xoay vòng",    NO, NO, YES},
    {"com.apple.powerlogd",                     "Powerlog Daemon",            "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "SpringBoard/backboardd gửi log pin liên tục; tắt dễ gây nóng máy",       NO, NO, YES},
    {"com.apple.symptomsd",                     "Symptoms Daemon",            "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "wifid/mDNSResponder ping XPC liên tục; tắt cực dễ gây kẹt CPU & nóng",   NO, NO, YES},
    {"com.apple.awdd",                          "Wireless Diagnostics",       "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "wifid liên kết XPC chặt; tắt đôi khi làm wifid retry liên tục",          NO, NO, YES},
    {"com.apple.cloudd",                        "iCloud CloudKit",            "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "App hệ thống retry đồng bộ CloudKit liên tục nếu bị tắt",                NO, NO, YES},
    {"com.apple.bird",                          "iCloud Drive",               "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Files/Settings liên tục ping XPC; tắt dễ làm CPU tăng cao",              NO, NO, YES},
    {"com.apple.locationd",                     "Định vị GPS",                "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "SpringBoard/app hệ thống gọi XPC định vị liên tục, tắt dễ làm nóng máy", NO, NO, YES},
    {"com.apple.routined",                      "Significant Locations",      "⚠️ Cảnh báo xung đột (Nên giữ BẬT)", "Dịch vụ phụ thuộc locationd, tắt dễ gây lỗi XPC retry",                  NO, NO, YES},
};

static const size_t kAllowedDaemonCount = sizeof(kAllowedDaemons) / sizeof(kAllowedDaemons[0]);
static NSString *const kStatePath = @"/var/mobile/Library/Preferences/com.lopitan.jetslim.state.plist";

static const JSDaemonSpec *FindAllowedDaemon(NSString *identifier) {
    if (!identifier.length) return NULL;
    const char *cstr = identifier.UTF8String;
    for (size_t i = 0; i < kAllowedDaemonCount; i++) {
        if (strcmp(kAllowedDaemons[i].identifier, cstr) == 0) {
            return &kAllowedDaemons[i];
        }
    }
    return NULL;
}

static void EnsureRootUid(void) {
    if (geteuid() == 0) {
        setuid(0);
        setgid(0);
    }
}

static NSString *DeviceModelString(void) {
    char buf[128] = {0};
    size_t sz = sizeof(buf) - 1;
    if (sysctlbyname("hw.model", buf, &sz, NULL, 0) == 0 && buf[0]) {
        return [NSString stringWithUTF8String:buf];
    }
    return @"Unknown";
}

static NSDictionary *ReadMemoryStats(void) {
    uint64_t totalBytes = 0;
    size_t size = sizeof(totalBytes);
    sysctlbyname("hw.memsize", &totalBytes, &size, NULL, 0);

    vm_size_t pageSize = 16384;
    host_page_size(mach_host_self(), &pageSize);

    vm_statistics64_data_t vm;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    kern_return_t kr = host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vm, &count);

    double totalMB = totalBytes / (1024.0 * 1024.0);
    if (kr != KERN_SUCCESS) {
        return @{
            @"totalMB": @(totalMB),
            @"freeMB": @(0),
            @"activeMB": @(0),
            @"inactiveMB": @(0),
            @"wiredMB": @(0),
            @"compressedMB": @(0),
            @"availableMB": @(0)
        };
    }

    double toMB = (double)pageSize / (1024.0 * 1024.0);
    double freeMB = (double)vm.free_count * toMB;
    double activeMB = (double)vm.active_count * toMB;
    double inactiveMB = (double)vm.inactive_count * toMB;
    double wiredMB = (double)vm.wire_count * toMB;
    double compMB = (double)vm.compressor_page_count * toMB;
    double specMB = (double)vm.speculative_count * toMB;
    double availMB = freeMB + inactiveMB + specMB;

    return @{
        @"totalMB": @(round(totalMB * 10.0) / 10.0),
        @"freeMB": @(round(freeMB * 10.0) / 10.0),
        @"activeMB": @(round(activeMB * 10.0) / 10.0),
        @"inactiveMB": @(round(inactiveMB * 10.0) / 10.0),
        @"wiredMB": @(round(wiredMB * 10.0) / 10.0),
        @"compressedMB": @(round(compMB * 10.0) / 10.0),
        @"availableMB": @(round(availMB * 10.0) / 10.0)
    };
}

static NSDictionary *RunningProcessesWithCpu(BOOL measureCpu) {
    js_proc_pidinfo_fn pidinfoFn = (js_proc_pidinfo_fn)dlsym(RTLD_DEFAULT, "proc_pidinfo");
    js_proc_pidpath_fn pidpathFn = (js_proc_pidpath_fn)dlsym(RTLD_DEFAULT, "proc_pidpath");

    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
    NSMutableDictionary<NSNumber *, NSNumber *> *sample1 = nil;
    mach_timebase_info_data_t tb = {0, 0};

    if (measureCpu && pidinfoFn) {
        mach_timebase_info(&tb);
        size_t s1Size = 0;
        if (sysctl(mib, 4, NULL, &s1Size, NULL, 0) == 0 && s1Size > 0) {
            s1Size += s1Size / 8 + sizeof(struct kinfo_proc) * 8;
            struct kinfo_proc *p1 = (struct kinfo_proc *)malloc(s1Size);
            if (p1) {
                if (sysctl(mib, 4, p1, &s1Size, NULL, 0) == 0) {
                    size_t c1 = s1Size / sizeof(struct kinfo_proc);
                    sample1 = [NSMutableDictionary dictionaryWithCapacity:c1];
                    for (size_t i = 0; i < c1; i++) {
                        pid_t pid = p1[i].kp_proc.p_pid;
                        if (pid <= 1) continue;
                        struct js_proc_taskinfo ti;
                        memset(&ti, 0, sizeof(ti));
                        if (pidinfoFn(pid, JS_PROC_PIDTASKINFO, 0, &ti, sizeof(ti)) == sizeof(ti)) {
                            sample1[@(pid)] = @(ti.pti_total_user + ti.pti_total_system);
                        }
                    }
                }
                free(p1);
            }
        }
        usleep(250000);
    }

    size_t bufSize = 0;
    if (sysctl(mib, 4, NULL, &bufSize, NULL, 0) != 0 || bufSize == 0) {
        return @{};
    }
    bufSize += bufSize / 8 + sizeof(struct kinfo_proc) * 8;
    struct kinfo_proc *procs = (struct kinfo_proc *)malloc(bufSize);
    if (!procs) return @{};
    if (sysctl(mib, 4, procs, &bufSize, NULL, 0) != 0) {
        free(procs);
        return @{};
    }

    size_t count = bufSize / sizeof(struct kinfo_proc);
    NSMutableArray *list = [NSMutableArray arrayWithCapacity:count];
    NSMutableSet *names = [NSMutableSet setWithCapacity:count];
    BOOL anyHighCpu = NO;

    for (size_t i = 0; i < count; i++) {
        pid_t pid = procs[i].kp_proc.p_pid;
        if (pid <= 1) continue;
        NSString *name = procs[i].kp_proc.p_comm[0] ? [NSString stringWithUTF8String:procs[i].kp_proc.p_comm] : @"unknown";
        char pathBuf[1024] = {0};
        NSString *path = @"";
        if (pidpathFn && pidpathFn(pid, pathBuf, sizeof(pathBuf)) > 0) {
            path = [NSString stringWithUTF8String:pathBuf];
            if (path.lastPathComponent.length > 0) {
                name = path.lastPathComponent;
            }
        }
        double rssMB = 0.0;
        double cpuPct = 0.0;
        if (pidinfoFn) {
            struct js_proc_taskinfo ti;
            memset(&ti, 0, sizeof(ti));
            int ret = pidinfoFn(pid, JS_PROC_PIDTASKINFO, 0, &ti, sizeof(ti));
            if (ret == sizeof(ti)) {
                rssMB = (double)ti.pti_resident_size / (1024.0 * 1024.0);
                if (sample1 && tb.denom > 0) {
                    NSNumber *prevObj = sample1[@(pid)];
                    if (prevObj) {
                        uint64_t totalTicks = ti.pti_total_user + ti.pti_total_system;
                        uint64_t prevTicks = [prevObj unsignedLongLongValue];
                        if (totalTicks > prevTicks) {
                            double deltaNs = ((double)(totalTicks - prevTicks) * (double)tb.numer) / (double)tb.denom;
                            cpuPct = (deltaNs / 250000000.0) * 100.0;
                        }
                    }
                }
            }
        }
        double roundedCpu = round(cpuPct * 10.0) / 10.0;
        if (roundedCpu >= 15.0) anyHighCpu = YES;
        BOOL critical = [@[@"kernel_task", @"launchd", @"SpringBoard", @"backboardd", @"mediaserverd",
                             @"wifid", @"configd", @"mDNSResponder", @"JetSlim", @"jetslim_helper"] containsObject:name];
        BOOL isUserApp = [path hasPrefix:@"/var/containers/Bundle/Application/"] ||
                         ([path hasPrefix:@"/Applications/"] && ![name isEqualToString:@"JetSlim"]);
        [names addObject:name];
        [list addObject:@{
            @"pid": @(pid),
            @"name": name,
            @"path": path,
            @"rssMB": @(round(rssMB * 10.0) / 10.0),
            @"cpuPct": @(roundedCpu),
            @"killable": @(!critical),
            @"isUserApp": @(isUserApp)
        }];
    }
    free(procs);

    [list sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        if (anyHighCpu) {
            NSComparisonResult cpuCmp = [b[@"cpuPct"] compare:a[@"cpuPct"]];
            if (cpuCmp != NSOrderedSame) return cpuCmp;
        }
        return [b[@"rssMB"] compare:a[@"rssMB"]];
    }];
    return @{@"list": list, @"names": names};
}

static NSDictionary *RunningProcessesByNameOrPid(void) {
    return RunningProcessesWithCpu(NO);
}

static NSString *DaemonActivePathForId(NSString *identifier) {
    NSArray *dirs = @[@"/System/Library/LaunchDaemons", @"/Library/LaunchDaemons"];
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *dir in dirs) {
        NSString *p = [dir stringByAppendingPathComponent:[identifier stringByAppendingString:@".plist"]];
        if ([fm fileExistsAtPath:p]) return p;
    }
    return nil;
}

static NSString *DaemonDisabledPathForId(NSString *identifier) {
    NSArray *dirs = @[@"/System/Library/LaunchDaemons", @"/Library/LaunchDaemons"];
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *dir in dirs) {
        NSString *p = [dir stringByAppendingPathComponent:[identifier stringByAppendingString:@".plist.jetslim.disabled"]];
        if ([fm fileExistsAtPath:p]) return p;
    }
    return nil;
}

static int RunTool(NSString *exe, NSArray<NSString *> *args) {
    if (![[NSFileManager defaultManager] isExecutableFileAtPath:exe]) return -1;
    NSMutableArray<NSString *> *argvList = [NSMutableArray arrayWithObject:exe];
    [argvList addObjectsFromArray:args];
    const char **argv = (const char **)calloc(argvList.count + 1, sizeof(char *));
    for (NSUInteger i = 0; i < argvList.count; i++) {
        argv[i] = argvList[i].UTF8String;
    }
    pid_t pid = 0;
    int rc = posix_spawn(&pid, exe.UTF8String, NULL, NULL, (char * const *)argv, environ);
    free(argv);
    if (rc != 0 || pid <= 0) return -1;
    int status = 0;
    waitpid(pid, &status, 0);
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

static NSString *LaunchctlPath(void) {
    NSArray *candidates = @[@"/bin/launchctl", @"/usr/bin/launchctl", @"/sbin/launchctl"];
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *c in candidates) {
        if ([fm isExecutableFileAtPath:c]) return c;
    }
    return @"/bin/launchctl";
}

static BOOL SetDaemonEnabled(const JSDaemonSpec *spec, BOOL enable, NSString **outErr) {
    NSString *ident = [NSString stringWithUTF8String:spec->identifier];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *lctl = LaunchctlPath();

    if (!enable) {
        NSString *active = DaemonActivePathForId(ident);
        if (!active) {
            if (DaemonDisabledPathForId(ident)) return YES;
            if (outErr) *outErr = [NSString stringWithFormat:@"Không tìm thấy %@", ident];
            return NO;
        }
        RunTool(lctl, @[@"unload", @"-w", active]);
        NSString *disabled = [active stringByAppendingString:@".jetslim.disabled"];
        NSError *err = nil;
        if ([fm fileExistsAtPath:disabled]) [fm removeItemAtPath:disabled error:nil];
        if (![fm moveItemAtPath:active toPath:disabled error:&err]) {
            if (outErr) *outErr = err.localizedDescription ?: @"Không thể đổi tên plist";
            return NO;
        }
        return YES;
    } else {
        NSString *disabled = DaemonDisabledPathForId(ident);
        NSString *active = DaemonActivePathForId(ident);
        if (!disabled && active) {
            RunTool(lctl, @[@"load", @"-w", active]);
            return YES;
        }
        if (!disabled) {
            if (outErr) *outErr = [NSString stringWithFormat:@"Không tìm thấy bản sao lưu của %@", ident];
            return NO;
        }
        NSString *target = [disabled stringByReplacingOccurrencesOfString:@".jetslim.disabled" withString:@""];
        NSError *err = nil;
        if (![fm moveItemAtPath:disabled toPath:target error:&err]) {
            if (outErr) *outErr = err.localizedDescription ?: @"Không thể khôi phục plist";
            return NO;
        }
        RunTool(lctl, @[@"load", @"-w", target]);
        return YES;
    }
}

static NSString *FindJetsamPlistPath(void) {
    NSString *dir = @"/System/Library/LaunchDaemons";
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *model = DeviceModelString();
    NSMutableArray<NSString *> *candidates = [NSMutableArray new];
    if (model.length > 0) {
        [candidates addObject:[NSString stringWithFormat:@"%@/com.apple.jetsamproperties.%@.plist", dir, model]];
        if ([model hasSuffix:@"AP"] && model.length > 2) {
            NSString *shortModel = [model substringToIndex:model.length - 2];
            [candidates addObject:[NSString stringWithFormat:@"%@/com.apple.jetsamproperties.%@.plist", dir, shortModel]];
        }
    }
    for (NSString *c in candidates) {
        if ([fm fileExistsAtPath:c]) return c;
    }
    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:dir error:nil];
    for (NSString *name in items) {
        if ([name hasPrefix:@"com.apple.jetsamproperties."] && [name hasSuffix:@".plist"]) {
            return [dir stringByAppendingPathComponent:name];
        }
    }
    return nil;
}

static NSDictionary *LoadState(void) {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:kStatePath];
    return [d isKindOfClass:NSDictionary.class] ? d : @{};
}

static void SaveState(NSDictionary *state) {
    [[NSFileManager defaultManager] createDirectoryAtPath:[kStatePath stringByDeletingLastPathComponent]
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    [state writeToFile:kStatePath atomically:YES];
}

static void ScaleMemoryNumbersInDict(NSMutableDictionary *dict, double factor, NSInteger minVal, NSInteger maxVal) {
    NSArray *keys = @[@"ActiveSoftMemoryLimit", @"ActiveHardMemoryLimit",
                      @"InactiveSoftMemoryLimit", @"InactiveHardMemoryLimit",
                      @"UserHighWaterMark", @"SystemHighWaterMark"];
    for (NSString *k in keys) {
        id v = dict[k];
        if ([v isKindOfClass:NSNumber.class]) {
            NSInteger cur = [v integerValue];
            if (cur > 0) {
                NSInteger scaled = (NSInteger)llround((double)cur * factor);
                if (minVal > 0 && scaled < minVal) scaled = minVal;
                if (maxVal > 0 && scaled > maxVal) scaled = maxVal;
                dict[k] = @(scaled);
            }
        }
    }
}

static NSMutableDictionary *MutableDeepCopyPlist(id obj) {
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:obj format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    if (!data) return nil;
    id copied = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListMutableContainersAndLeaves format:NULL error:nil];
    return [copied isKindOfClass:NSMutableDictionary.class] ? copied : nil;
}

static BOOL ApplyJetsamPreset(NSString *preset, NSString **outErr) {
    NSString *plistPath = FindJetsamPlistPath();
    if (!plistPath.length) {
        if (outErr) *outErr = @"Không tìm thấy file com.apple.jetsamproperties của thiết bị";
        return NO;
    }
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *bakPath = [plistPath stringByAppendingString:@".jetslim.orig.bak"];
    if (![fm fileExistsAtPath:bakPath]) {
        NSError *copyErr = nil;
        if (![fm copyItemAtPath:plistPath toPath:bakPath error:&copyErr]) {
            if (outErr) *outErr = copyErr.localizedDescription ?: @"Không thể tạo backup gốc Jetsam";
            return NO;
        }
    }

    if ([preset isEqualToString:@"default"]) {
        NSString *tmpPath = [plistPath stringByAppendingString:@".jetslim.tmp"];
        [fm removeItemAtPath:tmpPath error:nil];
        NSError *err = nil;
        if (![fm copyItemAtPath:bakPath toPath:tmpPath error:&err]) {
            if (outErr) *outErr = err.localizedDescription ?: @"Không thể chuẩn bị bản gốc";
            return NO;
        }
        if (rename(tmpPath.fileSystemRepresentation, plistPath.fileSystemRepresentation) != 0) {
            if (outErr) *outErr = @"Lỗi ghi file Jetsam gốc";
            return NO;
        }
        NSMutableDictionary *st = [LoadState() mutableCopy];
        st[@"jetsamPreset"] = @"default";
        SaveState(st);
        return YES;
    }

    NSDictionary *orig = [NSDictionary dictionaryWithContentsOfFile:bakPath];
    NSMutableDictionary *root = MutableDeepCopyPlist(orig);
    if (!root) {
        if (outErr) *outErr = @"Không đọc được plist Jetsam gốc";
        return NO;
    }

    double appFactor = [preset isEqualToString:@"max1gb"] ? 1.65 : 1.38;
    double daemonFactor = [preset isEqualToString:@"max1gb"] ? 0.78 : 0.88;
    NSInteger maxLimit = [preset isEqualToString:@"max1gb"] ? 640 : 560;
    NSInteger minAppLimit = [preset isEqualToString:@"max1gb"] ? 384 : 280;

    NSMutableDictionary *v4 = [root[@"Version4"] isKindOfClass:NSMutableDictionary.class] ? root[@"Version4"] : nil;
    if (v4) {
        NSMutableDictionary *app = [v4[@"Application"] isKindOfClass:NSMutableDictionary.class] ? v4[@"Application"] : nil;
        if (app) {
            NSMutableDictionary *appGlobal = [app[@"Global"] isKindOfClass:NSMutableDictionary.class] ? app[@"Global"] : nil;
            if (appGlobal) ScaleMemoryNumbersInDict(appGlobal, appFactor, minAppLimit, maxLimit);
            NSMutableDictionary *appOverride = [app[@"Override"] isKindOfClass:NSMutableDictionary.class] ? app[@"Override"] : nil;
            if (!appOverride) {
                appOverride = [NSMutableDictionary new];
                app[@"Override"] = appOverride;
            }
            for (NSString *key in [appOverride allKeys]) {
                if ([appOverride[key] isKindOfClass:NSMutableDictionary.class]) {
                    ScaleMemoryNumbersInDict(appOverride[key], appFactor, minAppLimit, maxLimit);
                }
            }
            if ([preset isEqualToString:@"max1gb"]) {
                NSArray *priorityApps = @[@"app.backthread.companion", @"com.minhton.reynard", @"org.mozilla.reynard", @"com.apple.mobilesafari", @"com.lopitan.jetslim"];
                for (NSString *bid in priorityApps) {
                    NSMutableDictionary *entry = [appOverride[bid] isKindOfClass:NSMutableDictionary.class] ? appOverride[bid] : [NSMutableDictionary new];
                    entry[@"ActiveSoftMemoryLimit"] = @512;
                    entry[@"ActiveHardMemoryLimit"] = @600;
                    appOverride[bid] = entry;
                }
            }
        }
        NSMutableDictionary *sys = [v4[@"System"] isKindOfClass:NSMutableDictionary.class] ? v4[@"System"] : nil;
        if (sys) {
            NSMutableDictionary *sysOverride = [sys[@"Override"] isKindOfClass:NSMutableDictionary.class] ? sys[@"Override"] : nil;
            for (NSString *key in [sysOverride allKeys]) {
                if (![key hasPrefix:@"com.apple."]) continue;
                if ([key containsString:@"SpringBoard"] || [key containsString:@"backboardd"] || [key containsString:@"mediaserverd"] || [key containsString:@"wifid"] || [key containsString:@"configd"]) continue;
                if ([sysOverride[key] isKindOfClass:NSMutableDictionary.class]) {
                    ScaleMemoryNumbersInDict(sysOverride[key], daemonFactor, 12, 180);
                }
            }
        }
    }

    NSError *serErr = nil;
    NSData *outData = [NSPropertyListSerialization dataWithPropertyList:root format:NSPropertyListBinaryFormat_v1_0 options:0 error:&serErr];
    if (!outData || outData.length < 32) {
        if (outErr) *outErr = serErr.localizedDescription ?: @"Lỗi tạo binary plist";
        return NO;
    }
    NSString *tmpPath = [plistPath stringByAppendingString:@".jetslim.tmp"];
    if (![outData writeToFile:tmpPath options:NSDataWritingAtomic error:&serErr]) {
        if (outErr) *outErr = serErr.localizedDescription ?: @"Không ghi được file tạm Jetsam";
        return NO;
    }
    chmod(tmpPath.fileSystemRepresentation, 0644);
    if (rename(tmpPath.fileSystemRepresentation, plistPath.fileSystemRepresentation) != 0) {
        if (outErr) *outErr = @"Không thể thay thế file Jetsam";
        return NO;
    }

    NSMutableDictionary *st = [LoadState() mutableCopy];
    st[@"jetsamPreset"] = preset;
    SaveState(st);
    return YES;
}

static BOOL ApplyJetsamBundleOverride(NSString *bundleId, NSInteger mb, NSString **outErr) {
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-"];
    if (!bundleId.length || bundleId.length > 128 || [bundleId rangeOfCharacterFromSet:[allowed invertedSet]].location != NSNotFound) {
        if (outErr) *outErr = @"Bundle ID không hợp lệ";
        return NO;
    }
    NSString *plistPath = FindJetsamPlistPath();
    if (!plistPath.length) {
        if (outErr) *outErr = @"Không tìm thấy file Jetsam của thiết bị";
        return NO;
    }
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *bakPath = [plistPath stringByAppendingString:@".jetslim.orig.bak"];
    if (![fm fileExistsAtPath:bakPath]) {
        NSError *copyErr = nil;
        if (![fm copyItemAtPath:plistPath toPath:bakPath error:&copyErr]) {
            if (outErr) *outErr = copyErr.localizedDescription ?: @"Không tạo được backup gốc";
            return NO;
        }
    }

    NSDictionary *cur = [NSDictionary dictionaryWithContentsOfFile:plistPath];
    NSMutableDictionary *root = MutableDeepCopyPlist(cur);
    if (!root) {
        if (outErr) *outErr = @"Không đọc được plist Jetsam";
        return NO;
    }
    NSMutableDictionary *v4 = [root[@"Version4"] isKindOfClass:NSMutableDictionary.class] ? root[@"Version4"] : [NSMutableDictionary new];
    NSMutableDictionary *app = [v4[@"Application"] isKindOfClass:NSMutableDictionary.class] ? v4[@"Application"] : [NSMutableDictionary new];
    NSMutableDictionary *ov = [app[@"Override"] isKindOfClass:NSMutableDictionary.class] ? app[@"Override"] : [NSMutableDictionary new];
    NSMutableDictionary *entry = [ov[bundleId] isKindOfClass:NSMutableDictionary.class] ? ov[bundleId] : [NSMutableDictionary new];
    NSInteger clamped = MAX(128, MIN(768, mb));
    entry[@"ActiveSoftMemoryLimit"] = @(clamped);
    entry[@"ActiveHardMemoryLimit"] = @(MIN(800, clamped + 64));
    ov[bundleId] = entry;
    app[@"Override"] = ov;
    v4[@"Application"] = app;
    root[@"Version4"] = v4;

    NSError *serErr = nil;
    NSData *outData = [NSPropertyListSerialization dataWithPropertyList:root format:NSPropertyListBinaryFormat_v1_0 options:0 error:&serErr];
    if (!outData) {
        if (outErr) *outErr = serErr.localizedDescription ?: @"Lỗi serialize plist";
        return NO;
    }
    NSString *tmpPath = [plistPath stringByAppendingString:@".jetslim.tmp"];
    if (![outData writeToFile:tmpPath options:NSDataWritingAtomic error:&serErr]) {
        if (outErr) *outErr = serErr.localizedDescription ?: @"Không ghi được file tạm";
        return NO;
    }
    chmod(tmpPath.fileSystemRepresentation, 0644);
    if (rename(tmpPath.fileSystemRepresentation, plistPath.fileSystemRepresentation) != 0) {
        if (outErr) *outErr = @"Không cập nhật được file Jetsam";
        return NO;
    }
    return YES;
}

static BOOL BoostPidLimit(int pid, int mb, NSString **outErr) {
    js_memctrl_fn memctrl = (js_memctrl_fn)dlsym(RTLD_DEFAULT, "memorystatus_control");
    if (!memctrl) {
        if (outErr) *outErr = @"memorystatus_control không khả dụng trên kernel này";
        return NO;
    }
    uint32_t clamped = (uint32_t)MAX(64, MIN(1024, mb));
    int r1 = memctrl(JS_MEMCTRL_SET_HWM, pid, clamped, NULL, 0);
    int r2 = memctrl(JS_MEMCTRL_SET_TASK_LIMIT, pid, clamped, NULL, 0);
    if (r1 == 0 || r2 == 0) return YES;
    if (outErr) *outErr = [NSString stringWithFormat:@"memorystatus_control thất bại (errno=%d)", errno];
    return NO;
}

static NSUInteger RemoveContentsOfDirSafe(NSString *dirPath) {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:dirPath isDirectory:&isDir] || !isDir) return 0;
    NSUInteger bytesFreed = 0;
    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:dirPath error:nil];
    for (NSString *item in items) {
        NSString *full = [dirPath stringByAppendingPathComponent:item];
        NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
        unsigned long long sz = [attrs[NSFileSize] unsignedLongLongValue];
        if ([fm removeItemAtPath:full error:nil]) {
            bytesFreed += (NSUInteger)sz;
        }
    }
    return bytesFreed;
}

static NSDictionary *ReadMobilePrefsPlist(NSString *domain) {
    NSString *path = [NSString stringWithFormat:@"/var/mobile/Library/Preferences/%@.plist", domain];
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:path];
    return [d isKindOfClass:NSDictionary.class] ? d : @{};
}

static BOOL WriteMobilePrefsPlist(NSString *domain, NSDictionary *dict) {
    NSString *path = [NSString stringWithFormat:@"/var/mobile/Library/Preferences/%@.plist", domain];
    if (![dict writeToFile:path atomically:YES]) return NO;
    chown(path.UTF8String, 501, 501);
    chmod(path.UTF8String, 0600);
    return YES;
}

typedef struct {
    const char *key;
    const char *title;
    const char *detail;
    BOOL recommendLite;
    BOOL needsRespring;
} JSSysTweakSpec;

static const JSSysTweakSpec kSysTweaks[] = {
    {"reduce_motion",              "Giảm chuyển động (Reduce Motion)",     "Bỏ hiệu ứng zoom/parallax giúp mở/đóng app mượt hơn",              YES, YES},
    {"reduce_transparency",        "Giảm độ trong suốt (Tắt Blur GPU)",    "Giảm tải GPU PowerVR & VRAM trên Trung tâm kiểm soát/thanh công cụ",YES, YES},
    {"disable_keyboard_autocorrect","Tắt gợi ý & tự sửa bàn phím",          "Giảm lag gõ phím trên iOS 12 & tiết kiệm RAM tiến trình bàn phím",  YES, NO},
    {"disable_siri_suggestions",   "Tắt gợi ý Siri & Spotlight Web",       "Ngừng quét Spotlight web/Siri mỗi khi kéo tìm kiếm",               YES, YES},
    {"disable_siri_assistant",     "Tắt hoàn toàn trợ lý Siri",            "Ngăn Siri tự kích hoạt & tải model giọng nói nền",                 NO,  NO},
    {"disable_auto_updates",       "Tắt tự động tải App Store nền",        "Ngăn App Store tự tải cập nhật ngầm gây giật & đầy RAM",           YES, NO},
    {"disable_analytics",          "Tắt gửi phân tích & báo lỗi Apple",    "Ngừng ghi & gửi Diagnostic / Crash logs lên Apple",                YES, NO},
    {"disable_handoff",            "Tắt Handoff nền",                      "Ngừng phát sóng BLE tìm Mac/iPad lân cận chạy ngầm",               YES, NO},
};
static const size_t kSysTweakCount = sizeof(kSysTweaks) / sizeof(kSysTweaks[0]);

static BOOL IsSysTweakEnabled(NSString *key) {
    if ([key isEqualToString:@"reduce_motion"]) {
        return [ReadMobilePrefsPlist(@"com.apple.Accessibility")[@"ReduceMotionEnabled"] boolValue];
    }
    if ([key isEqualToString:@"reduce_transparency"]) {
        return [ReadMobilePrefsPlist(@"com.apple.Accessibility")[@"EnhancedBackgroundContrastEnabled"] boolValue];
    }
    if ([key isEqualToString:@"disable_keyboard_autocorrect"]) {
        NSDictionary *d = ReadMobilePrefsPlist(@"com.apple.Preferences");
        return d[@"KeyboardPrediction"] && ![d[@"KeyboardPrediction"] boolValue]
            && d[@"KeyboardAutocorrection"] && ![d[@"KeyboardAutocorrection"] boolValue];
    }
    if ([key isEqualToString:@"disable_siri_suggestions"]) {
        NSDictionary *d = ReadMobilePrefsPlist(@"com.apple.spotlightui");
        NSArray *disabled = [d[@"SBSearchDisabledDomains"] isKindOfClass:NSArray.class] ? d[@"SBSearchDisabledDomains"] : @[];
        return (d[@"SiriSuggestionsEnabled"] && ![d[@"SiriSuggestionsEnabled"] boolValue])
            || [disabled containsObject:@"DOMAIN_PARSEC"];
    }
    if ([key isEqualToString:@"disable_siri_assistant"]) {
        NSDictionary *d = ReadMobilePrefsPlist(@"com.apple.assistant.support");
        return d[@"Assistant Enabled"] && ![d[@"Assistant Enabled"] boolValue];
    }
    if ([key isEqualToString:@"disable_auto_updates"]) {
        NSDictionary *d = ReadMobilePrefsPlist(@"com.apple.itunesstored");
        return d[@"AutomaticDownloadEnabled"] && ![d[@"AutomaticDownloadEnabled"] boolValue];
    }
    if ([key isEqualToString:@"disable_analytics"]) {
        NSDictionary *d = ReadMobilePrefsPlist(@"com.apple.CrashReporter");
        return d[@"AutoSubmit"] && ![d[@"AutoSubmit"] boolValue];
    }
    if ([key isEqualToString:@"disable_handoff"]) {
        NSDictionary *d = ReadMobilePrefsPlist(@"com.apple.coreservices.useractivityd");
        return d[@"ActivityAdvertisingAllowed"] && ![d[@"ActivityAdvertisingAllowed"] boolValue];
    }
    return NO;
}

static void RefreshCfprefsd(void) {
    NSString *killall = [[NSFileManager defaultManager] isExecutableFileAtPath:@"/usr/bin/killall"] ? @"/usr/bin/killall" : @"/bin/killall";
    RunTool(killall, @[@"-HUP", @"cfprefsd"]);
}

static BOOL SetSysTweakEnabled(NSString *key, BOOL enable, NSString **outErr) {
    BOOL ok = NO;
    if ([key isEqualToString:@"reduce_motion"]) {
        NSMutableDictionary *d = [ReadMobilePrefsPlist(@"com.apple.Accessibility") mutableCopy];
        d[@"ReduceMotionEnabled"] = @(enable);
        ok = WriteMobilePrefsPlist(@"com.apple.Accessibility", d);
    } else if ([key isEqualToString:@"reduce_transparency"]) {
        NSMutableDictionary *d = [ReadMobilePrefsPlist(@"com.apple.Accessibility") mutableCopy];
        d[@"EnhancedBackgroundContrastEnabled"] = @(enable);
        ok = WriteMobilePrefsPlist(@"com.apple.Accessibility", d);
    } else if ([key isEqualToString:@"disable_keyboard_autocorrect"]) {
        NSMutableDictionary *d = [ReadMobilePrefsPlist(@"com.apple.Preferences") mutableCopy];
        d[@"KeyboardPrediction"] = @(!enable);
        d[@"KeyboardAutocorrection"] = @(!enable);
        d[@"KeyboardCheckSpelling"] = @(!enable);
        ok = WriteMobilePrefsPlist(@"com.apple.Preferences", d);
    } else if ([key isEqualToString:@"disable_siri_suggestions"]) {
        NSMutableDictionary *d = [ReadMobilePrefsPlist(@"com.apple.spotlightui") mutableCopy];
        d[@"SiriSuggestionsEnabled"] = @(!enable);
        NSMutableArray *domains = [([d[@"SBSearchDisabledDomains"] isKindOfClass:NSArray.class] ? d[@"SBSearchDisabledDomains"] : @[]) mutableCopy];
        for (NSString *dom in @[@"DOMAIN_PARSEC", @"DOMAIN_WEB", @"DOMAIN_ZKWS"]) {
            if (enable && ![domains containsObject:dom]) [domains addObject:dom];
            if (!enable) [domains removeObject:dom];
        }
        d[@"SBSearchDisabledDomains"] = domains;
        ok = WriteMobilePrefsPlist(@"com.apple.spotlightui", d);
    } else if ([key isEqualToString:@"disable_siri_assistant"]) {
        NSMutableDictionary *d = [ReadMobilePrefsPlist(@"com.apple.assistant.support") mutableCopy];
        d[@"Assistant Enabled"] = @(!enable);
        ok = WriteMobilePrefsPlist(@"com.apple.assistant.support", d);
    } else if ([key isEqualToString:@"disable_auto_updates"]) {
        NSMutableDictionary *d = [ReadMobilePrefsPlist(@"com.apple.itunesstored") mutableCopy];
        d[@"AutomaticDownloadEnabled"] = @(!enable);
        ok = WriteMobilePrefsPlist(@"com.apple.itunesstored", d);
    } else if ([key isEqualToString:@"disable_analytics"]) {
        NSMutableDictionary *d1 = [ReadMobilePrefsPlist(@"com.apple.CrashReporter") mutableCopy];
        d1[@"AutoSubmit"] = @(!enable);
        NSMutableDictionary *d2 = [ReadMobilePrefsPlist(@"com.apple.da.DiagnosticSubmission") mutableCopy];
        d2[@"AutoSubmit"] = @(!enable);
        ok = WriteMobilePrefsPlist(@"com.apple.CrashReporter", d1) && WriteMobilePrefsPlist(@"com.apple.da.DiagnosticSubmission", d2);
    } else if ([key isEqualToString:@"disable_handoff"]) {
        NSMutableDictionary *d = [ReadMobilePrefsPlist(@"com.apple.coreservices.useractivityd") mutableCopy];
        d[@"ActivityAdvertisingAllowed"] = @(!enable);
        d[@"ActivityReceivingAllowed"] = @(!enable);
        ok = WriteMobilePrefsPlist(@"com.apple.coreservices.useractivityd", d);
    } else {
        if (outErr) *outErr = @"Tùy chỉnh hệ thống không hợp lệ";
        return NO;
    }

    if (ok) {
        RefreshCfprefsd();
    } else if (outErr) {
        *outErr = @"Không ghi được tệp cấu hình hệ thống";
    }
    return ok;
}

static NSArray *BuildSysTweaksArray(void) {
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:kSysTweakCount];
    for (size_t i = 0; i < kSysTweakCount; i++) {
        const JSSysTweakSpec *t = &kSysTweaks[i];
        NSString *key = [NSString stringWithUTF8String:t->key];
        [arr addObject:@{
            @"key": key,
            @"title": [NSString stringWithUTF8String:t->title],
            @"detail": [NSString stringWithUTF8String:t->detail],
            @"recommendLite": @(t->recommendLite),
            @"needsRespring": @(t->needsRespring),
            @"enabled": @(IsSysTweakEnabled(key))
        }];
    }
    return arr;
}

static NSDictionary *BuildStatusPayload(void) {
    NSDictionary *mem = ReadMemoryStats();
    NSDictionary *procData = RunningProcessesByNameOrPid();
    NSSet *runningNames = procData[@"names"];
    NSMutableArray *daemons = [NSMutableArray arrayWithCapacity:kAllowedDaemonCount];

    for (size_t i = 0; i < kAllowedDaemonCount; i++) {
        const JSDaemonSpec *s = &kAllowedDaemons[i];
        NSString *ident = [NSString stringWithUTF8String:s->identifier];
        NSString *activePath = DaemonActivePathForId(ident);
        NSString *disabledPath = DaemonDisabledPathForId(ident);
        if (!activePath && !disabledPath) continue;

        NSString *shortName = ident.pathExtension.length ? ident.pathExtension : ident;
        BOOL running = [runningNames containsObject:shortName] || [runningNames containsObject:ident];
        [daemons addObject:@{
            @"id": ident,
            @"title": [NSString stringWithUTF8String:s->title],
            @"category": [NSString stringWithUTF8String:s->category],
            @"detail": [NSString stringWithUTF8String:s->detail],
            @"safeAutoDisable": @(s->safeAutoDisable),
            @"bypassAutoDisable": @(s->bypassAutoDisable),
            @"heatRisk": @(s->heatRisk),
            @"enabled": @(activePath != nil),
            @"running": @(running)
        }];
    }

    NSString *jetsamPath = FindJetsamPlistPath() ?: @"";
    NSString *bakPath = jetsamPath.length ? [jetsamPath stringByAppendingString:@".jetslim.orig.bak"] : @"";
    BOOL hasBackup = bakPath.length && [[NSFileManager defaultManager] fileExistsAtPath:bakPath];
    NSDictionary *state = LoadState();

    return @{
        @"ok": @YES,
        @"model": DeviceModelString(),
        @"memory": mem,
        @"jetsamPath": jetsamPath,
        @"hasJetsamBackup": @(hasBackup),
        @"jetsamPreset": state[@"jetsamPreset"] ?: @"default",
        @"daemons": daemons,
        @"sysTweaks": BuildSysTweaksArray(),
        @"rootUid": @(geteuid() == 0)
    };
}

static void PrintJSONAndExit(NSDictionary *dict, int code) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:dict options:0 error:nil];
    if (data) {
        fwrite(data.bytes, 1, data.length, stdout);
        fputc('\n', stdout);
    } else {
        printf("{\"ok\":false,\"error\":\"json_encode_error\"}\n");
    }
    exit(code);
}

static NSString *const kChargeDaemonPlistPath = @"/Library/LaunchDaemons/com.lopitan.jetslim.chargelimiter.plist";

typedef CFMutableDictionaryRef (*js_iokit_matching_fn)(const char *name);
typedef uint32_t (*js_iokit_get_service_fn)(mach_port_t masterPort, CFDictionaryRef matching);
typedef kern_return_t (*js_iokit_create_props_fn)(uint32_t entry, CFMutableDictionaryRef *properties, CFAllocatorRef allocator, uint32_t options);
typedef kern_return_t (*js_iokit_set_prop_fn)(uint32_t entry, CFStringRef propertyName, CFTypeRef property);
typedef kern_return_t (*js_iokit_release_fn)(uint32_t object);

typedef struct {
    void *handle;
    js_iokit_matching_fn matching;
    js_iokit_get_service_fn getService;
    js_iokit_create_props_fn createProps;
    js_iokit_set_prop_fn setProp;
    js_iokit_release_fn releaseObj;
} JSIOKitAPI;

static BOOL LoadIOKitAPI(JSIOKitAPI *api) {
    memset(api, 0, sizeof(*api));
    api->handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    if (!api->handle) return NO;
    api->matching = (js_iokit_matching_fn)dlsym(api->handle, "IOServiceMatching");
    api->getService = (js_iokit_get_service_fn)dlsym(api->handle, "IOServiceGetMatchingService");
    api->createProps = (js_iokit_create_props_fn)dlsym(api->handle, "IORegistryEntryCreateCFProperties");
    api->setProp = (js_iokit_set_prop_fn)dlsym(api->handle, "IORegistryEntrySetCFProperty");
    api->releaseObj = (js_iokit_release_fn)dlsym(api->handle, "IOObjectRelease");
    return api->matching && api->getService && api->createProps && api->setProp && api->releaseObj;
}

static uint32_t FindChargerService(const JSIOKitAPI *api, NSString **outServiceName) {
    NSArray<NSString *> *names = @[@"AppleARMPMUCharger", @"IOPMPowerSource"];
    for (NSString *name in names) {
        CFMutableDictionaryRef match = api->matching(name.UTF8String);
        if (!match) continue;
        uint32_t svc = api->getService(0, match);
        if (svc != 0) {
            if (outServiceName) *outServiceName = name;
            return svc;
        }
    }
    return 0;
}

static NSDictionary *ReadBatteryTelemetry(void) {
    JSIOKitAPI api;
    if (!LoadIOKitAPI(&api)) {
        return @{@"available": @NO, @"error": @"Không nạp được IOKit.framework"};
    }
    NSString *svcName = @"";
    uint32_t svc = FindChargerService(&api, &svcName);
    if (svc == 0) {
        return @{@"available": @NO, @"error": @"Không tìm thấy AppleARMPMUCharger / IOPMPowerSource"};
    }
    CFMutableDictionaryRef propsRef = NULL;
    kern_return_t kr = api.createProps(svc, &propsRef, kCFAllocatorDefault, 0);
    api.releaseObj(svc);
    if (kr != KERN_SUCCESS || !propsRef) {
        return @{@"available": @NO, @"service": svcName, @"error": [NSString stringWithFormat:@"IORegistryEntryCreateCFProperties thất bại (0x%x)", kr]};
    }
    NSDictionary *props = CFBridgingRelease(propsRef);
    NSInteger curCap = [props[@"CurrentCapacity"] integerValue];
    NSInteger maxCap = [props[@"MaxCapacity"] integerValue];
    NSInteger pct = 0;
    if (maxCap > 0 && maxCap <= 100) {
        pct = curCap;
    } else if (maxCap > 0) {
        pct = (NSInteger)llround(((double)curCap * 100.0) / (double)maxCap);
    } else {
        pct = curCap;
    }
    pct = MAX(0, MIN(100, pct));

    double tempRaw = [props[@"Temperature"] doubleValue];
    double tempC = (tempRaw > 100.0) ? (tempRaw / 100.0) : tempRaw;
    NSInteger voltageMv = [props[@"Voltage"] integerValue];
    NSInteger amperageMa = [props[@"InstantAmperage"] integerValue];
    BOOL isCharging = [props[@"IsCharging"] boolValue];
    BOOL extConnected = [props[@"ExternalConnected"] boolValue];
    BOOL chargeCapable = props[@"ExternalChargeCapable"] ? [props[@"ExternalChargeCapable"] boolValue] : YES;

    return @{
        @"available": @YES,
        @"service": svcName,
        @"batteryPct": @(pct),
        @"isCharging": @(isCharging),
        @"externalConnected": @(extConnected),
        @"externalChargeCapable": @(chargeCapable),
        @"tempC": @(round(tempC * 10.0) / 10.0),
        @"voltageMv": @(voltageMv),
        @"amperageMa": @(amperageMa)
    };
}

static BOOL JSSetChargerCharging(BOOL allowCharging, NSString **outMethod, NSString **outErr) {
    JSIOKitAPI api;
    if (!LoadIOKitAPI(&api)) {
        if (outErr) *outErr = @"Không nạp được IOKit.framework";
        return NO;
    }
    NSString *svcName = @"";
    uint32_t svc = FindChargerService(&api, &svcName);
    if (svc == 0) {
        if (outErr) *outErr = @"Không tìm thấy thiết bị sạc AppleARMPMUCharger";
        return NO;
    }
    CFBooleanRef val = allowCharging ? kCFBooleanTrue : kCFBooleanFalse;
    kern_return_t kr1 = api.setProp(svc, CFSTR("IsCharging"), val);
    kern_return_t kr2 = api.setProp(svc, CFSTR("ExternalChargeCapable"), val);
    api.releaseObj(svc);

    if (outMethod) {
        *outMethod = [NSString stringWithFormat:@"%@ (IsCharging=0x%x, ChargeCapable=0x%x)", svcName, kr1, kr2];
    }
    if (kr1 == KERN_SUCCESS || kr2 == KERN_SUCCESS) {
        return YES;
    }
    if (outErr) {
        *outErr = [NSString stringWithFormat:@"PMU/IOKit từ chối ghi thuộc tính sạc (0x%x / 0x%x) — cần kiểm chứng trên máy thật", kr1, kr2];
    }
    return NO;
}

static NSString *NowIsoUtc(void) {
    NSISO8601DateFormatter *fmt = [NSISO8601DateFormatter new];
    fmt.formatOptions = NSISO8601DateFormatWithInternetDateTime;
    return [fmt stringFromDate:[NSDate date]] ?: @"";
}

static void SetChargeDaemonLoaded(BOOL enabled) {
    if (![[NSFileManager defaultManager] fileExistsAtPath:kChargeDaemonPlistPath]) return;
    NSString *lctl = LaunchctlPath();
    if (enabled) {
        RunTool(lctl, @[@"load", @"-w", kChargeDaemonPlistPath]);
    } else {
        RunTool(lctl, @[@"unload", @"-w", kChargeDaemonPlistPath]);
    }
}

static NSDictionary *EvaluateChargeTick(BOOL forceRestore) {
    NSMutableDictionary *st = [LoadState() mutableCopy];
    BOOL enabled = !forceRestore && [st[@"chargeLimiterEnabled"] boolValue];
    NSInteger lowPct = st[@"chargeLowPct"] ? [st[@"chargeLowPct"] integerValue] : 40;
    NSInteger highPct = st[@"chargeHighPct"] ? [st[@"chargeHighPct"] integerValue] : 80;
    double maxTempC = st[@"chargeMaxTempC"] ? [st[@"chargeMaxTempC"] doubleValue] : 39.0;
    lowPct = MAX(20, MIN(75, lowPct));
    highPct = MAX(lowPct + 5, MIN(95, highPct));
    maxTempC = MAX(35.0, MIN(45.0, maxTempC));

    NSDictionary *tele = ReadBatteryTelemetry();
    BOOL paused = [st[@"chargePausedByLimiter"] boolValue];
    NSString *action = @"none";
    NSString *method = @"";
    NSString *err = nil;
    BOOL opOk = YES;

    if (forceRestore || !enabled) {
        if (forceRestore || paused) {
            opOk = JSSetChargerCharging(YES, &method, &err);
            st[@"chargePausedByLimiter"] = @NO;
            action = forceRestore ? @"restored_charging" : @"disabled_restored";
        } else {
            action = @"idle_disabled";
        }
    } else if ([tele[@"available"] boolValue]) {
        NSInteger pct = [tele[@"batteryPct"] integerValue];
        double tempC = [tele[@"tempC"] doubleValue];
        if (tempC >= maxTempC) {
            opOk = JSSetChargerCharging(NO, &method, &err);
            st[@"chargePausedByLimiter"] = @(opOk);
            action = [NSString stringWithFormat:@"paused_thermal (%.1fC >= %.1fC)", tempC, maxTempC];
        } else if (pct >= highPct) {
            opOk = JSSetChargerCharging(NO, &method, &err);
            st[@"chargePausedByLimiter"] = @(opOk);
            action = [NSString stringWithFormat:@"paused_high (%ld%% >= %ld%%)", (long)pct, (long)highPct];
        } else if (pct <= lowPct && tempC <= (maxTempC - 2.0)) {
            opOk = JSSetChargerCharging(YES, &method, &err);
            st[@"chargePausedByLimiter"] = @NO;
            action = [NSString stringWithFormat:@"resumed_low (%ld%% <= %ld%%)", (long)pct, (long)lowPct];
        } else {
            action = [NSString stringWithFormat:@"hold (%ld%%, %.1fC)", (long)pct, tempC];
        }
    } else {
        opOk = NO;
        err = tele[@"error"] ?: @"Không đọc được cảm biến pin";
        action = @"telemetry_unavailable";
    }

    st[@"lastChargeTickUtc"] = NowIsoUtc();
    st[@"lastChargeAction"] = err ? [NSString stringWithFormat:@"%@ (%@)", action, err] : (method.length ? [NSString stringWithFormat:@"%@ [%@]", action, method] : action);
    SaveState(st);

    NSDictionary *afterTele = ReadBatteryTelemetry();
    return @{
        @"ok": @(opOk),
        @"telemetry": afterTele,
        @"config": @{
            @"enabled": @(enabled),
            @"lowPct": @(lowPct),
            @"highPct": @(highPct),
            @"maxTempC": @(maxTempC),
            @"pausedByLimiter": @([st[@"chargePausedByLimiter"] boolValue]),
            @"deskModeEnabled": @([st[@"deskModeEnabled"] boolValue]),
            @"daemonInstalled": @([[NSFileManager defaultManager] fileExistsAtPath:kChargeDaemonPlistPath]),
            @"lastTickUtc": st[@"lastChargeTickUtc"] ?: @"",
            @"lastAction": st[@"lastChargeAction"] ?: @""
        },
        @"error": err ?: [NSNull null]
    };
}

static NSDictionary *ApplyDeskMode(BOOL enable) {
    NSMutableDictionary *st = [LoadState() mutableCopy];
    st[@"deskModeEnabled"] = @(enable);

    if (enable) {
        st[@"chargeLimiterEnabled"] = @YES;
        if (!st[@"chargeLowPct"]) st[@"chargeLowPct"] = @40;
        if (!st[@"chargeHighPct"]) st[@"chargeHighPct"] = @80;
        if (!st[@"chargeMaxTempC"]) st[@"chargeMaxTempC"] = @39;
        SaveState(st);

        SetChargeDaemonLoaded(YES);

        for (size_t i = 0; i < kAllowedDaemonCount; i++) {
            const JSDaemonSpec *spec = &kAllowedDaemons[i];
            NSString *ident = [NSString stringWithUTF8String:spec->identifier];
            if (spec->heatRisk) {
                if (DaemonDisabledPathForId(ident)) SetDaemonEnabled(spec, YES, NULL);
            } else if (spec->safeAutoDisable) {
                if (DaemonActivePathForId(ident)) SetDaemonEnabled(spec, NO, NULL);
            }
        }

        for (NSString *tKey in @[@"reduce_motion", @"reduce_transparency", @"disable_analytics", @"disable_handoff"]) {
            if (!IsSysTweakEnabled(tKey)) SetSysTweakEnabled(tKey, YES, NULL);
        }

        ApplyJetsamBundleOverride(@"app.backthread.companion", 512, NULL);
        return EvaluateChargeTick(NO);
    } else {
        st[@"chargeLimiterEnabled"] = @NO;
        SaveState(st);
        SetChargeDaemonLoaded(NO);
        return EvaluateChargeTick(YES);
    }
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        EnsureRootUid();
        if (argc < 2) {
            PrintJSONAndExit(@{@"ok": @NO, @"error": @"missing_command"}, 2);
        }
        NSString *cmd = [NSString stringWithUTF8String:argv[1]];

        if ([cmd isEqualToString:@"status"]) {
            PrintJSONAndExit(BuildStatusPayload(), 0);
        }
        else if ([cmd isEqualToString:@"procs"]) {
            NSDictionary *procData = RunningProcessesWithCpu(YES);
            NSArray *all = procData[@"list"] ?: @[];
            NSArray *top = all.count > 40 ? [all subarrayWithRange:NSMakeRange(0, 40)] : all;
            PrintJSONAndExit(@{@"ok": @YES, @"processes": top, @"memory": ReadMemoryStats()}, 0);
        }
        else if ([cmd isEqualToString:@"daemon-set"] && argc >= 4) {
            NSString *ident = [NSString stringWithUTF8String:argv[2]];
            const JSDaemonSpec *spec = FindAllowedDaemon(ident);
            if (!spec) {
                PrintJSONAndExit(@{@"ok": @NO, @"error": @"Daemon không nằm trong danh sách an toàn"}, 1);
            }
            BOOL enable = atoi(argv[3]) != 0;
            NSString *err = nil;
            BOOL ok = SetDaemonEnabled(spec, enable, &err);
            NSMutableDictionary *res = [BuildStatusPayload() mutableCopy];
            res[@"ok"] = @(ok);
            if (!ok && err) res[@"error"] = err;
            PrintJSONAndExit(res, ok ? 0 : 1);
        }
        else if ([cmd isEqualToString:@"daemon-preset"] && argc >= 3) {
            NSString *mode = [NSString stringWithUTF8String:argv[2]];
            if (![@[@"safe", @"bypass", @"restore"] containsObject:mode]) {
                PrintJSONAndExit(@{@"ok": @NO, @"error": @"Chế độ daemon không hợp lệ"}, 1);
            }
            BOOL restoreAll = [mode isEqualToString:@"restore"];
            BOOL bypassMode = [mode isEqualToString:@"bypass"];
            NSUInteger changed = 0;
            NSUInteger restoredHeatRisk = 0;
            for (size_t i = 0; i < kAllowedDaemonCount; i++) {
                const JSDaemonSpec *spec = &kAllowedDaemons[i];
                NSString *ident = [NSString stringWithUTF8String:spec->identifier];
                if (restoreAll) {
                    if (DaemonDisabledPathForId(ident) && SetDaemonEnabled(spec, YES, NULL)) {
                        changed++;
                    }
                } else if (spec->heatRisk) {
                    if (DaemonDisabledPathForId(ident) && SetDaemonEnabled(spec, YES, NULL)) {
                        changed++;
                        restoredHeatRisk++;
                    }
                } else if (spec->safeAutoDisable || (bypassMode && spec->bypassAutoDisable)) {
                    if (DaemonActivePathForId(ident) && SetDaemonEnabled(spec, NO, NULL)) {
                        changed++;
                    }
                }
            }
            NSMutableDictionary *res = [BuildStatusPayload() mutableCopy];
            res[@"mode"] = mode;
            res[@"changed"] = @(changed);
            res[@"restoredHeatRisk"] = @(restoredHeatRisk);
            PrintJSONAndExit(res, 0);
        }
        else if ([cmd isEqualToString:@"purge"]) {
            NSDictionary *before = ReadMemoryStats();
            NSUInteger cleanedBytes = 0;
            NSFileManager *fm = [NSFileManager defaultManager];
            NSArray *cacheTargets = @[
                @"/var/mobile/Library/Caches/com.apple.Safari/WebKitCache",
                @"/var/mobile/Library/Caches/com.apple.WebKit.WebContent",
                @"/var/mobile/Library/Caches/com.apple.WebKit.Networking",
                @"/var/mobile/Library/Caches/com.apple.CacheDeleteAppContainerCaches"
            ];
            for (NSString *path in cacheTargets) {
                cleanedBytes += RemoveContentsOfDirSafe(path);
            }
            NSString *varTmp = @"/var/mobile/Library/Caches";
            for (NSString *item in [fm contentsOfDirectoryAtPath:varTmp error:nil]) {
                if ([item containsString:@"WebKit"] || [item containsString:@"CrashReporter"]) {
                    cleanedBytes += RemoveContentsOfDirSafe([varTmp stringByAppendingPathComponent:item]);
                }
            }
            NSDictionary *procData = RunningProcessesByNameOrPid();
            NSInteger stoppedCount = 0;
            for (NSDictionary *p in procData[@"list"]) {
                NSString *name = p[@"name"];
                for (size_t i = 0; i < kAllowedDaemonCount; i++) {
                    NSString *ident = [NSString stringWithUTF8String:kAllowedDaemons[i].identifier];
                    NSString *shortName = ident.pathExtension ?: ident;
                    if (DaemonDisabledPathForId(ident) && ([name isEqualToString:shortName] || [name isEqualToString:ident])) {
                        kill([p[@"pid"] intValue], SIGTERM);
                        stoppedCount++;
                    }
                }
            }
            usleep(250000);
            NSDictionary *after = ReadMemoryStats();
            double freedMB = MAX(0.0, [after[@"availableMB"] doubleValue] - [before[@"availableMB"] doubleValue]);
            PrintJSONAndExit(@{
                @"ok": @YES,
                @"before": before,
                @"after": after,
                @"freedMB": @(round(freedMB * 10.0) / 10.0),
                @"cleanedKB": @(cleanedBytes / 1024),
                @"stoppedDaemons": @(stoppedCount),
                @"memory": after
            }, 0);
        }
        else if ([cmd isEqualToString:@"boost-pid"] && argc >= 4) {
            int pid = atoi(argv[2]);
            int mb = atoi(argv[3]);
            if (pid <= 1) PrintJSONAndExit(@{@"ok": @NO, @"error": @"PID không hợp lệ"}, 1);
            NSString *err = nil;
            BOOL ok = BoostPidLimit(pid, mb, &err);
            PrintJSONAndExit(ok ? @{@"ok": @YES, @"pid": @(pid), @"limitMB": @(mb)} : @{@"ok": @NO, @"error": err ?: @"Không nâng được Jetsam"}, ok ? 0 : 1);
        }
        else if ([cmd isEqualToString:@"boost-apps"] && argc >= 3) {
            int mb = atoi(argv[2]);
            NSDictionary *procData = RunningProcessesByNameOrPid();
            NSInteger boosted = 0;
            NSMutableArray *names = [NSMutableArray new];
            for (NSDictionary *p in procData[@"list"]) {
                NSString *name = p[@"name"];
                BOOL userApp = [p[@"isUserApp"] boolValue];
                BOOL interesting = userApp ||
                    [name containsString:@"Reynard"] ||
                    [name containsString:@"Gecko"] ||
                    [name containsString:@"BackThread"] ||
                    [name containsString:@"MobileSafari"] ||
                    [name containsString:@"WebContent"];
                if (interesting && BoostPidLimit([p[@"pid"] intValue], mb, NULL)) {
                    boosted++;
                    [names addObject:name];
                }
            }
            PrintJSONAndExit(@{@"ok": @YES, @"boosted": @(boosted), @"limitMB": @(mb), @"apps": names}, 0);
        }
        else if ([cmd isEqualToString:@"kill-pid"] && argc >= 3) {
            int pid = atoi(argv[2]);
            if (pid <= 1 || pid == getpid()) PrintJSONAndExit(@{@"ok": @NO, @"error": @"Không thể tắt tiến trình này"}, 1);
            NSDictionary *procData = RunningProcessesByNameOrPid();
            for (NSDictionary *p in procData[@"list"]) {
                if ([p[@"pid"] intValue] == pid) {
                    if (![p[@"killable"] boolValue]) {
                        PrintJSONAndExit(@{@"ok": @NO, @"error": @"Tiến trình hệ thống quan trọng không được tắt"}, 1);
                    }
                    int rc = kill(pid, SIGTERM);
                    if (rc != 0) PrintJSONAndExit(@{@"ok": @NO, @"error": @"Không gửi được tín hiệu SIGTERM"}, 1);
                    usleep(180000);
                    PrintJSONAndExit(@{@"ok": @YES, @"pid": @(pid), @"memory": ReadMemoryStats()}, 0);
                }
            }
            PrintJSONAndExit(@{@"ok": @NO, @"error": @"Không tìm thấy tiến trình"}, 1);
        }
        else if ([cmd isEqualToString:@"jetsam-preset"] && argc >= 3) {
            NSString *preset = [NSString stringWithUTF8String:argv[2]];
            if (![@[@"default", @"lenient", @"max1gb"] containsObject:preset]) {
                PrintJSONAndExit(@{@"ok": @NO, @"error": @"Preset không hợp lệ"}, 1);
            }
            NSString *err = nil;
            BOOL ok = ApplyJetsamPreset(preset, &err);
            NSMutableDictionary *res = [BuildStatusPayload() mutableCopy];
            res[@"ok"] = @(ok);
            if (!ok && err) res[@"error"] = err;
            PrintJSONAndExit(res, ok ? 0 : 1);
        }
        else if ([cmd isEqualToString:@"sys-status"]) {
            PrintJSONAndExit(@{@"ok": @YES, @"sysTweaks": BuildSysTweaksArray()}, 0);
        }
        else if ([cmd isEqualToString:@"sys-set"] && argc >= 4) {
            NSString *key = [NSString stringWithUTF8String:argv[2]];
            BOOL enable = atoi(argv[3]) != 0;
            NSString *err = nil;
            BOOL ok = SetSysTweakEnabled(key, enable, &err);
            NSMutableDictionary *res = [BuildStatusPayload() mutableCopy];
            res[@"ok"] = @(ok);
            if (!ok && err) res[@"error"] = err;
            PrintJSONAndExit(res, ok ? 0 : 1);
        }
        else if ([cmd isEqualToString:@"sys-preset"] && argc >= 3) {
            NSString *mode = [NSString stringWithUTF8String:argv[2]];
            if (![@[@"lite", @"restore"] containsObject:mode]) {
                PrintJSONAndExit(@{@"ok": @NO, @"error": @"Preset hệ thống không hợp lệ"}, 1);
            }
            BOOL enableLite = [mode isEqualToString:@"lite"];
            NSUInteger changed = 0;
            for (size_t i = 0; i < kSysTweakCount; i++) {
                const JSSysTweakSpec *t = &kSysTweaks[i];
                NSString *key = [NSString stringWithUTF8String:t->key];
                BOOL target = enableLite ? t->recommendLite : NO;
                if (IsSysTweakEnabled(key) != target && SetSysTweakEnabled(key, target, NULL)) {
                    changed++;
                }
            }
            NSMutableDictionary *res = [BuildStatusPayload() mutableCopy];
            res[@"ok"] = @YES;
            res[@"mode"] = mode;
            res[@"changed"] = @(changed);
            PrintJSONAndExit(res, 0);
        }
        else if ([cmd isEqualToString:@"respring"]) {
            NSString *sbreload = @"/usr/bin/sbreload";
            if ([[NSFileManager defaultManager] isExecutableFileAtPath:sbreload]) {
                RunTool(sbreload, @[]);
            } else {
                NSString *killall = [[NSFileManager defaultManager] isExecutableFileAtPath:@"/usr/bin/killall"] ? @"/usr/bin/killall" : @"/bin/killall";
                RunTool(killall, @[@"-9", @"SpringBoard"]);
            }
            PrintJSONAndExit(@{@"ok": @YES}, 0);
        }
        else if ([cmd isEqualToString:@"jetsam-override"] && argc >= 4) {
            NSString *bid = [NSString stringWithUTF8String:argv[2]];
            NSInteger mb = atoi(argv[3]);
            NSString *err = nil;
            BOOL ok = ApplyJetsamBundleOverride(bid, mb, &err);
            PrintJSONAndExit(ok ? @{@"ok": @YES, @"bundleId": bid, @"limitMB": @(mb)} : @{@"ok": @NO, @"error": err ?: @"Lỗi"}, ok ? 0 : 1);
        }
        else if ([cmd isEqualToString:@"charge-status"]) {
            NSMutableDictionary *st = [LoadState() mutableCopy];
            NSInteger lowPct = st[@"chargeLowPct"] ? [st[@"chargeLowPct"] integerValue] : 40;
            NSInteger highPct = st[@"chargeHighPct"] ? [st[@"chargeHighPct"] integerValue] : 80;
            double maxTempC = st[@"chargeMaxTempC"] ? [st[@"chargeMaxTempC"] doubleValue] : 39.0;
            PrintJSONAndExit(@{
                @"ok": @YES,
                @"telemetry": ReadBatteryTelemetry(),
                @"config": @{
                    @"enabled": @([st[@"chargeLimiterEnabled"] boolValue]),
                    @"lowPct": @(lowPct),
                    @"highPct": @(highPct),
                    @"maxTempC": @(maxTempC),
                    @"pausedByLimiter": @([st[@"chargePausedByLimiter"] boolValue]),
                    @"deskModeEnabled": @([st[@"deskModeEnabled"] boolValue]),
                    @"daemonInstalled": @([[NSFileManager defaultManager] fileExistsAtPath:kChargeDaemonPlistPath]),
                    @"lastTickUtc": st[@"lastChargeTickUtc"] ?: @"",
                    @"lastAction": st[@"lastChargeAction"] ?: @""
                }
            }, 0);
        }
        else if ([cmd isEqualToString:@"charge-config"] && argc >= 6) {
            BOOL en = atoi(argv[2]) != 0;
            NSInteger low = MAX(20, MIN(75, atoi(argv[3])));
            NSInteger high = MAX(low + 5, MIN(95, atoi(argv[4])));
            double maxTemp = MAX(35.0, MIN(45.0, atof(argv[5])));

            NSMutableDictionary *st = [LoadState() mutableCopy];
            st[@"chargeLimiterEnabled"] = @(en);
            st[@"chargeLowPct"] = @(low);
            st[@"chargeHighPct"] = @(high);
            st[@"chargeMaxTempC"] = @(maxTemp);
            SaveState(st);

            SetChargeDaemonLoaded(en);
            NSDictionary *res = EvaluateChargeTick(!en);
            PrintJSONAndExit(res, [res[@"ok"] boolValue] ? 0 : 1);
        }
        else if ([cmd isEqualToString:@"charge-tick"]) {
            NSDictionary *res = EvaluateChargeTick(NO);
            PrintJSONAndExit(res, [res[@"ok"] boolValue] ? 0 : 1);
        }
        else if ([cmd isEqualToString:@"charge-restore"]) {
            NSMutableDictionary *st = [LoadState() mutableCopy];
            st[@"chargeLimiterEnabled"] = @NO;
            st[@"deskModeEnabled"] = @NO;
            SaveState(st);
            SetChargeDaemonLoaded(NO);
            NSDictionary *res = EvaluateChargeTick(YES);
            PrintJSONAndExit(res, [res[@"ok"] boolValue] ? 0 : 1);
        }
        else if ([cmd isEqualToString:@"desk-mode"] && argc >= 3) {
            BOOL en = atoi(argv[2]) != 0;
            NSDictionary *res = ApplyDeskMode(en);
            PrintJSONAndExit(res, [res[@"ok"] boolValue] ? 0 : 1);
        }

        PrintJSONAndExit(@{@"ok": @NO, @"error": @"unknown_command"}, 2);
    }
    return 0;
}

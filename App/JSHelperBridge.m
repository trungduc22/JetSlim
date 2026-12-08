#import "JSHelperBridge.h"
#import <mach/mach.h>
#import <mach/mach_host.h>
#import <sys/sysctl.h>
#import <spawn.h>

extern char **environ;

@implementation JSHelperBridge

+ (NSString *)helperPath {
    NSString *bundleExe = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"jetslim_helper"];
    if ([[NSFileManager defaultManager] isExecutableFileAtPath:bundleExe]) return bundleExe;
    return @"/Applications/JetSlim.app/jetslim_helper";
}

+ (NSDictionary *)localMemoryFallback {
    uint64_t totalBytes = 0;
    size_t sz = sizeof(totalBytes);
    sysctlbyname("hw.memsize", &totalBytes, &sz, NULL, 0);
    vm_size_t pageSize = 16384;
    host_page_size(mach_host_self(), &pageSize);
    vm_statistics64_data_t vm;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vm, &count) != KERN_SUCCESS) {
        return @{@"totalMB": @(totalBytes / (1024.0 * 1024.0)), @"availableMB": @0, @"activeMB": @0, @"wiredMB": @0, @"compressedMB": @0};
    }
    double toMB = (double)pageSize / (1024.0 * 1024.0);
    double avail = (double)(vm.free_count + vm.inactive_count + vm.speculative_count) * toMB;
    return @{
        @"totalMB": @(round((totalBytes / (1024.0 * 1024.0)) * 10.0) / 10.0),
        @"availableMB": @(round(avail * 10.0) / 10.0),
        @"activeMB": @(round((double)vm.active_count * toMB * 10.0) / 10.0),
        @"wiredMB": @(round((double)vm.wire_count * toMB * 10.0) / 10.0),
        @"compressedMB": @(round((double)vm.compressor_page_count * toMB * 10.0) / 10.0)
    };
}

+ (void)runCommand:(NSArray<NSString *> *)arguments completion:(void (^)(NSDictionary * _Nullable result, NSString * _Nullable error))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *exe = [self helperPath];
        if (![[NSFileManager defaultManager] isExecutableFileAtPath:exe]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil, @"Không tìm thấy jetslim_helper");
            });
            return;
        }

        int pipeFds[2] = {-1, -1};
        if (pipe(pipeFds) != 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil, @"Lỗi tạo pipe kết nối helper");
            });
            return;
        }

        posix_spawn_file_actions_t actions;
        posix_spawn_file_actions_init(&actions);
        posix_spawn_file_actions_adddup2(&actions, pipeFds[1], STDOUT_FILENO);
        posix_spawn_file_actions_addclose(&actions, pipeFds[0]);
        posix_spawn_file_actions_addclose(&actions, pipeFds[1]);

        NSMutableArray<NSString *> *argvList = [NSMutableArray arrayWithObject:exe];
        [argvList addObjectsFromArray:arguments];
        const char **argv = (const char **)calloc(argvList.count + 1, sizeof(char *));
        for (NSUInteger i = 0; i < argvList.count; i++) {
            argv[i] = argvList[i].UTF8String;
        }

        pid_t pid = 0;
        int rc = posix_spawn(&pid, exe.UTF8String, &actions, NULL, (char * const *)argv, environ);
        posix_spawn_file_actions_destroy(&actions);
        free(argv);
        close(pipeFds[1]);

        if (rc != 0 || pid <= 0) {
            close(pipeFds[0]);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil, [NSString stringWithFormat:@"Không khởi chạy được helper (rc=%d)", rc]);
            });
            return;
        }

        NSMutableData *buf = [NSMutableData new];
        char tmp[4096];
        ssize_t n;
        while ((n = read(pipeFds[0], tmp, sizeof(tmp))) > 0) {
            [buf appendBytes:tmp length:(NSUInteger)n];
        }
        close(pipeFds[0]);

        int status = 0;
        waitpid(pid, &status, 0);

        NSError *jsonErr = nil;
        id parsed = buf.length ? [NSJSONSerialization JSONObjectWithData:buf options:0 error:&jsonErr] : nil;
        NSDictionary *dict = [parsed isKindOfClass:NSDictionary.class] ? parsed : nil;
        NSString *err = nil;
        if (!dict) {
            err = jsonErr.localizedDescription ?: @"Helper không trả dữ liệu hợp lệ";
        } else if (dict[@"ok"] && ![dict[@"ok"] boolValue]) {
            err = [dict[@"error"] isKindOfClass:NSString.class] ? dict[@"error"] : @"Thao tác thất bại";
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(dict, err);
        });
    });
}

@end

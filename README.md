# JetSlim v1.2.0

Native Objective-C iOS 12+ RAM cleaner, curated LaunchDaemon manager, Jetsam optimizer, and **24/7 Desk Mode + Charge Limiter (40–80%)** for jailbroken rootful devices.

## Verification Scope (CI / Compile vs Physical Device)

- **Verified in CI (`macos-latest` + `iPhoneOS13.7.sdk`)**:
  - Zero-warning Objective-C compilation (`-Wall -Wextra -Werror -Werror=unguarded-availability-new`) for both `JetSlim` and setuid `jetslim_helper` (dynamic `dlopen`/`dlsym` `IOKit` binding).
  - Mach-O verification via `otool -l` + `scripts/package_jetslim.py`: `arm64`, `LC_VERSION_MIN_IPHONEOS` (`minos=12.0.0`), no chained fixups, ad-hoc signed with `entitlements.plist` / `helper-entitlements.plist`.
  - Rootful `.deb` packaging with `04755` `jetslim_helper`, `/Library/LaunchDaemons/com.lopitan.jetslim.chargelimiter.plist`, `postinst`, and `prerm` (auto-restores charging on removal).
- **Requires On-Device Physical Testing (iPhone 7 iOS 12.4.1 / iPhone 6s Plus / iPhone 6)**:
  - Whether `IORegistryEntrySetCFProperty(AppleARMPMUCharger, "IsCharging" / "ExternalChargeCapable", kCFBooleanFalse)` is accepted by your specific device's PMU/kernel & jailbreak entitlements at runtime. If the PMU rejects writes, `jetslim_helper` surfaces the exact `kern_return_t` status without crashing.

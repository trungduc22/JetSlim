#!/usr/bin/env python3
"""Mach-O verifier and pure-Python rootful .deb builder for JetSlim."""

from __future__ import annotations

import argparse
import io
import struct
import tarfile
import time
from pathlib import Path


def inspect_macho(path: Path) -> dict:
    data = path.read_bytes()
    magic = struct.unpack_from("<I", data, 0)[0]
    if magic != 0xFEEDFACF:
        raise AssertionError(f"Expected 64-bit little-endian Mach-O in {path}, got {hex(magic)}")
    cputype, _, _, ncmds = struct.unpack_from("<IIII", data, 4)
    if cputype != 0x0100000C:
        raise AssertionError(f"Expected arm64 cputype 0x0100000C in {path}, got {hex(cputype)}")

    off = 32
    minos = None
    sdk = None
    link_fmt = None
    has_chained = False
    has_exports_trie = False
    signed = False

    def fmt_ver(v: int) -> str:
        return f"{v >> 16}.{(v >> 8) & 0xFF}.{v & 0xFF}"

    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", data, off)
        if cmd == 0x25:  # LC_VERSION_MIN_IPHONEOS
            v, s = struct.unpack_from("<II", data, off + 8)
            minos, sdk = fmt_ver(v), fmt_ver(s)
            link_fmt = "LC_VERSION_MIN_IPHONEOS"
        elif cmd == 0x32:  # LC_BUILD_VERSION
            _, m, s, _ = struct.unpack_from("<IIII", data, off + 8)
            minos, sdk = fmt_ver(m), fmt_ver(s)
            link_fmt = "LC_BUILD_VERSION"
        elif cmd == 0x1D:  # LC_CODE_SIGNATURE
            signed = True
        elif cmd == 0x80000034:  # LC_DYLD_CHAINED_FIXUPS
            has_chained = True
        elif cmd == 0x80000033:  # LC_DYLD_EXPORTS_TRIE
            has_exports_trie = True
        off += cmdsize

    return {
        "minos": minos,
        "sdk": sdk,
        "link_fmt": link_fmt,
        "has_chained": has_chained,
        "has_exports_trie": has_exports_trie,
        "signed": signed,
    }


def _ar_member(name: str, payload: bytes) -> bytes:
    header = f"{name:<16}{int(time.time()):<12}0     0     100644  {len(payload):<10}`\n".encode("ascii")
    out = header + payload
    if len(out) % 2 == 1:
        out += b"\n"
    return out


def _build_tar_gz(files: list[tuple[str, bytes, int]], dirs: list[str]) -> bytes:
    buf = io.BytesIO()
    now = int(time.time())
    with tarfile.open(fileobj=buf, mode="w:gz") as tf:
        for d in dirs:
            ti = tarfile.TarInfo(d)
            ti.type = tarfile.DIRTYPE
            ti.mode = 0o755
            ti.mtime = now
            tf.addfile(ti)
        for arcname, payload, mode in files:
            ti = tarfile.TarInfo(arcname)
            ti.size = len(payload)
            ti.mode = mode
            ti.mtime = now
            tf.addfile(ti, io.BytesIO(payload))
    return buf.getvalue()


def build_deb(out_deb: Path, control_text: str, app_dir: Path, launchdaemon_plist: Path) -> None:
    files: list[tuple[str, bytes, int]] = []
    dirs = [
        ".",
        "./Applications",
        f"./Applications/{app_dir.name}",
        "./Library",
        "./Library/LaunchDaemons",
    ]

    total_kb = 0
    for item in sorted(app_dir.rglob("*")):
        rel = item.relative_to(app_dir).as_posix()
        arc = f"./Applications/{app_dir.name}/{rel}"
        if item.is_dir():
            dirs.append(arc)
        else:
            raw = item.read_bytes()
            total_kb += (len(raw) + 1023) // 1024
            if item.name == "jetslim_helper":
                mode = 0o4755
            elif item.name == "JetSlim":
                mode = 0o755
            else:
                mode = 0o644
            files.append((arc, raw, mode))

    daemon_bytes = launchdaemon_plist.read_bytes()
    total_kb += (len(daemon_bytes) + 1023) // 1024
    files.append((f"./Library/LaunchDaemons/{launchdaemon_plist.name}", daemon_bytes, 0o644))

    lines = [line for line in control_text.splitlines() if not line.startswith("Installed-Size:")]
    lines.append(f"Installed-Size: {max(1, total_kb)}")
    final_control = ("\n".join(lines) + "\n").encode("utf-8")

    postinst = (
        "#!/bin/sh\n"
        'export PATH="/usr/sbin:/usr/bin:/sbin:/bin:$PATH"\n'
        "chmod 0755 /Applications/JetSlim.app/JetSlim 2>/dev/null || true\n"
        "chown root:wheel /Applications/JetSlim.app/jetslim_helper 2>/dev/null || true\n"
        "chmod 4755 /Applications/JetSlim.app/jetslim_helper 2>/dev/null || true\n"
        "chown root:wheel /Library/LaunchDaemons/com.lopitan.jetslim.chargelimiter.plist 2>/dev/null || true\n"
        "chmod 0644 /Library/LaunchDaemons/com.lopitan.jetslim.chargelimiter.plist 2>/dev/null || true\n"
        "uicache -p /Applications/JetSlim.app 2>/dev/null || uicache 2>/dev/null || true\n"
    ).encode("utf-8")

    prerm = (
        "#!/bin/sh\n"
        'export PATH="/usr/sbin:/usr/bin:/sbin:/bin:$PATH"\n'
        "launchctl unload -w /Library/LaunchDaemons/com.lopitan.jetslim.chargelimiter.plist 2>/dev/null || true\n"
        "/Applications/JetSlim.app/jetslim_helper charge-restore >/dev/null 2>&1 || true\n"
    ).encode("utf-8")

    control_tgz = _build_tar_gz(
        [
            ("./control", final_control, 0o644),
            ("./postinst", postinst, 0o755),
            ("./prerm", prerm, 0o755),
        ],
        ["."],
    )
    data_tgz = _build_tar_gz(files, dirs)

    deb_bytes = (
        b"!<arch>\n"
        + _ar_member("debian-binary", b"2.0\n")
        + _ar_member("control.tar.gz", control_tgz)
        + _ar_member("data.tar.gz", data_tgz)
    )
    out_deb.parent.mkdir(parents=True, exist_ok=True)
    out_deb.write_bytes(deb_bytes)
    print(f"Built {out_deb} ({len(deb_bytes)} bytes)")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--app-dir", required=True, type=Path)
    ap.add_argument("--control", required=True, type=Path)
    ap.add_argument("--daemon-plist", required=True, type=Path)
    ap.add_argument("--out-dir", required=True, type=Path)
    ap.add_argument("--version", required=True)
    args = ap.parse_args()

    for bin_name in ("JetSlim", "jetslim_helper"):
        meta = inspect_macho(args.app_dir / bin_name)
        print(f"Verified Mach-O ({bin_name}):", meta)
        assert meta["minos"] == "12.0.0", f"Expected minos=12.0.0 for {bin_name}, got {meta['minos']}"
        assert not meta["has_chained"], f"Unexpected LC_DYLD_CHAINED_FIXUPS in {bin_name}"
        assert not meta["has_exports_trie"], f"Unexpected LC_DYLD_EXPORTS_TRIE in {bin_name}"
        assert meta["signed"], f"Expected ad-hoc LC_CODE_SIGNATURE in {bin_name}"

    ctrl = args.control.read_text(encoding="utf-8")
    out_deb = args.out_dir / f"JetSlim-{args.version}-rootful.deb"
    build_deb(out_deb, ctrl, args.app_dir, args.daemon_plist)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""DiscordFix static build checks (runs in CI and locally).

Checks: CRLF in bat/cmd, duplicate labels, preset file references,
Lua blob/function references, version consistency, Lua compat version.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors = []
warnings = []


def err(msg):
    errors.append(msg)


def warn(msg):
    warnings.append(msg)


def read(p):
    return p.read_bytes().decode("utf-8", errors="replace")


# 1. CRLF line endings in batch files
bat_files = list(ROOT.glob("*.bat")) + list((ROOT / "pre-configs").glob("*.bat"))
bat_files += [ROOT / "blockcheck.cmd", ROOT / "switch_game_mode.cmd"]
for p in bat_files:
    if not p.exists():
        err(f"missing batch file: {p.name}")
        continue
    data = p.read_bytes()
    lf_only = data.replace(b"\r\n", b"").count(b"\n")
    if lf_only:
        err(f"{p.relative_to(ROOT)}: {lf_only} LF-only lines (batch files must be CRLF)")

# 2. Duplicate labels
for p in [ROOT / "service.bat"] + list((ROOT / "pre-configs").glob("*.bat")):
    labels = {}
    for i, line in enumerate(read(p).splitlines(), 1):
        m = re.match(r"^:([A-Za-z_][\w-]*)\s*$", line)
        if m:
            labels.setdefault(m.group(1).lower(), []).append(i)
    for name, lines in labels.items():
        if len(lines) > 1:
            err(f"{p.relative_to(ROOT)}: duplicate label :{name} at lines {lines}")

# 3. Preset references to bin/lists/lua files
ref_re = re.compile(r"%(BIN|LISTS|LUA)%([\w .\\/-]+\.(?:bin|txt|lua))")
for p in (ROOT / "pre-configs").glob("*.bat"):
    text = read(p)
    if not re.search(r"winws2?\.exe", text):
        err(f"{p.name}: no winws/winws2 start line")
    for var, name in ref_re.findall(text):
        folder = {"BIN": "bin", "LISTS": "lists", "LUA": "lua"}[var]
        target = ROOT / folder / name
        if not target.exists():
            err(f"{p.name}: references missing {folder}/{name}")

# 4. Lua blobs referenced by presets exist in blobs.lua and on disk
blobs_lua = read(ROOT / "lua" / "blobs.lua")
blob_map = dict(re.findall(r'(\w+)\s*=\s*"([\w.-]+\.bin)"', blobs_lua))
builtin_blobs = {"fake_default_tls", "fake_default_http", "fake_default_quic"}
for name, file in blob_map.items():
    if not (ROOT / "bin" / file).exists():
        err(f"blobs.lua: {name} -> missing bin/{file}")
for p in (ROOT / "pre-configs").glob("*.bat"):
    for blob in re.findall(r"blob=([\w]+)", read(p)):
        if blob not in blob_map and blob not in builtin_blobs:
            err(f"{p.name}: unknown blob '{blob}' (not in blobs.lua, not builtin)")

# 5. Lua desync functions exist
lua_funcs = set()
for p in (ROOT / "lua").glob("*.lua"):
    lua_funcs.update(re.findall(r"^function\s+([A-Za-z_]\w*)\s*\(", read(p), re.M))
for p in (ROOT / "pre-configs").glob("*.bat"):
    for func in re.findall(r"--lua-desync=(\w+)", read(p)):
        if func not in lua_funcs:
            err(f"{p.name}: lua function '{func}' not defined in lua/*.lua")

# 6. Lua init files referenced by presets exist
for p in (ROOT / "pre-configs").glob("*.bat"):
    for lua in re.findall(r'--lua-init=@"%LUA%([\w.-]+)"', read(p)):
        if not (ROOT / "lua" / lua).exists():
            err(f"{p.name}: missing lua/{lua}")

# 7. Version consistency: service.bat LOCAL_VERSION vs bin/version.txt
svc = read(ROOT / "service.bat")
m = re.search(r'set "LOCAL_VERSION=([\d.]+)"', svc)
local_ver = m.group(1) if m else None
file_ver = read(ROOT / "bin" / "version.txt").strip()


def norm(v):
    parts = (v.split(".") + ["0", "0"])[:3]
    return ".".join(parts)


if not local_ver:
    err("service.bat: LOCAL_VERSION not found")
elif norm(local_ver) != norm(file_ver):
    err(f"version mismatch: service.bat={local_ver} bin/version.txt={file_ver}")

# 8. Lua compat version must match across lua files
compat = {}
for p in (ROOT / "lua").glob("*.lua"):
    m = re.search(r"NFQWS2_COMPAT_VER_REQUIRED\s*=\s*(\d+)", read(p))
    if m:
        compat[p.name] = m.group(1)
if len(set(compat.values())) > 1:
    err(f"lua compat version mismatch: {compat}")

# 9. Engines present
for exe, min_size in [("winws.exe", 100_000), ("winws2.exe", 400_000)]:
    p = ROOT / "bin" / exe
    if not p.exists() or p.stat().st_size < min_size:
        err(f"bin/{exe} missing or too small")

# 10. Updater and auto-select present
for f in ["utils/update.ps1", "utils/autoselect.ps1", "utils/quicksetup.ps1",
          "ОБНОВИТЬ сборку.bat", "АВТОПОДБОР стратегии.bat", "БЫСТРАЯ НАСТРОЙКА.bat"]:
    if not (ROOT / f).exists():
        err(f"missing {f}")

for w in warnings:
    print(f"[WARN] {w}")
if errors:
    for e in errors:
        print(f"[FAIL] {e}")
    print(f"\n{len(errors)} error(s)")
    sys.exit(1)
print(f"All static checks passed ({len(bat_files)} batch files, "
      f"{len(list((ROOT / 'pre-configs').glob('*.bat')))} presets, "
      f"{len(blob_map)} blobs, {len(lua_funcs)} lua functions)")
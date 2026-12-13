"""Behaviour probes for dotbins: one existing invocation on a fixed tools folder, everything a
user would see.

    python probe.py <name>        (run from the project folder, with the virtualenv's python)

The tool is the project's console script `dotbins` from the virtualenv, an editable install, so
it runs the project as it is now. Each probe runs in a fresh temporary folder <PROBE> that holds
its own home folder (HOME, XDG_CONFIG_HOME), built from ../fixtures:
  full    ~/.config/dotbins/dotbins.yaml (30 tools, in an order that is not alphabetical),
          ~/.dotbins/manifest.json (54 entries: 24 of the tools and `exa`, which is not in the
          config; 6 tools without an entry) and a sparse placeholder file of fixed size for every
          installed binary under ~/.dotbins/<platform>/<arch>/bin/, every mtime 2026-11-30 12:00 UTC;
          and <PROBE>/small.yaml (5 tools) for --config-file
  empty   an empty home folder (no config: dotbins warns and uses its defaults)
TZ=UTC, NO_COLOR=1, TERM=dumb, COLUMNS=120 (rich draws its tables to that width),
LC_ALL=C.UTF-8, PYTHONHASHSEED=0, stdin from /dev/null. No probe runs get or sync (network).

Printed: stdout, stderr, the exit status, and every file under <PROBE> that the run added,
changed or removed (a README.md in full, other files as a sha256 of their masked text).
Masks (each replaces only the exact text computed here, so any other wording still shows):
  - the temporary folder is written as <PROBE>;
  - <AGE>: an age that `status` computes against the clock, `humanize_time_ago(updated_at)`
    ("38d1h"): the probe computes the same text for every updated_at of the manifest with the
    snapshot's formula, just before and just after the run, and replaces each of them where it
    stands as a whole token; an age followed by padding keeps the padded width, so the table
    layout does not move when an age gets one digit longer;
  - <DATE>: the README's "generated on <today, %b %d, %Y>", today computed before and after;
  - <PLATFORM>: the README's "Current platform: **linux/arm64**" (the host's platform/arch);
  - <VERSION>: the installed package version (dotbins.__version__ comes from the installed
    metadata, which versioningit writes at install time; a reinstall of the same code would
    give a different string).
"""
import hashlib
import importlib.metadata
import json
import os
import platform as platform_module
import re
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path

FIXTURES = Path(__file__).resolve().parent.parent / "fixtures"
FIXED_MTIME = 1796040000        # 2026-11-30 12:00:00 UTC
PROBES = {
    # name: (arguments after `dotbins`, home folder)
    "list": (["list"], "full"),
    "list-config": (["--config-file", "{top}/small.yaml", "list"], "full"),
    "list-empty": (["list"], "empty"),
    "status": (["status"], "full"),
    "status-full": (["status", "--full"], "full"),
    "status-platform": (["status", "--full", "--platform", "macos"], "full"),
    "status-arch": (["status", "--architecture", "amd64"], "full"),
    "status-empty": (["--tools-dir", "{top}/no-tools", "status", "--platform", "macos"], "full"),
    "status-nomatch": (["status", "--platform", "windows"], "full"),
    "readme": (["readme"], "full"),
    "readme-nofile": (["readme", "--no-file"], "full"),
    "readme-noprint": (["readme", "--no-print"], "full"),
    "readme-empty": (["--tools-dir", "{top}/empty-tools", "readme"], "full"),
    "version": (["version"], "empty"),
    "version-flag": (["--version"], "empty"),
    "version-verbose": (["-v", "version"], "empty"),
    "init": (["init"], "full"),
    "help": (["--help"], "empty"),
}


def build_full(home):
    (home / ".config" / "dotbins").mkdir(parents=True)
    shutil.copy(FIXTURES / "dotbins.yaml", home / ".config" / "dotbins" / "dotbins.yaml")
    tools = home / ".dotbins"
    tools.mkdir()
    shutil.copy(FIXTURES / "manifest.json", tools / "manifest.json")
    for line in (FIXTURES / "binaries.txt").read_text().splitlines():
        rel, size = line.split()
        path = tools / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        with open(path, "wb") as f:
            f.truncate(int(size))
        path.chmod(0o755)


def snapshot(top):
    return {p: (p.stat().st_size, p.stat().st_mtime_ns) for p in top.rglob("*") if p.is_file()}


def humanize_time_ago(date_str, now):
    """The snapshot's dotbins.utils.humanize_time_ago (v2.11.0), with `now` given."""
    diff = now - datetime.fromisoformat(date_str)
    days, hours = diff.days, diff.seconds // 3600
    minutes, seconds = (diff.seconds % 3600) // 60, diff.seconds % 60
    if days > 0:
        return f"{days}d{hours}h" if hours > 0 else f"{days}d"
    if hours > 0:
        return f"{hours}h{minutes}m" if minutes > 0 else f"{hours}h"
    if minutes > 0:
        return f"{minutes}m{seconds}s" if seconds > 0 else f"{minutes}m"
    return f"{seconds}s" if seconds > 0 else "0s"


def clock_texts(updated):
    now = datetime.now()
    return {humanize_time_ago(u, now) for u in updated}, {now.strftime("%b %d, %Y")}


name = sys.argv[1]
args, kind = PROBES[name]
os.environ["TZ"] = "UTC"
time.tzset()
top = Path(tempfile.mkdtemp(prefix="probe-"))
home = top / "home"
home.mkdir()
if kind == "full":
    build_full(home)
    shutil.copy(FIXTURES / "small.yaml", top / "small.yaml")
    (top / "empty-tools").mkdir()
for p in [top, *top.rglob("*")]:
    os.utime(p, (FIXED_MTIME, FIXED_MTIME), follow_symlinks=False)
args = [a.format(top=top) for a in args]

env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"),
           XDG_CACHE_HOME=str(home / ".cache"), XDG_DATA_HOME=str(home / ".local" / "share"),
           TZ="UTC", NO_COLOR="1", TERM="dumb", COLUMNS="120", LINES="50", LC_ALL="C.UTF-8",
           PYTHONHASHSEED="0")
for k in ("FORCE_COLOR", "GITHUB_TOKEN", "GH_TOKEN"):
    env.pop(k, None)
dotbins = shutil.which("dotbins", path=os.path.dirname(sys.executable) + os.pathsep + env.get("PATH", ""))
if dotbins is None:
    print("the `dotbins` console script is not installed")
    sys.exit(97)
try:
    version = importlib.metadata.version("dotbins")
except importlib.metadata.PackageNotFoundError:
    version = None

manifest = json.loads((FIXTURES / "manifest.json").read_text())
updated = [v["updated_at"] for k, v in manifest.items() if k != "version"]
ages, dates = clock_texts(updated)
before = snapshot(top)
r = subprocess.run([dotbins, *args], cwd=top, env=env, capture_output=True, text=True, timeout=100,
                   stdin=subprocess.DEVNULL)
after = snapshot(top)
more_ages, more_dates = clock_texts(updated)
ages |= more_ages
dates |= more_dates
cur_platform = {"darwin": "macos", "win32": "windows"}.get(sys.platform, sys.platform)
machine = platform_module.machine().lower()
cur_arch = {"aarch64": "arm64", "x86_64": "amd64"}.get(machine, machine)

AGE_RE = re.compile(r"(?<![\w./-])(" + "|".join(re.escape(a) for a in sorted(ages, key=len, reverse=True))
                    + r")(?![\w./-])( *)")


def age_mask(m):
    """An age that fills a table cell (padding up to a cell border or the end of the line)
    keeps the cell's width; an age inside other text keeps the spaces after it."""
    pad = m.group(2)
    nxt = m.string[m.end():m.end() + 1]
    if pad and nxt in ("", "\n", "\u2502", "\u2503", "|"):
        return "<AGE>".ljust(max(len(m.group(1)) + len(pad), len("<AGE>") + 1))
    return "<AGE>" + pad


def clean(text):
    for form in sorted({str(top), str(top.resolve())}, key=len, reverse=True):
        text = text.replace(form, "<PROBE>")
    text = AGE_RE.sub(age_mask, text)
    for d in dates:
        text = text.replace(f"generated on {d}", "generated on <DATE>")
    text = re.sub(r"(Current platform: \**)" + re.escape(f"{cur_platform}/{cur_arch}"), r"\1<PLATFORM>", text)
    if version:
        text = re.sub(r"(?<![\d.])" + re.escape(version) + r"(?!\.?\d)", "<VERSION>", text)
    return text


out = ["--- stdout\n" + clean(r.stdout), "--- stderr\n" + clean(r.stderr), f"--- exit {r.returncode}"]
changed = sorted(set(before) ^ set(after) | {p for p in before.keys() & after.keys() if before[p] != after[p]})
if changed:
    out.append("--- files added, changed or removed")
for p in changed:
    rel = str(p.relative_to(top))
    if p not in after:
        out.append(f"{rel}: removed")
        continue
    text = clean(p.read_bytes().decode("utf-8", errors="replace"))
    if p.name == "README.md":
        out.append(f"{rel}:\n{text}\n--- end of {rel}")
    else:
        out.append(f"{rel}: sha256 {hashlib.sha256(text.encode()).hexdigest()}")
print("\n".join(out))
shutil.rmtree(top, ignore_errors=True)
sys.exit(r.returncode)

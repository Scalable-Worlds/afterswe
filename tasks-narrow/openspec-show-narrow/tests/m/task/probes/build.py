"""Build OpenSpec from the project as it is now (run from the project folder), once per state
of the sources.

`pnpm run build` (tsc, src/ -> dist/) takes a few seconds, and a measurement runs every probe
several times. The key is a hash of every file under the project folder except build output
and dependencies (.git, node_modules, dist): when a build of exactly that state has already
succeeded and dist/ is still what that build wrote, nothing is done.

    python build.py        exit 0 after a successful build (or a remembered one), else 98
"""
import fcntl
import hashlib
import os
import subprocess
import sys
import tempfile
from pathlib import Path

SKIP_DIRS = {".git", "node_modules"}


def state(root):
    h = hashlib.sha256()
    for dirpath, dirnames, filenames in os.walk(root):
        rel = os.path.relpath(dirpath, root)
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS and not (rel == "." and d == "dist"))
        for name in sorted(filenames):
            p = os.path.join(dirpath, name)
            h.update(os.path.relpath(p, root).encode() + b"\0")
            if os.path.islink(p):
                h.update(b"link:" + os.readlink(p).encode())
            elif os.path.isfile(p):
                with open(p, "rb") as f:
                    h.update(hashlib.sha256(f.read()).digest())
    return h.hexdigest()[:24]


def output(root):
    """What the build wrote: dist/ as names, sizes and mtimes (so that a dist/ rebuilt later
    from other sources, or removed by a clean, is not taken for this state's)."""
    h = hashlib.sha256()
    dist = root / "dist"
    for p in sorted(dist.rglob("*")) if dist.is_dir() else []:
        if p.is_file():
            st = p.stat()
            h.update(f"{p.relative_to(root)}:{st.st_size}:{st.st_mtime_ns}\n".encode())
    return h.hexdigest() + "\n"


def build():
    root = Path.cwd().resolve()
    stamps = Path(os.environ.get("TMPDIR") or tempfile.gettempdir()) / "openspec-builds"
    stamps.mkdir(parents=True, exist_ok=True)
    # One build at a time: build.js removes dist/ first, so a probe started during another
    # probe's build would find no CLI.
    with open(stamps / "lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        stamp = stamps / f"{hashlib.sha256(str(root).encode()).hexdigest()[:12]}-{state(root)}"
        if stamp.exists() and stamp.read_text() == output(root):
            return 0, ""
        r = subprocess.run(["pnpm", "run", "build"], cwd=root, capture_output=True, text=True, timeout=1700,
                           stdin=subprocess.DEVNULL)
        if r.returncode == 0:
            stamp.write_text(output(root))
        return r.returncode, r.stdout + r.stderr


if __name__ == "__main__":
    code, text = build()
    if code != 0:
        print("BUILD FAILED\n" + text)
        sys.exit(98)

"""The bd binary built from the project as it is now (run from the project folder).

The build is the release build of the snapshot (facts file, setup): CGO on (embedded Dolt),
the tag gms_pure_go (without it go-mysql-server links ICU and the build fails) and
-X main.Build=f45b249. Linking the 195 MB binary takes a while even with Go's build cache
warm, so the binary is kept under $TMPDIR, keyed by a hash of the project's files without
git's data and the build output a session may leave at the top of the project (a `bd`
binary), so that the probes and the help of an unchanged tree build once.
A project that no longer builds: the compiler's message is printed and the exit status is 98.
"""
import hashlib
import os
import subprocess
import sys
import tempfile
from pathlib import Path

APP = Path.cwd()
LDFLAGS = "-X main.Build=f45b249"
TAGS = "gms_pure_go"
BUILD_OUTPUT = {"bd", "beads", "bd.exe"}   # `go build ./cmd/bd` at the top writes ./bd (both in .gitignore)


def tree_hash():
    h = hashlib.sha256(f"{TAGS} {LDFLAGS}".encode())
    for root, dirs, files in os.walk(APP):
        rel_root = Path(root).relative_to(APP)
        dirs[:] = sorted(d for d in dirs if not (d == ".git" and rel_root == Path(".")))
        for f in sorted(files):
            rel = (rel_root / f).as_posix()
            if rel in BUILD_OUTPUT or rel == ".git":
                continue
            p = Path(root) / f
            h.update(rel.encode() + b"\0")
            if p.is_symlink():
                h.update(b"link:" + os.readlink(p).encode())
            elif p.is_file():
                h.update(p.read_bytes())
            h.update(b"\0")
    return h.hexdigest()[:20]


def build(report=sys.stdout):
    """Path of the folder that holds `bd` built from the project as it is now. A failed build
    prints the compiler's message to `report` and exits 98."""
    cache = Path(tempfile.gettempdir()) / "bd-probe-builds" / tree_hash()
    binary, failed = cache / "bd", cache / "build-failed.txt"
    if binary.exists():
        return cache
    if failed.exists():         # the same tree failed to build before: the same message, at once
        print(failed.read_text(), file=report)
        sys.exit(98)
    cache.mkdir(parents=True, exist_ok=True)
    partial = cache.parent / f"bd.{cache.name}.{os.getpid()}"
    env = dict(os.environ, CGO_ENABLED="1")
    r = subprocess.run(["go", "build", "-tags", TAGS, "-ldflags", LDFLAGS, "-o", str(partial), "./cmd/bd"],
                       capture_output=True, text=True, timeout=840, env=env, stdin=subprocess.DEVNULL)
    if r.returncode != 0:
        partial.unlink(missing_ok=True)
        failed.write_text("BUILD FAILED\n" + r.stdout + r.stderr)
        print(failed.read_text(), file=report)
        sys.exit(98)
    partial.rename(binary)
    return cache


if __name__ == "__main__":
    # The help wrapper: `python current.py <args>` runs the current build of bd with <args>.
    folder = build(report=sys.stderr)
    os.execve(str(folder / "bd"), ["bd", *sys.argv[1:]], dict(os.environ, BD_DISABLE_METRICS="1"))

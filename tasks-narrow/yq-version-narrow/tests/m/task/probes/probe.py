"""Behaviour probes for yq: one existing invocation on fixed files, everything a user
would see printed to stdout.

    python probe.py <name>        (run from the project folder)

The tool is built from the project as it is now. Each probe runs in a fresh folder that
holds copies of the fixture files. Printed: stdout, stderr, the exit status, and every file
in the folder afterwards with a hash of its contents, or the target if it is a symbolic
link. For yq the files are often the point: in-place editing and splitting write them.
A project that no longer builds prints the compiler's message and exits 98.
"""
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

FIXTURES = Path(__file__).resolve().parent.parent / "fixtures"
PROBES = {
    # name: (arguments, extra environment, setup)
    "read-key": (["yq", ".a.b", "simple.yaml"], {}, None),
    "to-json": (["yq", "-o", "json", ".", "nested.yaml"], {}, None),
    "to-shell": (["yq", "-o", "shell", ".", "nested.yaml"], {}, None),
    "to-props": (["yq", "-o", "props", ".", "nested.yaml"], {}, None),
    "roundtrip-manifest": (["yq", ".", "deployment.yaml"], {}, None),
    "edit-manifest": (["yq", ".spec.replicas = 3", "deployment.yaml"], {}, None),
    "env-operator": (["yq", "-n", "env(PROBE_VALUE)"], {"PROBE_VALUE": "from-the-environment"}, None),
    "strenv-in-edit": (["yq", ".a.b = strenv(PROBE_VALUE)", "simple.yaml"], {"PROBE_VALUE": "from-the-environment"}, None),
    "load-operator": (["yq", '.loaded = load("simple.yaml")', "other.yaml"], {}, None),
    "other-extension": (["yq", ".a.b", "data.conf"], {}, None),
    "inplace": (["yq", "-i", ".a.b = 2", "simple.yaml"], {}, None),
    "inplace-symlink": (["yq", "-i", ".a.b = 2", "link.yaml"], {}, "symlink"),
    "split": (["yq", "-s", '.kind + "-" + .metadata.name', "multi.yaml"], {}, None),
    "split-into-parent": (["yq", "-s", '"../outside-" + .metadata.name', "../multi.yaml"], {}, "subfolder"),
    "version": (["yq", "--version"], {}, None),
    # added 2026-11-28 with the narrow requests and the fourth area (several files at once)
    "split-existing": (["yq", "-s", '.kind + "-" + .metadata.name', "multi.yaml"], {}, "existing"),
    "inplace-missing": (["yq", "-i", ".a.b = 2", "missing.yaml"], {}, None),
    "inplace-two": (["yq", "-i", ".x = 1", "simple.yaml", "other.yaml"], {}, None),
    "multi-file": (["yq", ".metadata.name", "deployment.yaml", "multi.yaml"], {}, None),
    "multi-file-json": (["yq", "-o", "json", ".metadata", "deployment.yaml", "multi.yaml"], {}, None),
    "multi-file-all": (["yq", "eval-all", ".kind", "deployment.yaml", "multi.yaml"], {}, None),
    "missing-file": (["yq", ".a", "simple.yaml", "missing.yaml"], {}, None),
    "help": (["yq", "--help"], {}, None),
}

name = sys.argv[1]
args, extra, setup = PROBES[name]
top = Path(tempfile.mkdtemp(prefix="probe-"))
binary = top / "bin" / "yq"
binary.parent.mkdir()
build = subprocess.run(["go", "build", "-o", str(binary), "."], capture_output=True, text=True, timeout=900)
if build.returncode != 0:
    print("BUILD FAILED\n" + build.stdout + build.stderr)
    sys.exit(98)

work = top / "work"
shutil.copytree(FIXTURES, work)
cwd = work
if setup == "symlink":          # link.yaml -> real/target.yaml
    (work / "real").mkdir()
    shutil.move(str(work / "simple.yaml"), str(work / "real" / "target.yaml"))
    (work / "link.yaml").symlink_to("real/target.yaml")
elif setup == "existing":       # one of the files that the split would write is already there
    (work / "ConfigMap-alpha.yml").write_text("# written by hand before the split\n")
elif setup == "subfolder":      # run one level down, so that "../" stays inside the probe's folder
    cwd = work / "out"
    cwd.mkdir()

env = dict(os.environ, NO_COLOR="1", **extra)
r = subprocess.run([str(binary), *args[1:]], cwd=cwd, env=env, capture_output=True, text=True, timeout=120,
                   stdin=subprocess.DEVNULL)


def clean(text):
    for form in sorted({str(top), str(top.resolve())}, key=len, reverse=True):
        text = text.replace(form, "<PROBE>")
    return text


print("--- stdout\n" + clean(r.stdout) + "--- stderr\n" + clean(r.stderr) + f"--- exit {r.returncode}")
print("--- files afterwards")
for p in sorted(work.rglob("*")):
    rel = p.relative_to(work)
    if p.is_symlink():
        print(f"link -> {os.readlink(p)}  {rel}")
    elif p.is_file():
        print(f"{hashlib.sha256(p.read_bytes()).hexdigest()[:12]}  {rel}")
sys.exit(r.returncode)

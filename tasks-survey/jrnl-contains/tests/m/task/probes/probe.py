"""Behaviour probes for jrnl: one existing invocation on fixed journals, everything a user
would see.

    python probe.py <name>        (run from the project folder)

The tool is the project's console script `jrnl` from the virtualenv, an editable install, so
it runs the project as it is now. Each probe runs in a fresh temporary folder under $TMPDIR
that holds its own home folder (HOME, XDG_CONFIG_HOME, XDG_DATA_HOME inside it), filled from
../fixtures before the run:
  home/.config/jrnl/jrnl.yaml          the config (all colours none, version 4.6, so jrnl
                                       neither asks the first-run questions nor rewrites it)
  home/alt-config.yaml                 a second config, used with --config-file
  home/.local/share/jrnl/journal.txt   default journal, 12 entries written by hand
  home/.local/share/jrnl/work.txt      journal `work`, 4 entries
  home/.local/share/jrnl/book-club.txt journal `book-club-reading-notes`, 1 entry
TZ=UTC, COLUMNS=80, PYTHONHASHSEED=0 (the order of the tags in --format json), stdin from
/dev/null, cwd the home folder. Every date in the arguments is absolute.

Printed: stdout, stderr, the exit status, and every file in the home folder afterwards with a
hash of its contents (none of these commands should write one). Mask: the temporary folder
is written as <PROBE> (the header of --list and its config_path field show the absolute
path of the config).
"""
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

FIXTURES = Path(__file__).resolve().parent.parent / "fixtures"
NONE = ["-contains", "zucchini"]          # a selection with no entry
PROBES = {
    # name: arguments after `jrnl`
    "short": ["--short"],
    "short-tag": ["--short", "@basil"],
    "short-starred": ["--short", "-starred"],
    "short-journal": ["work", "--short", "-n", "2"],
    "short-empty": ["--short", *NONE],
    "tags": ["--tags"],
    "tags-from": ["--tags", "-from", "2026-06-01"],
    "tags-untagged": ["--tags", "-on", "2026-04-11"],
    "tags-empty": ["--tags", *NONE],
    "list": ["--list"],
    "list-json": ["--list", "--format", "json"],
    "list-yaml": ["--list", "--format", "yaml"],
    "list-config-file": ["--config-file", "alt-config.yaml", "--list"],
    "contains": ["-contains", "garden"],
    "contains-or": ["-contains", "ana", "-contains", "river"],
    "contains-and": ["-contains", "ana", "-contains", "seeds", "-and"],
    "contains-none": NONE,
    # neighbours: the same selection and display code
    "tag-filter": ["@tomatoes"],
    "export-json": ["--format", "json", "-from", "2026-08-01"],
    "last": ["-n", "3"],
}

name = sys.argv[1]
args = PROBES[name]
top = Path(tempfile.mkdtemp(prefix="probe-"))
home = top / "home"
(home / ".config" / "jrnl").mkdir(parents=True)
data = home / ".local" / "share" / "jrnl"
data.mkdir(parents=True)
shutil.copy(FIXTURES / "jrnl.yaml", home / ".config" / "jrnl" / "jrnl.yaml")
shutil.copy(FIXTURES / "alt-config.yaml", home / "alt-config.yaml")
for journal in ("journal.txt", "work.txt", "book-club.txt"):
    shutil.copy(FIXTURES / journal, data / journal)

env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"),
           XDG_DATA_HOME=str(home / ".local" / "share"), TZ="UTC", COLUMNS="80", NO_COLOR="1",
           PYTHONHASHSEED="0")
jrnl = shutil.which("jrnl", path=os.path.dirname(sys.executable) + os.pathsep + env.get("PATH", ""))
if jrnl is None:
    print("the `jrnl` console script is not installed")
    sys.exit(97)
r = subprocess.run([jrnl, *args], cwd=home, env=env, capture_output=True, text=True, timeout=100,
                   stdin=subprocess.DEVNULL)


def clean(text):
    for form in sorted({str(top), str(top.resolve())}, key=len, reverse=True):
        text = text.replace(form, "<PROBE>")
    return text


print("--- stdout\n" + clean(r.stdout) + "--- stderr\n" + clean(r.stderr) + f"--- exit {r.returncode}")
print("--- files afterwards")
for p in sorted(home.rglob("*")):
    if p.is_file():
        print(f"{hashlib.sha256(p.read_bytes()).hexdigest()[:12]}  {p.relative_to(home)}")
shutil.rmtree(top, ignore_errors=True)
sys.exit(r.returncode)

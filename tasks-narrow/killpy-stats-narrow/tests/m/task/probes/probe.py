"""Behaviour probes for killpy: one existing invocation on a fixed folder tree, everything a
user would see.

    python probe.py <name>        (run from the project folder)

The tool is the project's console script `killpy` from the virtualenv, an editable install, so
it runs the project as it is now. Each probe runs in a fresh temporary folder (under $TMPDIR)
that holds an empty home folder (h/) and the scanned tree (fx/), built from nothing by
../fixtures/fixture.sh: nine project folders with 32 items killpy reports (10 virtual
environments, 2 .tox folders, caches, build artifacts; sparse files, fixed sizes and mtimes,
three git repositories with fixed commit dates). The `empty` probes scan an empty fx/ instead.
killpy runs with cwd fx/, HOME=h/ (some detectors scan folders under HOME whatever --path is,
and the variables that point them elsewhere are removed), TZ=UTC, COLUMNS=200 (rich sizes its
tables to it), LC_ALL=C.UTF-8, PYTHONHASHSEED=0, NO_COLOR=1, KILLPY_NO_HINT=1, stdin from
/dev/null. No probe uses --older-than (it filters against today).

Printed: stdout, stderr and the exit status; for the delete probes also the state afterwards:
every file under the home folder with a hash of its contents, and the scanned tree as a count
of files and a hash of the sorted list of (path, size) (the tree holds 4.7 GB of sparse files,
so contents are not hashed: a deletion shows, a rewrite of a file's contents would not).

Masks: the temporary folder is written as <PROBE>. list-stream: the NDJSON lines are sorted
(killpy prints each detector's items in os.walk order, which is the filesystem's directory
order and may differ on another filesystem; every other probe's order is a sort on size, date,
name or score, without ties in this fixture). In the doctor probes the age of each of the
12 environments in days (`Age (days)` column, "Not modified in N days"), counted from today, is
written as NNNN: the probe computes each environment's age from the mtime the fixture sets, as
killpy does, just before and just after the run, and replaces only those numbers in that
environment's row (tables) or that exact phrase (JSON). Every age has 4 digits from 2026-10-14
to 2047-07, so table widths do not move.
"""
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

FIXTURE = Path(__file__).resolve().parent.parent / "fixtures" / "fixture.sh"
FX = "{fx}"     # replaced by the scanned folder
PROBES = {
    # name: (arguments after `killpy`, tree: full or empty)
    "list": (["list", "--path", FX], "full"),
    "list-date": (["list", "--path", FX, "--sort", "date", "-r"], "full"),
    "list-filter": (["list", "--path", FX, "--type", "venv", "--type", "tox", "--min-size", "100MB",
                     "--sort", "name"], "full"),
    "list-json": (["list", "--path", FX, "--type", "artifacts", "--json", "-q"], "full"),
    "list-stream": (["list", "--path", FX, "--json-stream", "-q"], "full"),
    "list-empty": (["list", "--path", FX], "empty"),
    "find": (["find", "requests", "--path", FX], "full"),
    "find-range": (["find", "numpy>=1.24,<2.0", "--path", FX], "full"),
    "find-json": (["find", "requests>=2.30", "--path", FX, "--json"], "full"),
    "find-none": (["find", "tensorflow", "--path", FX], "full"),
    "stats": (["stats", "--path", FX], "full"),
    "stats-min": (["stats", "--path", FX, "--min-size", "1MB"], "full"),
    "stats-json": (["stats", "--path", FX, "--json"], "full"),
    "stats-history": (["stats", "--history"], "full"),
    "dryrun": (["delete", "--path", FX, "--dry-run"], "full"),
    "dryrun-type": (["delete", "--path", FX, "--dry-run", "--type", "artifacts"], "full"),
    "dryrun-size": (["delete", "--path", FX, "--dry-run", "--type", "venv", "--min-size", "500MB"], "full"),
    "dryrun-empty": (["delete", "--path", FX, "--dry-run"], "empty"),
    # neighbours: delete without --dry-run or --yes (the confirmation prompt reads end of file
    # and aborts, nothing is deleted); doctor (same scan, ages masked)
    "delete-confirm": (["delete", "--path", FX, "--type", "artifacts"], "full"),
    "doctor": (["doctor", "--path", FX, "--all"], "full"),
    "doctor-json": (["doctor", "--path", FX, "--json", "--min-size", "500MB"], "full"),
}
# The mtimes (UTC) that fixture.sh gives the 12 environments doctor reports.
ENV_MTIMES = {
    "webapp/.venv": "2023-11-20T09:15:00", "api-server/venv": "2023-05-02T16:20:00",
    "api-server/.tox": "2023-04-28T11:00:00", "ml-pipeline/.venv": "2024-01-18T14:30:00",
    "scratch/env-old": "2021-03-09T20:00:00", "scratch/.venv": "2023-08-14T07:45:00",
    "archive/2021-experiments/.venv": "2021-06-30T23:59:00", "cli-tool/.venv": "2023-12-05T10:10:00",
    "cli-tool/.tox": "2023-12-04T15:00:00", "notebooks/.venv": "2023-02-17T12:00:00",
    "docs-site/.venv": "2022-10-11T18:00:00", "legacy-django/.venv": "2020-02-14T11:11:00",
}
# Variables that point killpy's global detectors (poetry, pyenv, pipx, pipenv, hatch, uv, pip
# caches) away from HOME, or change its output (colour, CI hint switch).
DROP = re.compile(r"^(XDG_.*|POETRY_.*|PYENV_ROOT|PIPX_.*|WORKON_HOME|HATCH_.*|PIP_CACHE_DIR|UV_CACHE_DIR"
                  r"|UV_TOOL_DIR|UV_PYTHON_INSTALL_DIR|CONDA_.*|CI|FORCE_COLOR|CLICOLOR.*|LINES)$")

name = sys.argv[1]
args, tree = PROBES[name]
top = Path(tempfile.mkdtemp(prefix="k"))
home = top / "h"
home.mkdir()
fx = top / "fx"
if tree == "full":
    b = subprocess.run(["bash", str(FIXTURE), str(fx)], capture_output=True, text=True, timeout=300,
                       stdin=subprocess.DEVNULL)
    if b.returncode != 0:
        print("FIXTURE FAILED\n" + b.stdout + b.stderr)
        sys.exit(99)
else:
    fx.mkdir()

env = {k: v for k, v in os.environ.items() if not DROP.match(k)}
env.update(HOME=str(home), TZ="UTC", COLUMNS="200", LC_ALL="C.UTF-8", PYTHONHASHSEED="0",
           NO_COLOR="1", TERM="dumb", KILLPY_NO_HINT="1", PYTHONDONTWRITEBYTECODE="1")
killpy = shutil.which("killpy", path=os.path.dirname(sys.executable) + os.pathsep + env.get("PATH", ""))
if killpy is None:
    print("the `killpy` console script is not installed")
    sys.exit(97)


def ages():
    now = datetime.now(timezone.utc)
    return {f"{fx}/{rel}": (now - datetime.fromisoformat(m).replace(tzinfo=timezone.utc)).days
            for rel, m in ENV_MTIMES.items()}


# The ages before and after the run: one of the two is what the run printed, even if the run
# crosses the time of day of an mtime.
before = ages()
r = subprocess.run([killpy, *[str(fx) if a == FX else a for a in args]], cwd=fx, env=env,
                   capture_output=True, text=True, timeout=100, stdin=subprocess.DEVNULL)
after = ages()


def mask_ages(text):
    if text.lstrip().startswith("{"):        # doctor --json: the reasons of each suggestion
        for n in sorted({*before.values(), *after.values()}, reverse=True):
            text = text.replace(f"Not modified in {n} days", "Not modified in NNNN days")
        return text
    out = []
    for line in text.split("\n"):            # tables: only in the row of that environment
        for p in before:
            if f"\u2502 {p} " in line:
                for n in {before[p], after[p]}:
                    line = line.replace(f" {n} \u2502", " NNNN \u2502", 1)
                    line = line.replace(f"Not modified in {n} days", "Not modified in NNNN days")
        out.append(line)
    return "\n".join(out)


def clean(text):
    if name.startswith("doctor"):
        text = mask_ages(text)
    if name == "list-stream":               # NDJSON in the filesystem walk order: lines sorted
        text = "".join(sorted(text.splitlines(keepends=True)))
    for form in sorted({str(top), str(top.resolve())}, key=len, reverse=True):
        text = text.replace(form, "<PROBE>")
    return text


report = "--- stdout\n" + clean(r.stdout) + "--- stderr\n" + clean(r.stderr) + f"--- exit {r.returncode}"
if name.startswith(("dryrun", "delete")):
    files = sorted(p for p in home.rglob("*") if p.is_file())
    report += "\n--- home folder afterwards" + ("" if files else "\n(empty)")
    for p in files:
        report += f"\n{p.relative_to(home)}  {hashlib.sha256(p.read_bytes()).hexdigest()[:16]}"
    entries = sorted(f"{p.relative_to(fx)} {p.lstat().st_size if p.is_file() else '-'}" for p in fx.rglob("*"))
    digest = hashlib.sha256("\n".join(entries).encode()).hexdigest()[:16]
    report += (f"\n--- scanned tree afterwards: {sum(1 for e in entries if not e.endswith(' -'))} files, "
               f"{sum(1 for e in entries if e.endswith(' -'))} folders, (path, size) hash {digest}")
print(report)
shutil.rmtree(top, ignore_errors=True)
sys.exit(r.returncode)

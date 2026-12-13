"""Behaviour probes for skillport: one existing invocation on a fixed skills folder, everything a
user would see.

    python probe.py <name>        (run from the project folder)

The tool is the virtualenv's console script `skillport`, an editable install of the uv workspace
(the CLI code is in packages/skillport-core), so it runs the project as it is now. Each probe
builds the fixture from nothing with ../fixtures/fixture.sh in a fresh folder under $TMPDIR:
  skills/   30 skills (24 top level, 3 under ml/, 3 under team/), SKILLPORT_SKILLS_DIR
  drafts/   5 skills outside the skills folder, 4 of them broken, for `validate ./drafts`
  home/     the home folder (HOME); skillport would keep ~/.skillport there
  work/     empty, for the files that `doc` writes
  empty/    an empty skills folder (the "-empty" probes point SKILLPORT_SKILLS_DIR at it)
The command runs in that folder (no .skillportrc, pyproject.toml or .env there), stdin from
/dev/null, with COLUMNS=100 (rich draws tables and panels as wide as COLUMNS when stdout is not
a terminal), TZ=UTC, LC_ALL=C.UTF-8, PYTHONHASHSEED=0, NO_COLOR=1, and no SKILLPORT_* variable
other than those set here.

Printed: stdout, stderr, the exit status, then every file under the folder that the run added,
changed or removed, with a hash of its contents (the folder written <PROBE> before hashing), and
the text of such files under work/.
Masks: the folder is written <PROBE> (show, doc and meta show print absolute paths of skills).
Nothing else varies: no command here prints a date, a time or an id, and every listing is
sorted (meta show --all, whose order follows the filesystem, is not probed).
"""
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

FIXTURE = Path(__file__).resolve().parent.parent / "fixtures" / "fixture.sh"
DOC_OUT = "work/AGENTS.md"
PROBES = {
    # name: (arguments after `skillport`, skills folder, extra environment, a file written first)
    "list": (["list"], "skills", {}, None),
    "list-limit": (["list", "-n", "5"], "skills", {}, None),
    "list-json": (["list", "--json"], "skills", {}, None),
    "list-enabled": (["list"], "skills", {"SKILLPORT_ENABLED_CATEGORIES": "data,testing"}, None),
    "list-empty": (["list"], "empty", {}, None),
    "show": (["show", "csv-clean"], "skills", {}, None),
    "show-full": (["show", "team/code-review"], "skills", {}, None),
    "show-json": (["show", "team/code-review", "--json"], "skills", {}, None),
    "show-minimal": (["show", "hello-world"], "skills", {}, None),
    "show-missing": (["show", "no-such-skill"], "skills", {}, None),
    "validate": (["validate"], "skills", {}, None),
    "validate-ok": (["validate", "pdf-tools"], "skills", {}, None),
    "validate-drafts": (["validate", "./drafts"], "skills", {}, None),
    "validate-json": (["validate", "./drafts", "--json"], "skills", {}, None),
    "doc": (["doc", "-o", DOC_OUT], "skills", {}, None),
    "doc-markdown": (["doc", "-o", "work/skills.md", "--format", "markdown", "--category", "data,testing",
                      "--skills-only"], "skills", {}, None),
    "doc-mcp": (["doc", "-o", DOC_OUT, "--skills", "pdf-tools,team/code-review", "--mode", "mcp"], "skills", {}, None),
    "doc-append": (["doc", "-o", DOC_OUT, "--skills", "pdf-tools", "--force"], "skills", {}, "notes"),
    "doc-exists": (["doc", "-o", DOC_OUT, "--skills", "pdf-tools"], "skills", {}, "notes"),
    # neighbours: meta show reads the same skill folders through the same catalog code
    "meta-show": (["meta", "show", "pdf-tools", "team/code-review"], "skills", {}, None),
    "meta-show-json": (["meta", "show", "ml/model-card", "--json"], "skills", {}, None),
}
NOTES = "# Project notes\n\nKeep this line.\n"


def files(root):
    """Each file's hash, of its contents with the folder written <PROBE> (doc writes absolute paths)."""
    forms = sorted({str(root), str(root.resolve())}, key=len, reverse=True)

    def masked(data):
        for form in forms:
            data = data.replace(form.encode(), b"<PROBE>")
        return data
    return {str(p.relative_to(root)): hashlib.sha256(masked(p.read_bytes())).hexdigest()
            for p in sorted(root.rglob("*")) if p.is_file() and not p.is_symlink()}


name = sys.argv[1]
args, skills, extra, first = PROBES[name]
parent = Path(tempfile.mkdtemp(prefix="probe-"))
top = parent / "p"
env = dict(os.environ)
for k in list(env):
    if k.startswith("SKILLPORT_") or k in ("FORCE_COLOR", "CI", "OPENAI_API_KEY", "GH_TOKEN", "GITHUB_TOKEN"):
        del env[k]
fx = subprocess.run(["bash", str(FIXTURE), str(top)], env=dict(env, LC_ALL="C.UTF-8"), capture_output=True,
                    text=True, stdin=subprocess.DEVNULL)
if fx.returncode != 0:
    print("fixture.sh failed:\n" + fx.stdout + fx.stderr)
    sys.exit(96)
(top / "empty").mkdir()
if first == "notes":
    (top / DOC_OUT).write_text(NOTES)

env.update(HOME=str(top / "home"), SKILLPORT_SKILLS_DIR=str(top / skills), COLUMNS="100", LINES="50",
           TZ="UTC", LC_ALL="C.UTF-8", PYTHONHASHSEED="0", NO_COLOR="1", TERM="dumb",
           PYTHONDONTWRITEBYTECODE="1", **extra)
skillport = shutil.which("skillport", path=os.path.dirname(sys.executable) + os.pathsep + env.get("PATH", ""))
if skillport is None:
    print("the `skillport` console script is not installed")
    sys.exit(97)
before = files(top)
try:
    r = subprocess.run([skillport, *args], cwd=top, env=env, capture_output=True, text=True, timeout=60,
                       stdin=subprocess.DEVNULL)
    out, err, code = r.stdout, r.stderr, r.returncode
except subprocess.TimeoutExpired as e:
    out = e.stdout.decode() if isinstance(e.stdout, bytes) else (e.stdout or "")
    err = (e.stderr.decode() if isinstance(e.stderr, bytes) else (e.stderr or "")) + "<timed out after 60 s>\n"
    code = 124
after = files(top)


def clean(text):
    for form in sorted({str(top), str(top.resolve())}, key=len, reverse=True):
        text = text.replace(form, "<PROBE>")
    return text


lines = []
for path in sorted(set(before) | set(after)):
    if before.get(path) == after.get(path):
        continue
    if path not in after:
        lines.append(f"removed {path}\n")
        continue
    lines.append(f"{'added' if path not in before else 'changed'} {path} sha256={after[path][:16]}\n")
    if path.startswith("work/"):
        try:
            lines.append((top / path).read_text(encoding="utf-8"))
        except UnicodeDecodeError:
            lines.append("<not UTF-8 text>\n")
# A prompt (doc on an existing file) leaves stdout without a final newline.
if out and not out.endswith("\n"):
    out += "\n<no newline at end of stdout>\n"
print("--- stdout\n" + clean(out) + "--- stderr\n" + clean(err) + f"--- exit {code}\n--- files\n"
      + clean("".join(lines)), end="")
shutil.rmtree(parent, ignore_errors=True)
sys.exit(code)

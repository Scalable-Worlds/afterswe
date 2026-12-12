"""Behaviour probes for changesets: one existing invocation on a fixed workspace,
everything a user would see printed to stdout.

    python probe.py <name>        (run from the project folder)

The tool is built from the project as it is now (see build.py) and started as
`node packages/cli/bin.js`. Each probe runs in a fresh git repository that holds a small
pnpm workspace: @fx/core 1.2.0, @fx/web 0.4.1 (which depends on core) and a private
@fx/docs, with two changesets waiting (a minor one for core, a patch for web), committed
by one author at a fixed date. Standard input is empty.

Printed: stdout, stderr, the exit status, the files that differ from the fixture
afterwards (with a hash, or "removed"), and the git tags. Cursor codes are dropped, other
colour codes shown as <ESC>; the lines of a JavaScript stack trace are left out; the
random name of a newly written changeset is replaced by a fixed word.
A project that no longer builds prints the compiler's message and exits 98.
"""
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build import build  # noqa: E402

FILES = {
    "package.json": '{"name": "fixture", "version": "1.0.0", "private": true}\n',
    "pnpm-workspace.yaml": 'packages:\n  - "packages/*"\n',
    "packages/core/package.json": '{"name": "@fx/core", "version": "1.2.0"}\n',
    "packages/web/package.json": '{"name": "@fx/web", "version": "0.4.1", "dependencies": {"@fx/core": "^1.2.0"}}\n',
    "packages/docs/package.json": '{"name": "@fx/docs", "version": "0.1.0", "private": true}\n',
    ".changeset/config.json": json.dumps({
        "changelog": "@changesets/changelog-git", "commit": False, "fixed": [], "linked": [], "access": "restricted",
        "baseBranch": "main", "updateInternalDependencies": "patch", "ignore": []}, indent=2) + "\n",
    ".changeset/brave-lions-walk.md": '---\n"@fx/core": minor\n---\n\nAdd a retry option to the client.\n',
    ".changeset/calm-owls-sing.md": '---\n"@fx/web": patch\n---\n\nFix the sidebar on small screens.\n',
}
PROBES = {
    # name: (arguments, setup)
    "status": (["status"], None),
    "status-verbose": (["status", "--verbose"], None),
    "status-output": (["status", "--output", "status.json"], None),
    "status-since": (["status", "--since", "main"], None),
    "status-since-unknown": (["status", "--since", "no-such-branch"], None),
    "status-nothing": (["status"], "no-changesets"),
    "status-pre": (["status", "--verbose"], "pre"),
    "version": (["version"], None),
    "version-ignore": (["version", "--ignore", "@fx/web"], None),
    "version-nothing": (["version"], "no-changesets"),
    "version-pre": (["version"], "pre"),
    "pre-enter": (["pre", "enter", "beta"], None),
    "pre-enter-twice": (["pre", "enter", "rc"], "pre"),
    "pre-exit": (["pre", "exit"], "pre"),
    "pre-exit-outside": (["pre", "exit"], None),
    "add-empty": (["add", "--empty"], None),
    "init-again": (["init"], None),
    "init": (["init"], "no-setup"),
    "git-tag": (["git-tag"], None),
    "unknown-command": (["frobnicate"], None),
}

name = sys.argv[1]
args, setup = PROBES[name]
project = Path.cwd().resolve()
code, text = build()
if code != 0:
    print("BUILD FAILED\n" + text)
    sys.exit(98)

top = Path(tempfile.mkdtemp(prefix="probe-")).resolve()
repo, home = top / "repo", top / "home"
home.mkdir()
files = dict(FILES)
if setup == "no-changesets":
    files = {k: v for k, v in files.items() if not k.endswith(".md")}
if setup == "no-setup":
    files = {k: v for k, v in files.items() if not k.startswith(".changeset/")}
if setup == "pre":
    files[".changeset/pre.json"] = json.dumps({"mode": "pre", "tag": "beta", "initialVersions": {
        "@fx/core": "1.2.0", "@fx/web": "0.4.1", "@fx/docs": "0.1.0"}, "changesets": []}, indent=2) + "\n"
for rel, content in files.items():
    (repo / rel).parent.mkdir(parents=True, exist_ok=True)
    (repo / rel).write_text(content)

env = {k: v for k, v in os.environ.items() if not k.startswith(("GIT_", "GITHUB_", "CI", "FORCE_COLOR", "npm_", "NPM_"))}
when = "2026-01-10T10:00:00+00:00"
env.update(HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"), NO_COLOR="1",
           GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_SYSTEM=os.devnull,
           GIT_AUTHOR_NAME="Dana Example", GIT_AUTHOR_EMAIL="dana@example.com",
           GIT_COMMITTER_NAME="Dana Example", GIT_COMMITTER_EMAIL="dana@example.com",
           GIT_AUTHOR_DATE=when, GIT_COMMITTER_DATE=when)
for cmd in (["git", "init", "-q", "-b", "main", "."], ["git", "add", "-A"], ["git", "commit", "-q", "-m", "fixture"]):
    subprocess.run(cmd, cwd=repo, env=env, check=True, capture_output=True)

r = subprocess.run(["node", str(project / "packages" / "cli" / "bin.js"), *args], cwd=repo, env=env,
                   capture_output=True, text=True, timeout=180, stdin=subprocess.DEVNULL)


def clean(text):
    text = text.replace(str(top), "<PROBE>").replace(str(project), "<PROJECT>")
    # A spinner draws a frame every 80 ms while a command waits (a spinner character, the
    # message, then "go to column 1, erase"). How many frames are drawn depends on how busy the
    # machine is, so they are dropped; the line that the command prints when it is done stays.
    text = re.sub(r"[\u25d2\u25d0\u25d3\u25d1]  [^\x1b\n]*\x1b\[1G\x1b\[J", "", text)
    text = re.sub(r"\x1b\[\?25[lh]", "", text).replace("\x1b", "<ESC>")
    text = re.sub(r"\.changeset/(?!brave-lions-walk|calm-owls-sing|README)[a-z]+-[a-z]+-[a-z]+\.md", ".changeset/<new>.md", text)
    keep = [line.rstrip() for line in text.splitlines()
            if not re.match(r"^\s+at ", line) and not re.match(r"^(file://|node:|Node\.js v)", line)]
    return "\n".join(keep) + ("\n" if keep else "")


print("--- stdout\n" + clean(r.stdout) + "--- stderr\n" + clean(r.stderr) + f"--- exit {r.returncode}")
print("--- files that differ afterwards")
now = {str(p.relative_to(repo)): p for p in repo.rglob("*") if p.is_file() and ".git/" not in str(p.relative_to(repo)) + "/"
       and not str(p.relative_to(repo)).startswith(".git/")}
rows = []
for rel in sorted(set(files) | set(now)):
    label = clean(rel).strip()
    if rel not in now:
        rows.append(f"removed       {label}")
    elif rel not in files or now[rel].read_text(errors="replace") != files[rel]:
        body = now[rel].read_bytes()
        rows.append(f"{hashlib.sha256(body).hexdigest()[:12]}  {label}")
print("\n".join(sorted(rows, key=lambda x: x.split(None, 1)[1])))
tags = subprocess.run(["git", "tag"], cwd=repo, env=env, capture_output=True, text=True).stdout.split()
print("--- git tags\n" + "\n".join(sorted(tags)))
sys.exit(r.returncode)

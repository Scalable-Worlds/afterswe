#!/usr/bin/env bash
# Builds the worktrunk (wt v0.74.0) fixture for `wt list`, `wt config show`,
# `wt hook show` and `wt step prune --dry-run`.
# Usage: fixture.sh /abs/folder   (folder must not exist or be empty)
# Build it at the same absolute path every time (the docs use /app/fx):
# worktree paths, config paths and the project identifier are absolute and
# appear in the outputs.
# Creates:
#   <folder>/home        HOME (fixed .gitconfig, wt user config, approvals)
#   <folder>/origin.git  a local bare repository used as remote "origin"
#                        (plain path, no network)
#   <folder>/repo        the main worktree (branch main), with .config/wt.toml
#   <folder>/repo.<x>    linked worktrees, named by wt's default template
#   <folder>/env.sh      source it before running wt (cd's into repo)
# Every commit has a fixed author, committer and date (2029, +0000), so all
# hashes are the same on every build. env.sh pins wt's clock with
# WORKTRUNK_TEST_EPOCH=1893456000 (2030-01-01T00:00:00Z), so ages are
# relative to that date.
#
# Worktrees and branches (13 worktrees + 3 branches without a worktree):
#   main               main worktree; in sync with origin/main
#   feature-auth       3 commits ahead, 2 behind main (diverged); pushed, in sync
#   feature-api        2 ahead of main; 1 commit not pushed (ahead of remote);
#                      staged + unstaged + untracked changes
#   fix-typo           same commit as main, clean           -> prune candidate
#   merged-login       merged into main with --no-ff         -> prune candidate
#   squashed-cache     squash-merged into main               -> prune candidate
#   stale-docs         behind main only, unstaged edit       -> kept (dirty)
#   locked-experiment  behind main only, locked              -> kept (locked)
#   hotfix-remote      1 ahead of main; origin has 1 more    (behind remote)
#   diverged-remote    1 ahead of main; local and origin each have 1 more
#   gone-dir           integrated, worktree directory deleted -> stale entry,
#                      prune candidate
#   (detached)         detached HEAD at an old main commit   -> prune candidate
#   spike              1 ahead, worktree at a non-default path (repo-spike)
#   old-release        branch only, ancestor of main         -> prune candidate
#   hotfix-1.0         branch only, at main tip, commit 6 hours before the
#                      pinned clock                          -> skipped by
#                      the default --min-age=1d
#   wip-search         branch only, 1 ahead, not merged
set -euo pipefail

F="${1:?usage: fixture.sh /absolute/folder}"
case "$F" in /*) ;; *) echo "fixture.sh: folder must be an absolute path" >&2; exit 2;; esac
if [ -e "$F" ] && [ -n "$(ls -A "$F")" ]; then
  echo "fixture.sh: $F is not empty" >&2; exit 2
fi
mkdir -p "$F/home/.config/worktrunk" "$F/repo"

cat > "$F/env.sh" <<EOS
export HOME="$F/home"
export XDG_CONFIG_HOME="$F/home/.config"
export GIT_CONFIG_NOSYSTEM=1
export WORKTRUNK_TEST_EPOCH=1893456000
export TZ=UTC
export NO_COLOR=1
export CLICOLOR=0
export COLUMNS=200
export LANG=C.UTF-8
export LC_ALL=C.UTF-8
cd "$F/repo"
EOS

cat > "$F/home/.gitconfig" <<'EOS'
[init]
	defaultBranch = main
[user]
	name = Fixture User
	email = fixture@example.org
[commit]
	gpgsign = false
[core]
	autocrlf = false
[advice]
	detachedHead = false
EOS

export HOME="$F/home" XDG_CONFIG_HOME="$F/home/.config" GIT_CONFIG_NOSYSTEM=1 \
       TZ=UTC LC_ALL=C.UTF-8
unset GIT_DIR GIT_WORK_TREE

# Fixed date for everything git stamps outside `commit` (reflogs, merges).
setdate() {
  export GIT_AUTHOR_DATE="$1 +0000" GIT_COMMITTER_DATE="$1 +0000"
}
setdate "2029-06-01 09:00:00"

ALICE=("Alice Smith" alice@example.org)
BOB=("Bob Jones" bob@example.org)
CAROL=("Carol Wu" carol@example.org)
DANA=("Dana Okafor" dana@example.org)
ERIN=("Erin Novak" erin@example.org)

# commit NAME EMAIL "YYYY-MM-DD HH:MM:SS" MESSAGE [extra git commit args]
commit() {
  local name=$1 email=$2 date=$3 msg=$4; shift 4
  setdate "$date"
  GIT_AUTHOR_NAME="$name" GIT_AUTHOR_EMAIL="$email" \
  GIT_COMMITTER_NAME="$name" GIT_COMMITTER_EMAIL="$email" \
    git commit -q -m "$msg" "$@"
}

# put FILE LINE... : write FILE with the given lines and stage it
put() {
  local f=$1; shift
  mkdir -p "$(dirname "$f")"
  printf '%s\n' "$@" > "$f"
  git add "$f"
}

# ---------------------------------------------------------------- main history
cd "$F/repo"
git init -q -b main .
put README.md "# widget" "" "A small example service."
put src/app.py "def main():" "    print('widget')"
put .config/wt.toml \
  '# Project configuration for worktrunk' \
  'pre-start = "uv sync"' \
  '' \
  '[post-start]' \
  'server = "npm run dev -- --port {{ branch | hash_port }}"' \
  'watch = "npm run watch"' \
  '' \
  '[[pre-merge]]' \
  'lint = "ruff check ."' \
  '' \
  '[[pre-merge]]' \
  'test = "pytest -q"' \
  '' \
  '[pre-remove]' \
  'stop = "pkill -f \"port {{ branch | hash_port }}\" || true"' \
  '' \
  '[aliases]' \
  'deploy = "make deploy BRANCH={{ branch }}"'
commit "${ALICE[@]}" "2029-06-01 10:00:00" "Initial commit"

put src/config.py "def load():" "    return {}"
commit "${BOB[@]}" "2029-06-15 14:30:00" "Add config loader"

put src/cli.py "import sys" "from app import main" "main()"
commit "${CAROL[@]}" "2029-07-02 09:15:00" "Add CLI entry point"
C_CLI=$(git rev-parse HEAD)

# merged-login: two commits, merged with --no-ff
git switch -q -c merged-login
put src/login.py "def login(user):" "    return user"
commit "${DANA[@]}" "2029-08-05 11:00:00" "Add login form"
put src/login.py "def login(user, password):" "    return user if password else None"
commit "${DANA[@]}" "2029-08-08 16:45:00" "Check password on login"
git switch -q main
setdate "2029-08-10 10:00:00"
GIT_AUTHOR_NAME="${ALICE[0]}" GIT_AUTHOR_EMAIL="${ALICE[1]}" \
GIT_COMMITTER_NAME="${ALICE[0]}" GIT_COMMITTER_EMAIL="${ALICE[1]}" \
  git merge -q --no-ff -m "Merge branch 'merged-login'" merged-login

put src/log.py "import logging" "log = logging.getLogger('widget')"
commit "${BOB[@]}" "2029-09-01 08:20:00" "Add logging"
C_LOG=$(git rev-parse HEAD)

# squashed-cache: two commits, then squash-merged into main
git switch -q -c squashed-cache
put src/cache.py "CACHE = {}"
commit "${ERIN[@]}" "2029-09-20 13:00:00" "Add cache dict"
put src/cache.py "CACHE = {}" "" "def get(key):" "    return CACHE.get(key)"
commit "${ERIN[@]}" "2029-09-25 17:10:00" "Add cache getter"
git switch -q main
setdate "2029-10-05 09:00:00"
git merge -q --squash squashed-cache >/dev/null  # "Squash commit -- not updating HEAD"
commit "${ALICE[@]}" "2029-10-05 09:00:00" "Add cache layer (#12)"

put README.md "# widget" "" "A small example service." "" "Run: python -m widget"
commit "${CAROL[@]}" "2029-10-20 15:00:00" "Update README"
C_README=$(git rev-parse HEAD)

put src/config.py "import tomllib" "" "def load(path):" "    with open(path, 'rb') as f:" "        return tomllib.load(f)"
commit "${BOB[@]}" "2029-11-10 10:30:00" "Fix config parsing"
C_CFG=$(git rev-parse HEAD)

put src/version.py "VERSION = '0.9.0'"
commit "${ALICE[@]}" "2029-12-01 12:00:00" "Bump version to 0.9.0"
C_09=$(git rev-parse HEAD)

put src/version.py "VERSION = '1.0.0'"
put CHANGELOG.md "## 1.0.0" "" "- First stable release"
commit "${CAROL[@]}" "2029-12-31 18:00:00" "Release 1.0.0"
C_TIP=$(git rev-parse HEAD)

# ------------------------------------------------------------------ branches
# feature-auth: from "Update README", 3 commits (diverged from main)
git branch feature-auth "$C_README"
# feature-api, hotfix-remote, diverged-remote: from "Bump version to 0.9.0"
git branch feature-api "$C_09"
git branch hotfix-remote "$C_09"
git branch diverged-remote "$C_09"
# spike, wip-search: from main tip / an older commit
git branch spike "$C_TIP"
git branch wip-search "$C_CFG"
# integrated or behind-only branches
git branch fix-typo "$C_TIP"
git branch stale-docs "$C_CLI"
git branch locked-experiment "$C_CLI"
git branch gone-dir "$C_CFG"
git branch old-release "$C_LOG"
git branch hotfix-1.0 "$C_TIP"

# ------------------------------------------------------------------ remote
git init -q --bare -b main "$F/origin.git"
git remote add origin "$F/origin.git"

# ------------------------------------------------------------------ worktrees
wt_add() {  # wt_add PATH BRANCH
  git worktree add -q "$1" "$2"
}
wt_add "$F/repo.feature-auth" feature-auth
wt_add "$F/repo.feature-api" feature-api
wt_add "$F/repo.fix-typo" fix-typo
wt_add "$F/repo.merged-login" merged-login
wt_add "$F/repo.squashed-cache" squashed-cache
wt_add "$F/repo.stale-docs" stale-docs
wt_add "$F/repo.locked-experiment" locked-experiment
wt_add "$F/repo.hotfix-remote" hotfix-remote
wt_add "$F/repo.diverged-remote" diverged-remote
wt_add "$F/repo.gone-dir" gone-dir
git worktree add -q --detach "$F/repo.detached" "$C_README"
wt_add "$F/repo-spike" spike

cd "$F/repo.feature-auth"
put src/auth.py "def check(token):" "    return bool(token)"
commit "${DANA[@]}" "2029-11-02 10:00:00" "Add token check"
put src/auth.py "import hmac" "" "def check(token, secret):" "    return hmac.compare_digest(token, secret)"
commit "${DANA[@]}" "2029-11-12 11:30:00" "Use constant-time compare"
put tests/test_auth.py "from auth import check" "" "def test_check():" "    assert check('a', 'a')"
commit "${DANA[@]}" "2029-11-20 16:00:00" "Add auth tests"

cd "$F/repo.feature-api"
put src/api.py "ROUTES = []"
commit "${ERIN[@]}" "2029-12-10 09:40:00" "Add API routes table"
put src/api.py "ROUTES = []" "" "def route(path):" "    ROUTES.append(path)"
commit "${ERIN[@]}" "2029-12-28 14:20:00" "Add route decorator"

cd "$F/repo.hotfix-remote"
put src/version.py "VERSION = '0.9.1'"
commit "${BOB[@]}" "2029-12-05 08:00:00" "Hotfix: bump to 0.9.1"

cd "$F/repo.diverged-remote"
put src/metrics.py "COUNT = 0"
commit "${CAROL[@]}" "2029-12-06 10:10:00" "Add metrics counter"

cd "$F/repo-spike"
put src/spike.py "# trying an idea"
commit "${ERIN[@]}" "2029-12-30 20:00:00" "Spike: try async loader"

# wip-search has no worktree: commit with plumbing
cd "$F/repo"
setdate "2029-12-15 12:00:00"
T=$(git rev-parse wip-search^{tree})
B=$(printf 'def search(q):\n    return []\n' | git hash-object -w --stdin)
T2=$( (git ls-tree "$T"; printf '100644 blob %s\tsearch.py\n' "$B") | git mktree)
C=$(GIT_AUTHOR_NAME="${BOB[0]}" GIT_AUTHOR_EMAIL="${BOB[1]}" \
    GIT_COMMITTER_NAME="${BOB[0]}" GIT_COMMITTER_EMAIL="${BOB[1]}" \
    git commit-tree "$T2" -p wip-search -m "WIP: search endpoint")
git update-ref refs/heads/wip-search "$C"

# ------------------------------------------------------------------ push / upstreams
setdate "2030-01-01 00:00:00"
cd "$F/repo"
git push -q -u origin main feature-auth hotfix-remote diverged-remote 2>/dev/null
# feature-api: push only its first commit, so local is 1 ahead of origin
git push -q origin feature-api~1:refs/heads/feature-api 2>/dev/null
git fetch -q origin
git branch -q --set-upstream-to=origin/feature-api feature-api
git remote set-head origin main >/dev/null

# origin gets one more commit on hotfix-remote (local is behind its remote)
# and on diverged-remote (local and remote each have one the other lacks)
remote_commit() {  # remote_commit BRANCH NAME EMAIL DATE FILE CONTENT MESSAGE
  local br=$1 name=$2 email=$3 date=$4 file=$5 content=$6 msg=$7 b t c
  setdate "$date"
  b=$(printf '%s\n' "$content" | git hash-object -w --stdin)
  # build the new tree in a temporary index
  GIT_INDEX_FILE="$F/index.tmp" git read-tree "origin/$br"
  GIT_INDEX_FILE="$F/index.tmp" git update-index --add --cacheinfo "100644,$b,$file"
  t=$(GIT_INDEX_FILE="$F/index.tmp" git write-tree)
  rm -f "$F/index.tmp"
  c=$(GIT_AUTHOR_NAME="$name" GIT_AUTHOR_EMAIL="$email" \
      GIT_COMMITTER_NAME="$name" GIT_COMMITTER_EMAIL="$email" \
      git commit-tree "$t" -p "origin/$br" -m "$msg")
  git push -q origin "$c:refs/heads/$br" 2>/dev/null
}
remote_commit hotfix-remote "${BOB[@]}" "2029-12-29 07:30:00" src/hotfix.py "PATCHED = True" "Hotfix: guard empty config"
remote_commit diverged-remote "${ALICE[@]}" "2029-12-20 13:00:00" src/metrics.py "COUNT = 1" "Start metrics at one"
setdate "2030-01-01 00:00:00"
git fetch -q origin

cd "$F/repo.diverged-remote"
put src/metrics.py "COUNT = 0" "TOTAL = 0"
commit "${CAROL[@]}" "2029-12-22 17:00:00" "Add metrics total"
cd "$F/repo"

# ------------------------------------------------------------------ worktree states
# feature-api: staged, unstaged and untracked changes
cd "$F/repo.feature-api"
printf 'def handler():\n    return 200\n' > src/handler.py && git add src/handler.py
printf 'ROUTES = []\n\ndef route(path):\n    ROUTES.append(path)\n    return path\n' > src/api.py
printf 'scratch notes\n' > notes.txt
# stale-docs: an unstaged edit
cd "$F/repo.stale-docs"
printf '# widget\n\nA small example service (draft docs).\n' > README.md
cd "$F/repo"
git worktree lock --reason "long-running experiment" "$F/repo.locked-experiment"
rm -rf "$F/repo.gone-dir"

# ------------------------------------------------------------------ wt config
# User config: several settings, user hooks, and a [projects] entry keyed by
# the project identifier (the origin URL without .git when the remote is a
# plain path).
cat > "$F/home/.config/worktrunk/config.toml" <<EOS
worktree-path = "{{ repo_path }}/../{{ repo }}.{{ branch | sanitize }}"

post-start = "echo started {{ branch }}"

[pre-remove]
backup = "git -C {{ worktree_path }} stash list > /dev/null"

[list]
json-schema = 2
timeout-ms = 0

[commit]
stage = "tracked"

[merge]
squash = false
rebase = true

[remove]
delete-branch = true

[aliases]
st = "git status --short"

[projects."$F/origin"]
post-switch = "echo switched to {{ branch }}"
list.full = false
EOS

# Approvals: two of the project's commands are approved, the rest are not.
cat > "$F/home/.config/worktrunk/approvals.toml" <<EOS
[projects."$F/origin"]
approved-commands = [
    "uv sync",
    "ruff check .",
]
EOS

#!/usr/bin/env bash
# Builds the git-who v1.3 fixture for `table`, `tree`, `hist` and `--version`.
# Usage: fixture.sh /abs/folder   (folder must not exist or be empty)
# Creates:
#   <folder>/home     HOME for git and git-who (fixed .gitconfig, no cache used)
#   <folder>/repo     the git repository the commands run in (branch main)
#   <folder>/env.sh   source it before running git-who (cd's into repo)
# Every commit has a fixed author, committer and date (+0000), and file
# contents are generated from counters, so commit hashes are the same on every
# build. 12 authors, 2026-02-02 .. 2026-11-20, no commits in September.
# One author (Chen Wei) committed under an old name/email; .mailmap joins them.
# docs/guide.md is renamed to docs/user-guide.md; scripts/old-deploy.sh is
# deleted; branch feature/export is merged with --no-ff.
# No month has a tie for the top author by commits, lines or files (hist picks
# a random winner on ties), on the whole repo and on src/, web/, docs/, tests/,
# scripts/, src/api/, src/export/, src/db/, README.md. Exclude pathspecs and
# --nauthor views can still tie (see hist.md).
set -euo pipefail

F="${1:?usage: fixture.sh /absolute/folder}"
case "$F" in /*) ;; *) echo "fixture.sh: folder must be an absolute path" >&2; exit 2;; esac
if [ -e "$F" ] && [ -n "$(ls -A "$F")" ]; then
  echo "fixture.sh: $F is not empty" >&2; exit 2
fi
mkdir -p "$F/home" "$F/repo"

cat > "$F/env.sh" <<EOS
export HOME="$F/home"
export GIT_CONFIG_NOSYSTEM=1
export XDG_CONFIG_HOME="$F/home/.config"
export XDG_CACHE_HOME="$F/home/.cache"
export GIT_WHO_DISABLE_CACHE=1
export TZ=UTC
export NO_COLOR=1
export LANG=C.UTF-8
export LC_ALL=C.UTF-8
cd "$F/repo"
EOS

cat > "$F/home/.gitconfig" <<'EOS'
[init]
	defaultBranch = main
[commit]
	gpgsign = false
[core]
	autocrlf = false
EOS

export HOME="$F/home" GIT_CONFIG_NOSYSTEM=1 TZ=UTC LC_ALL=C.UTF-8
cd "$F/repo"
git init -q -b main .

N=0  # commit counter, makes every generated line unique

# edit FILE ADD DEL : drop the first DEL lines of FILE, append ADD new lines
edit() {
  local f=$1 add=$2 del=$3 i
  mkdir -p "$(dirname "$f")"
  touch "$f"
  if [ "$del" -gt 0 ]; then
    awk -v d="$del" 'NR>d' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
  fi
  for ((i = 1; i <= add; i++)); do
    printf '%s c%02d line %d\n' "$f" "$N" "$i" >> "$f"
  done
  git add "$f"
}

# commit "Name" email "YYYY-MM-DD HH:MM:SS" "message" [extra git commit args]
commit() {
  local name=$1 email=$2 date="$3 +0000" msg=$4; shift 4
  GIT_AUTHOR_NAME="$name" GIT_AUTHOR_EMAIL="$email" GIT_AUTHOR_DATE="$date" \
  GIT_COMMITTER_NAME="$name" GIT_COMMITTER_EMAIL="$email" GIT_COMMITTER_DATE="$date" \
    git commit -q -m "$msg" "$@"
  N=$((N + 1))
}

ALICE=("Alice Martin" alice@example.org)
BILAL=("Bilal Rahman" bilal@example.org)
CHEN_OLD=("chen wei" cwei@old-laptop.local)
CHEN=("Chen Wei" chen.wei@example.com)
DANA=("Dana Kowalski" dana@example.org)
EMEKA=("Emeka Obi" emeka@example.net)
FATIMA=("Fatima Zahra" fatima@example.org)
GUSTAVO=("Gustavo Lima" gustavo@example.com)
HANA=("Hana Sato" hana@example.jp)
IVAN=("Ivan Petrov" ivan@example.net)
JULIA=("Julia Novak" julia@example.org)
KOFI=("Kofi Mensah" kofi@example.com)
LENA=("Lena Fischer" lena@example.de)

# --- Feb 2026: commits Alice 3, lines Bilal, files Alice
edit README.md 10 0; edit Makefile 8 0; edit src/main.go 40 0
commit "${ALICE[@]}" "2026-02-02 09:00:00" "Initial commit"
edit src/config.go 30 0
commit "${ALICE[@]}" "2026-02-05 10:15:00" "Add config loading"
edit src/server.go 120 0
commit "${BILAL[@]}" "2026-02-11 14:30:00" "Add HTTP server"
edit src/main.go 5 0
commit "${ALICE[@]}" "2026-02-18 11:00:00" "Wire server into main"
edit src/util.go 25 0
commit "${CHEN_OLD[@]}" "2026-02-24 16:45:00" "Add string helpers"

# --- Mar 2026: commits Bilal 3, lines Dana, files Bilal
edit src/server.go 20 5
commit "${BILAL[@]}" "2026-03-03 09:30:00" "Graceful shutdown"
edit docs/guide.md 120 0; edit docs/install.md 30 0
commit "${DANA[@]}" "2026-03-06 13:00:00" "Write user guide and install notes"
edit src/api/routes.go 45 0
commit "${BILAL[@]}" "2026-03-12 10:00:00" "Add API routes"
edit src/util.go 10 3
commit "${CHEN_OLD[@]}" "2026-03-17 15:20:00" "Fix trimming bug"
edit src/api/handlers.go 50 0
commit "${BILAL[@]}" "2026-03-21 11:40:00" "Add API handlers"
edit README.md 6 2
commit "${ALICE[@]}" "2026-03-27 17:05:00" "Update README"

# --- Apr 2026: commits Alice 3, lines Fatima, files Fatima
edit web/index.html 90 0; edit web/app.js 150 0; edit web/style.css 70 0; edit web/favicon.svg 12 0
commit "${FATIMA[@]}" "2026-04-02 09:10:00" "Add web front end"
edit src/main.go 12 4
commit "${ALICE[@]}" "2026-04-08 10:30:00" "Parse command-line flags"
edit src/util.go 8 2; edit tests/util_test.go 40 0
printf '%s\n' 'Chen Wei <chen.wei@example.com> chen wei <cwei@old-laptop.local>' > .mailmap
git add .mailmap
commit "${CHEN[@]}" "2026-04-10 14:00:00" "Add util tests and mailmap entry"
edit src/config.go 6 1
commit "${ALICE[@]}" "2026-04-15 09:45:00" "Config: env overrides"
edit scripts/deploy.sh 25 0; edit scripts/old-deploy.sh 20 0
commit "${IVAN[@]}" "2026-04-22 16:00:00" "Add deploy scripts"
edit Makefile 3 0
commit "${ALICE[@]}" "2026-04-29 12:00:00" "Makefile: add test target"

# --- May 2026: branch feature/export merged; commits Emeka 3, lines Hana, files Emeka
edit src/api/routes.go 10 2
commit "${BILAL[@]}" "2026-04-30 09:00:00" "Version the API routes"
git branch feature/export
git checkout -q feature/export
edit src/export/csv.go 55 0
commit "${EMEKA[@]}" "2026-05-05 10:00:00" "Add CSV export"
edit src/export/json.go 150 0
commit "${HANA[@]}" "2026-05-09 15:30:00" "Add JSON export"
git checkout -q main
git mv docs/guide.md docs/user-guide.md
edit docs/user-guide.md 4 1
commit "${DANA[@]}" "2026-05-12 11:00:00" "Rename guide to user-guide"
git checkout -q feature/export
edit src/export/csv.go 15 5; edit src/export/escape.go 12 0; edit tests/export_test.go 35 0
commit "${EMEKA[@]}" "2026-05-14 13:45:00" "CSV export: quoting and tests"
git checkout -q main
GIT_AUTHOR_NAME="${ALICE[0]}" GIT_AUTHOR_EMAIL="${ALICE[1]}" GIT_AUTHOR_DATE="2026-05-20 10:00:00 +0000" \
GIT_COMMITTER_NAME="${ALICE[0]}" GIT_COMMITTER_EMAIL="${ALICE[1]}" GIT_COMMITTER_DATE="2026-05-20 10:00:00 +0000" \
  git merge -q --no-ff -m "Merge branch 'feature/export'" feature/export
N=$((N + 1))
edit src/api/auth.go 35 0
commit "${KOFI[@]}" "2026-05-26 14:10:00" "Add token auth"
edit README.md 3 0
commit "${EMEKA[@]}" "2026-05-28 09:20:00" "Document export"

# --- Jun 2026: commits Julia 3, lines Gustavo, files Julia
edit web/app.js 40 10
commit "${JULIA[@]}" "2026-06-03 10:00:00" "Front end: search box"
edit src/db/store.go 70 0; edit src/db/migrate.go 45 0
commit "${GUSTAVO[@]}" "2026-06-09 11:30:00" "Add storage layer"
edit web/style.css 15 5
commit "${JULIA[@]}" "2026-06-13 15:00:00" "Front end: dark theme"
edit src/util.go 5 5
commit "${CHEN[@]}" "2026-06-18 09:40:00" "Refactor helpers"
edit web/index.html 8 3
commit "${JULIA[@]}" "2026-06-24 16:20:00" "Front end: footer"
edit src/db/store.go 20 6
commit "${GUSTAVO[@]}" "2026-06-30 12:00:00" "Storage: batch writes"

# --- Jul 2026: commits Alice 4, lines Lena, files Alice
edit src/main.go 10 3; edit src/config.go 4 4
commit "${ALICE[@]}" "2026-07-02 09:00:00" "Config file reload"
edit docs/api.md 60 0
commit "${LENA[@]}" "2026-07-08 13:30:00" "Document the API"
edit src/server.go 6 2
commit "${ALICE[@]}" "2026-07-11 10:10:00" "Server: request timeouts"
git rm -q scripts/old-deploy.sh
edit scripts/deploy.sh 5 3
commit "${IVAN[@]}" "2026-07-15 17:00:00" "Remove old deploy script"
edit Makefile 2 1
commit "${ALICE[@]}" "2026-07-21 11:45:00" "Makefile: lint target"
edit src/api/auth.go 12 4
commit "${KOFI[@]}" "2026-07-25 14:00:00" "Auth: token expiry"
edit README.md 4 1
commit "${ALICE[@]}" "2026-07-29 09:30:00" "README: configuration"

# --- Aug 2026: commits Bilal 2, lines Bilal, files Bilal
edit src/export/json.go 25 10
commit "${HANA[@]}" "2026-08-04 10:00:00" "JSON export: streaming"
edit src/api/handlers.go 30 8; edit src/api/routes.go 5 1
commit "${BILAL[@]}" "2026-08-12 15:00:00" "API: pagination"
edit docs/install.md 12 6
commit "${DANA[@]}" "2026-08-19 11:15:00" "Install notes for macOS"
edit src/server.go 9 4
commit "${BILAL[@]}" "2026-08-27 16:30:00" "Server: access log"

# --- Sep 2026: no commits

# --- Oct 2026: commits Fatima 2, lines Fatima, files Fatima
edit web/app.js 60 25
commit "${FATIMA[@]}" "2026-10-01 09:00:00" "Front end: rewrite results view"
edit src/main.go 3 1
commit "${ALICE[@]}" "2026-10-06 10:30:00" "Print version on start"
edit web/style.css 10 10
commit "${FATIMA[@]}" "2026-10-14 14:45:00" "Front end: spacing"
edit scripts/deploy.sh 2 2
commit "${IVAN[@]}" "2026-10-28 18:00:00" "Deploy: retry on failure"

# --- Nov 2026: commits Dana 2, lines Dana, files Dana
edit docs/user-guide.md 20 4
commit "${DANA[@]}" "2026-11-04 10:00:00" "User guide: export section"
edit docs/install.md 3 1
commit "${DANA[@]}" "2026-11-12 11:00:00" "Install notes: Windows"
edit Makefile 1 1
commit "${ALICE[@]}" "2026-11-20 09:00:00" "Makefile: release target"

git checkout -q main

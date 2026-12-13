#!/usr/bin/env bash
# Builds the prek (v0.6.1) fixture for `prek list`, `prek validate-config`,
# `prek util identify` and `prek run`.
# Usage: fixture.sh /abs/folder   (folder must not exist or be empty)
# Build it at the same absolute path every time (the docs use /app/fx):
# prek prints absolute paths in some messages.
# Creates:
#   <folder>/home      HOME, with a fixed .gitconfig; PREK_HOME=<folder>/home/prek
#   <folder>/repo      git repository (branch main), 2 commits with fixed
#                      author/committer/dates, plus a staged change (see end).
#                      Workspace of 2 prek projects: the root config (14 hooks)
#                      and web/.pre-commit-config.yaml (2 hooks).
#   <folder>/configs   configs for validate-config, outside the repo so that
#                      prek's workspace discovery does not pick them up:
#                      valid.yaml (a copy of repo/.pre-commit-config.yaml),
#                      warnings.yaml (valid, unknown keys),
#                      invalid.yaml (several problems)
#   <folder>/env.sh    source it before running prek (cd's into repo)
# Only `repo: local`, `repo: builtin` and `repo: meta` hooks: no network use
# (prek clones remote `repo:` URLs even for `prek list`).
set -euo pipefail

F="${1:?usage: fixture.sh /absolute/folder}"
case "$F" in /*) ;; *) echo "fixture.sh: folder must be an absolute path" >&2; exit 2;; esac
if [ -e "$F" ] && [ -n "$(ls -A "$F")" ]; then
  echo "fixture.sh: $F is not empty" >&2; exit 2
fi
mkdir -p "$F/home/prek" "$F/home/.config" "$F/repo" "$F/configs"

cat > "$F/env.sh" <<EOS
export HOME="$F/home"
export XDG_CONFIG_HOME="$F/home/.config"
export PREK_HOME="$F/home/prek"
export GIT_CONFIG_NOSYSTEM=1
export TZ=UTC
export NO_COLOR=1
export PREK_COLOR=never
export LC_ALL=C.UTF-8
unset COLUMNS PREK_SKIP SKIP PREK_QUIET
cd "$F/repo"
EOS
# shellcheck disable=SC1091
. "$F/env.sh"

cat > "$HOME/.gitconfig" <<'EOS'
[user]
	name = Alice Smith
	email = alice@example.com
[init]
	defaultBranch = main
[core]
	autocrlf = false
[advice]
	detachedHead = false
EOS

R="$F/repo"
git init -q "$R"
mkdir -p "$R/src" "$R/scripts" "$R/config" "$R/docs" "$R/web" "$R/assets"

# ---------------------------------------------------------------- config
cat > "$R/.pre-commit-config.yaml" <<'EOS'
# prek fixture config: local, builtin and meta hooks only (offline).
default_stages: [pre-commit, pre-push, manual]
exclude: ^vendor/
repos:
  - repo: builtin
    hooks:
      - id: trailing-whitespace
        alias: tw
        groups: [format]
      - id: end-of-file-fixer
        alias: eof
        groups: [format]
        exclude: \.png$
      - id: check-json
        groups: [lint, data]
      - id: check-yaml
        groups: [lint, data]
      - id: check-toml
        groups: [lint, data]
      - id: check-shebang-scripts-are-executable
        groups: [lint]
  - repo: meta
    hooks:
      - id: check-hooks-apply
        stages: [manual]
      - id: identity
        name: show file names
        files: ^web/
        verbose: true
  - repo: local
    hooks:
      - id: no-todo
        name: forbid TODO markers
        alias: todo
        language: system
        entry: sh -c 'if grep -n TODO "$@"; then exit 1; fi' --
        types_or: [python, javascript]
        groups: [lint]
      - id: forbid-tmp-files
        name: no .tmp files
        language: fail
        entry: temporary files must not be committed
        files: \.tmp$
      - id: count-lines
        name: count python lines
        language: system
        entry: wc -l
        types: [python]
        verbose: true
        groups: [stats]
        priority: 50
      - id: lint-shell
        name: shell syntax check
        alias: sh-n
        language: script
        entry: scripts/lint-sh.sh
        types: [shell]
        groups: [lint]
      - id: commit-msg-ticket
        name: commit message names a ticket
        language: system
        entry: sh -c 'grep -qE "^[A-Z]+-[0-9]+" "$1"' --
        stages: [commit-msg]
      - id: push-guard
        name: refuse WIP on push
        language: system
        entry: sh -c 'echo push-guard ok'
        pass_filenames: false
        always_run: true
        stages: [pre-push]
        groups: [ci]
EOS
cp "$R/.pre-commit-config.yaml" "$F/configs/valid.yaml"

# Several problems at once. validate-config stops at the first hard error
# (the local hook without `entry`); the rest are never reported: an unknown
# language, a bad `files` regex, an unknown stage, a remote repo without
# `rev`, an unknown builtin hook id, a wrong type for fail_fast and an
# unknown stage in default_stages. The unknown keys (`colour`, `owner`)
# would only be warnings.
cat > "$F/configs/invalid.yaml" <<'EOS'
colour: blue
repos:
  - repo: local
    hooks:
      - id: missing-entry
        name: hook without entry
        language: system
        owner: alice
      - id: bad-language
        name: unknown language
        entry: "true"
        language: cobol
      - id: bad-regex
        name: bad files regex
        entry: "true"
        language: system
        files: '[unclosed'
        stages: [before-commit]
  - repo: https://github.com/pre-commit/pre-commit-hooks
    hooks:
      - id: check-json
  - repo: builtin
    hooks:
      - id: no-such-builtin
fail_fast: sometimes
default_stages: [pre-commit, on-save]
EOS

# Valid, but with unknown keys (top level, repo level and hook level):
# validate-config accepts it and prints one warning listing them.
cat > "$F/configs/warnings.yaml" <<'EOS'
colour: blue
x-team: platform
repos:
  - repo: local
    description: house hooks
    hooks:
      - id: say-hello
        name: say hello
        entry: echo hello
        language: system
        stage: [pre-push]
        timeout: 30
EOS

# ---------------------------------------------------------------- files
cat > "$R/README.md" <<'EOS'
# Fixture project

A small project used to show what prek does.
EOS
cat > "$R/src/app.py" <<'EOS'
import json


def load(path):
    with open(path) as f:
        return json.load(f)
EOS
cat > "$R/src/util.py" <<'EOS'
def add(a, b):
    return a + b  
# TODO: remove this helper
EOS
cat > "$R/scripts/lint-sh.sh" <<'EOS'
#!/bin/sh
# Syntax-check each shell script passed by prek.
status=0
for f in "$@"; do
  sh -n "$f" || status=1
done
exit $status
EOS
chmod 755 "$R/scripts/lint-sh.sh"
cat > "$R/scripts/deploy.sh" <<'EOS'
#!/bin/sh
echo "deploying"
EOS
chmod 755 "$R/scripts/deploy.sh"
cat > "$R/scripts/release" <<'EOS'
#!/usr/bin/env python3
print("release")
EOS
chmod 755 "$R/scripts/release"
cat > "$R/scripts/cleanup.sh" <<'EOS'
#!/bin/bash
rm -rf build/
EOS
chmod 644 "$R/scripts/cleanup.sh"
cat > "$R/config/settings.json" <<'EOS'
{"name": "fixture", "debug": false}
EOS
printf '{"name": "broken",\n' > "$R/config/broken.json"
cat > "$R/config/app.yaml" <<'EOS'
server:
  port: 8080
  hosts: [a, b]
EOS
cat > "$R/pyproject.toml" <<'EOS'
[project]
name = "fixture"
version = "0.1.0"
EOS
cat > "$R/Makefile" <<'EOS'
all:
	@echo building
EOS
cat > "$R/Dockerfile" <<'EOS'
FROM scratch
COPY . /
EOS
printf 'Notes without a final newline' > "$R/docs/notes.txt"
cat > "$R/web/index.html" <<'EOS'
<!doctype html>
<title>fixture</title>
EOS
cat > "$R/web/main.js" <<'EOS'
console.log("hi");
EOS
cat > "$R/web/.pre-commit-config.yaml" <<'EOS'
# Nested prek project: runs on files under web/ only.
repos:
  - repo: local
    hooks:
      - id: no-console-log
        name: no console.log
        language: system
        entry: sh -c 'if grep -n console.log "$@"; then exit 1; fi' --
        types: [javascript]
      - id: html-title
        name: html has a title
        language: system
        entry: sh -c 'for f; do grep -q "<title>" "$f" || { echo "$f has no title"; exit 1; }; done' --
        files: \.html$
EOS
printf '\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89' > "$R/assets/logo.png"
ln -s README.md "$R/docs/readme-link.md"
: > "$R/docs/.keep"

c() {  # commit with a fixed date: c "<date>" "<message>"
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git -C "$R" commit -q -m "$2"
}
git -C "$R" add -A
git -C "$R" reset -q -- web/main.js web/.pre-commit-config.yaml
c "2030-01-01T09:00:00+0000" "Initial import"
git -C "$R" add web/main.js web/.pre-commit-config.yaml
c "2030-01-02T10:30:00+0000" "Add web script and web hooks"

# Staged (not committed) change for a plain `prek run`: a clean new module
# and a clean edit of README.md. No unstaged changes (prek would stash them
# to a patch file whose name contains a timestamp).
cat > "$R/src/models.py" <<'EOS'
class Item:
    def __init__(self, name):
        self.name = name
EOS
printf '\nSee docs/notes.txt.\n' >> "$R/README.md"
git -C "$R" add src/models.py README.md

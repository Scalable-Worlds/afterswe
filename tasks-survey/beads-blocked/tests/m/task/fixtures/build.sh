#!/usr/bin/env bash
# Build one beads (bd) fixture from nothing (the command documents' fixture.sh, for one folder).
#
# Usage: build.sh DIR KIND     KIND: project | empty; DIR must not exist
#
# Needs `bd` (the build of the current code) and git on PATH; seed.jsonl must sit next to
# this script. Runs offline. Creates:
#   DIR/home     HOME for every call (bd writes only .dolt/config_global.json, "{}", there)
#   DIR/project  (KIND project) git repo (no commits) with a bd database, prefix "demo",
#                holding the 15 issues of seed.jsonl (fixed ids and timestamps)
#   DIR/empty    (KIND empty) git repo (no commits) with an empty bd database, prefix "demo"
# bd stamps ids and timestamps from the wall clock when issues are created with
# `bd create`/`bd q`, so the issues are loaded with `bd import` from the hand-written
# seed.jsonl instead, which keeps the ids and timestamps it is given.
# The repos get no commits on purpose: the help of `bd status` promises a "recent activity"
# block from the git history of the last 24 hours (not printed at v1.3.0).
set -euo pipefail
[ $# -eq 2 ] || { echo "usage: $0 DIR project|empty" >&2; exit 2; }
DIR=$1 KIND=$2
case "$KIND" in project|empty) ;; *) echo "error: KIND must be project or empty" >&2; exit 2 ;; esac
[ ! -e "$DIR/$KIND" ] || { echo "error: $DIR/$KIND exists" >&2; exit 2; }
SEED="$(cd "$(dirname "$0")" && pwd)/seed.jsonl"
[ -f "$SEED" ] || { echo "error: $SEED not found" >&2; exit 2; }

# BD_DISABLE_METRICS=1: bd otherwise queues a usage event and starts a detached
# `bd send-metrics` process that posts to a remote endpoint on every call.
export BD_DISABLE_METRICS=1 NO_COLOR=1 TZ=UTC LANG=C.UTF-8 HOME="$DIR/home" BEADS_ACTOR=tester
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=Fixture GIT_AUTHOR_EMAIL=fx@example.invalid
export GIT_COMMITTER_NAME=Fixture GIT_COMMITTER_EMAIL=fx@example.invalid
mkdir -p "$DIR/home" "$DIR/$KIND"
q() { "$@" </dev/null >/dev/null; }

cd "$DIR/$KIND"
git init -q -b main
git config user.name Fixture
git config user.email fx@example.invalid
q bd init --quiet --prefix demo --skip-agents --skip-hooks --non-interactive
if [ "$KIND" = project ]; then
  q bd import -i "$SEED"   # prints "Imported 15 issues from ..." on stderr
fi

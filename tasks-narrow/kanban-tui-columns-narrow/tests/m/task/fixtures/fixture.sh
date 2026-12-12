#!/usr/bin/env bash
# Build the kanban-tui fixture used by the task-list / board-list / category-list / info /
# column-list notes.
#
# Usage: fixture.sh DIR     (DIR must not exist; use the fixed path /app/fx)
#
# Creates:
#   DIR/home/        HOME and all XDG_* folders; config.toml + kanban_tui.db with the data below
#   DIR/empty-home/  HOME/XDG folders of a fresh install: config.toml + an empty db (no boards)
#   DIR/work/        empty folder, the cwd for every invocation (info prints cwd/.claude/...)
#   DIR/proj/        folder with .claude/skills/kanban-tui/SKILL.md (info from here: "exists")
#
# kanban-tui stamps now() on every board/task (creation_date) and in the audits and
# schema_versions tables, so after the ktui calls a python sqlite3 step overwrites all of
# those with the fixed UTC values below. `task create --column` puts a task straight into a
# column without setting start/finish dates; the sqlite step sets them. No `task move` is used.
#
# Boards (board_id, name, icon, columns):
#   1 Work     :books:  1 Ready, 2 Doing, 3 Done, 4 Archive (hidden)   active board, 30 tasks
#   2 Home     :house:  5 Todo, 6 Doing, 7 Done                        4 tasks
#   3 Reading  (none)   8 Ready, 9 Doing, 10 Done, 11 Archive (hidden) no tasks
# Categories: 1 bug red, 2 feature green, 3 docs (auto: blue), 4 ops orange,
#             5 research #8a2be2, 6 chore (auto: purple)
#
# Tasks (id col cat due        depends-on  created           started           finished):
#  1  4 ops      -          -           2026-01-05 09:00  2026-01-06 10:00  2026-01-09 16:30
#  2  4 docs     -          -           2026-01-07 11:15  2026-01-12 09:00  2026-01-13 17:00
#  3  3 bug      2026-02-01 -           2026-01-20 08:40  2026-01-21 09:30  2026-01-23 15:10
#  4  3 feature  2026-03-15 -           2026-02-02 14:00  2026-02-10 09:00  2026-03-12 18:00
#  5  3 feature  2026-04-30 -           2026-02-14 10:20  2026-03-02 09:00  2026-04-28 12:00
#  6  3 chore    -          -           2026-02-20 16:45  2026-02-23 09:00  2026-02-24 11:00
#  7  3 ops      -          1           2026-03-03 09:10  2026-03-05 10:00  2026-03-20 14:00
#  8  4 research -          -           2026-03-10 13:30  2026-03-11 09:00  2026-03-18 17:45
#  9  3 bug      2026-04-10 -           2026-03-25 08:05  2026-04-01 09:00  2026-04-02 10:30
# 10  3 docs     -          2           2026-04-06 15:00  2026-04-20 09:00  2026-05-04 16:00
# 11  3 feature  2026-06-30 3           2026-04-15 10:00  2026-05-11 09:00  2026-06-26 17:30
# 12  4 bug      -          -           2026-05-02 11:11  2026-05-04 09:00  2026-05-05 12:00
# 13  2 ops      2027-01-31 7           2026-05-18 09:30  2026-10-01 09:00  -
# 14  2 feature  2026-12-20 -           2026-06-01 10:00  2026-11-02 09:00  -
# 15  2 research -          -           2026-06-12 14:20  2026-09-14 09:00  -   long description
# 16  2 bug      2026-11-30 -           2026-07-01 08:30  2026-11-16 09:00  -   overdue
# 17  2 docs     -          5           2026-07-15 16:00  2026-11-23 09:00  -
# 18  2 chore    -          -           2026-08-03 09:45  2026-11-30 09:00  -
# 19  2 feature  2027-02-28 4 14        2026-08-20 11:00  2026-12-01 09:00  -
# 20  1 feature  2027-02-15 -           2026-09-01 09:00  -                 -
# 21  1 bug      2026-10-15 -           2026-09-08 10:30  -                 -   overdue, 2-line description
# 22  1 feature  -          -           2026-09-15 13:00  -                 -
# 23  1 ops      2027-01-10 -           2026-09-22 09:15  -                 -
# 24  1 research -          -           2026-10-01 10:00  -                 -
# 25  1 docs     -          17          2026-10-09 14:40  -                 -
# 26  1 chore    -          -           2026-10-19 09:00  -                 -
# 27  1 feature  2027-04-01 11          2026-10-27 11:30  -                 -
# 28  1 bug      -          -           2026-11-03 08:50  -                 -   non-ASCII title
# 29  1 ops      -          5 13        2026-11-10 15:20  -                 -
# 30  1 (none)   2027-03-01 13 19 23 25 2026-11-17 10:00  -                 -
# Home: 31 col 5 (none) -; 32 col 5 bug due 2026-12-01; 33 col 6 chore; 34 col 7 (finished)
# --actionable on board 1 drops 19 25 29 30 (an unfinished dependency); 7 10 11 13 17 27 stay.
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: $0 DIR" >&2; exit 2; }
D=$1
[ -e "$D" ] && { echo "fixture.sh: $D already exists; remove it first" >&2; exit 2; }
mkdir -p "$D/home" "$D/empty-home" "$D/work" "$D/proj/.claude/skills/kanban-tui"

# kt HOMEDIR ARGS...: run ktui with a clean, fixed environment from DIR/work
kt() {
  local h=$1; shift
  (cd "$D/work" && env -i PATH=/opt/s/venv/bin:/usr/local/bin:/usr/bin:/bin VIRTUAL_ENV=/opt/s/venv \
    HOME="$h" XDG_CONFIG_HOME="$h/.config" XDG_DATA_HOME="$h/.local/share" \
    XDG_STATE_HOME="$h/.local/state" XDG_CACHE_HOME="$h/.cache" \
    KANBAN_TUI_CONFIG_FILE="$h/.config/kanban_tui/config.toml" \
    KANBAN_TUI_DATABASE_FILE="$h/.local/share/kanban_tui/kanban_tui.db" \
    TZ=UTC NO_COLOR=1 COLUMNS=100 LC_ALL=C.UTF-8 PYTHONHASHSEED=0 \
    ktui "$@" </dev/null >/dev/null)
}
H=$D/home

# A fresh install: the first ktui call writes config.toml and an empty db.
kt "$D/empty-home" board list

kt "$H" board create Work --icon :books: --set-active
kt "$H" board create Home --icon :house: -c Todo -c Doing -c Done
kt "$H" board create Reading
kt "$H" category create bug red
kt "$H" category create feature green
kt "$H" category create docs
kt "$H" category create ops orange
kt "$H" category create research '#8a2be2'
kt "$H" category create chore

# t TITLE COLUMN CATEGORY|- DUE|- "DEPS" DESCRIPTION
t() {
  local a=("$1" --column "$2")
  [ "$3" = - ] || a+=(--category "$3")
  [ "$4" = - ] || a+=(--due-date "$4")
  for dep in $5; do a+=(--depends-on "$dep"); done
  [ -z "$6" ] || a+=(--description "$6")
  kt "$H" task create "${a[@]}"
}
t "Set up CI pipeline"             4 4 -          ""          "GitHub Actions: lint, test, build on every push."
t "Write README"                   4 3 -          ""          ""
t "Fix login redirect loop"        3 1 2026-02-01 ""          "After SSO login the app redirects back to /login forever."
t "Add dark mode"                  3 2 2026-03-15 ""          "Follow the system setting; add a toggle in preferences."
t "Rate-limit public API"          3 2 2026-04-30 ""          "100 requests/minute per key, 429 with Retry-After."
t "Upgrade to Python 3.13"         3 6 -          ""          ""
t "Database backup script"         3 4 -          "1"         "Nightly pg_dump to object storage, keep 30 days."
t "Benchmark JSON parsers"         4 5 -          ""          "orjson vs. msgspec vs. stdlib json on our payloads."
t "Fix CSV export encoding"        3 1 2026-04-10 ""          "Excel shows mojibake for umlauts; write UTF-8 with BOM."
t "Onboarding guide"               3 3 -          "2"         ""
t "Password reset emails"          3 2 2026-06-30 "3"         "Signed one-time link, valid for 30 minutes."
t "Flaky test in test_sync"        4 1 -          ""          ""
t "Migrate to PostgreSQL 17"       2 4 2027-01-31 "7"         "Test the upgrade on a staging copy first."
t "Search by tag"                  2 2 2026-12-20 ""          "Tag filter in the search bar, AND semantics."
t "Evaluate vector databases"      2 5 -          ""          "Compare pgvector, Qdrant and LanceDB for the related-items feature: recall at 10, p95 latency on 1M rows, memory use, operational cost, and how each one handles deletes."
t "Fix timezone bug in reports"    2 1 2026-11-30 ""          "Daily totals use server time instead of the account time zone."
t "API reference docs"             2 3 -          "5"         ""
t "Clean up feature flags"         2 6 -          ""          "Remove flags that have been at 100% for 90 days."
t "Mobile layout for dashboard"    2 2 2027-02-28 "4 14"      ""
t "Audit log for admin actions"    1 2 2027-02-15 ""          "Who changed what and when; export as CSV."
t "Memory leak in worker"          1 1 2026-10-15 ""          "Worker RSS grows about 50 MB per hour.
Suspect the thumbnail cache."
t "Translate UI to German"         1 2 -          ""          ""
t "Rotate TLS certificates"        1 4 2027-01-10 ""          "Certificates expire on 2027-01-20."
t "User interviews"                1 5 -          ""          "Five customers, 30 minutes each."
t "Changelog for v2.0"             1 3 -          "17"        ""
t "Remove unused dependencies"     1 6 -          ""          ""
t "Two-factor authentication"      1 2 2027-04-01 "11"        "TOTP first, WebAuthn later."
# title is "Handle names like Zo<e-diaeresis> and <L-stroke><o-acute>d<z-acute>" (UTF-8 bytes, kept ASCII here)
t "$(printf 'Handle names like Zo\303\253 and \305\201\303\263d\305\272')" 1 1 - "" "Normalize to NFC before comparing."
t "Load test checkout"             1 4 -          "5 13"      ""
t "Release v2.0"                   1 - 2027-03-01 "13 19 23 25" "Tag, build, publish, announce."
t "Fix leaking tap"                5 - -          ""          ""
t "Book dentist"                   5 1 2026-12-01 ""          ""
t "Paint fence"                    6 6 -          ""          "Two coats, white."
t "Pay car insurance"              7 - 2026-03-31 ""          ""

cat > "$D/proj/.claude/skills/kanban-tui/SKILL.md" <<'EOF'
---
name: kanban-tui
description: Fixture placeholder skill file.
---
Placeholder.
EOF

# Overwrite every now() stamp with fixed values (format as kanban-tui writes it).
/opt/s/venv/bin/python - "$H/.local/share/kanban_tui/kanban_tui.db" "$D/empty-home/.local/share/kanban_tui/kanban_tui.db" <<'PY'
import sqlite3, sys
tasks = {  # task_id: (created, started, finished)
 1: ("2026-01-05T09:00:00", "2026-01-06T10:00:00", "2026-01-09T16:30:00"),
 2: ("2026-01-07T11:15:00", "2026-01-12T09:00:00", "2026-01-13T17:00:00"),
 3: ("2026-01-20T08:40:00", "2026-01-21T09:30:00", "2026-01-23T15:10:00"),
 4: ("2026-02-02T14:00:00", "2026-02-10T09:00:00", "2026-03-12T18:00:00"),
 5: ("2026-02-14T10:20:00", "2026-03-02T09:00:00", "2026-04-28T12:00:00"),
 6: ("2026-02-20T16:45:00", "2026-02-23T09:00:00", "2026-02-24T11:00:00"),
 7: ("2026-03-03T09:10:00", "2026-03-05T10:00:00", "2026-03-20T14:00:00"),
 8: ("2026-03-10T13:30:00", "2026-03-11T09:00:00", "2026-03-18T17:45:00"),
 9: ("2026-03-25T08:05:00", "2026-04-01T09:00:00", "2026-04-02T10:30:00"),
 10: ("2026-04-06T15:00:00", "2026-04-20T09:00:00", "2026-05-04T16:00:00"),
 11: ("2026-04-15T10:00:00", "2026-05-11T09:00:00", "2026-06-26T17:30:00"),
 12: ("2026-05-02T11:11:00", "2026-05-04T09:00:00", "2026-05-05T12:00:00"),
 13: ("2026-05-18T09:30:00", "2026-10-01T09:00:00", None),
 14: ("2026-06-01T10:00:00", "2026-11-02T09:00:00", None),
 15: ("2026-06-12T14:20:00", "2026-09-14T09:00:00", None),
 16: ("2026-07-01T08:30:00", "2026-11-16T09:00:00", None),
 17: ("2026-07-15T16:00:00", "2026-11-23T09:00:00", None),
 18: ("2026-08-03T09:45:00", "2026-11-30T09:00:00", None),
 19: ("2026-08-20T11:00:00", "2026-12-01T09:00:00", None),
 20: ("2026-09-01T09:00:00", None, None),
 21: ("2026-09-08T10:30:00", None, None),
 22: ("2026-09-15T13:00:00", None, None),
 23: ("2026-09-22T09:15:00", None, None),
 24: ("2026-10-01T10:00:00", None, None),
 25: ("2026-10-09T14:40:00", None, None),
 26: ("2026-10-19T09:00:00", None, None),
 27: ("2026-10-27T11:30:00", None, None),
 28: ("2026-11-03T08:50:00", None, None),
 29: ("2026-11-10T15:20:00", None, None),
 30: ("2026-11-17T10:00:00", None, None),
 31: ("2026-02-01T08:00:00", None, None),
 32: ("2026-11-20T19:30:00", None, None),
 33: ("2026-04-12T10:00:00", "2026-05-02T09:00:00", None),
 34: ("2026-03-01T12:00:00", "2026-03-28T18:00:00", "2026-03-28T18:00:00"),
}
boards = {1: "2026-01-02T08:00:00", 2: "2026-01-03T20:00:00", 3: "2026-06-10T21:30:00"}
db, empty_db = sys.argv[1], sys.argv[2]
con = sqlite3.connect(db)
assert con.execute("select count(*) from tasks").fetchone()[0] == len(tasks)
for tid, (c, s, f) in tasks.items():
    con.execute("update tasks set creation_date=?, start_date=?, finish_date=? where task_id=?",
                (c, s, f, tid))
for bid, c in boards.items():
    con.execute("update boards set creation_date=? where board_id=?", (c, bid))
con.commit()
for path in (db, empty_db):
    con = sqlite3.connect(path)
    con.execute("update audits set event_timestamp='2026-01-01 00:00:00'")
    con.execute("update schema_versions set applied_on='2026-01-01 00:00:00'")
    con.commit()
    con.execute("vacuum")
    con.close()
PY

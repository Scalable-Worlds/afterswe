#!/usr/bin/env bash
# Build the skillport fixture used by the list/show/validate/doc/meta-show notes.
#
# Usage: fixture.sh DIR     (DIR must not exist; use the fixed path /app/fx)
#
# Creates:
#   DIR/skills/   30 skills (the skills dir: SKILLPORT_SKILLS_DIR=DIR/skills)
#                 24 at the top level, 6 in two namespaces (team/, ml/). All pass validation
#                 except web-scraper (its YAML frontmatter does not parse); onboarding-guide
#                 has 620 lines (a warning, not an error).
#   DIR/drafts/   5 skills outside the skills dir, for `validate ./drafts`: 4 broken, 1 valid
#   DIR/home/     empty home folder (HOME=DIR/home); skillport keeps ~/.skillport there
#   DIR/work/     empty folder for files written by `skillport doc`
# Nothing in skillport's read commands depends on file times, so no mtimes are set.
#
# Skills (id | category | tags | author | version | notes):
#  api-docs           development   openapi, docs           carol  1.1.0
#  changelog-writer   writing       changelog, release     erin   0.3.0
#  commit-message     development   git, conventional      bob    1.4.2
#  csv-clean          data          csv, cleaning          alice  0.4.1
#  docker-compose     ops           docker, containers     dan    2.1.0
#  excel-report       documents     excel, reporting       alice  1.0.0   description with "&"
#  frontend-design    design        css, ui                frank  0.9.0   long description
#  git-review         development   git, review           bob    1.0.3
#  hello-world        (none)        (none)                 -      -       no metadata at all
#  image-resize       design        images                 frank  0.2.0
#  json-schema        development   json, validation       carol  1.3.0
#  k8s-debug          ops           kubernetes, debugging  dan    0.7.1
#  latex-paper        writing       latex, academic        erin   1.0.0
#  log-analyzer       ops           logs, observability    dan    1.2.0
#  markdown-lint      writing       markdown, lint         erin   0.5.0
#  onboarding-guide   writing       onboarding             grace  3.0.0   620-line SKILL.md
#  pdf-tools          documents     pdf, extraction        alice  1.2.0
#  pptx-builder       documents     pptx, slides           grace  0.8.0
#  pytest-runner      testing       pytest, python         bob    2.2.0
#  regex-builder      development   regex                  carol  0.1.0
#  security-audit     development   security, review       heidi  1.5.0   multi-line description
#  sql-helper         data          sql, postgres          alice  2.0.0
#  test-fixtures      testing       fixtures, python       bob    0.6.0
#  web-scraper        data          scraping, http         carol  1.1.1   frontmatter does not parse (unquoted ": ")
#  ml/feature-store   data          features, ml           ivan   0.2.0
#  ml/model-card      documents     ml, documentation      ivan   1.0.0   metadata.reviewed: 2026-05-20 (unquoted date)
#  ml/train-eval      testing       ml, evaluation         ivan   0.4.0
#  team/code-review   development   review, quality, team  gota   1.2.0   most fields (see below)
#  team/incident-response ops       incident, oncall       heidi  1.0.0
#  team/release-notes writing       release, team          erin   0.9.2
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: $0 DIR" >&2; exit 2; }
D=$1
[ -e "$D" ] && { echo "fixture.sh: $D already exists; remove it first" >&2; exit 2; }
export LC_ALL=C.UTF-8
S=$D/skills
mkdir -p "$S" "$D/drafts" "$D/home" "$D/work"

# skill ID CATEGORY "TAG, TAG" AUTHOR VERSION DESCRIPTION: a typical SKILL.md
skill() {
  local id=$1 cat=$2 tags=$3 author=$4 ver=$5 desc=$6 name=${1##*/}
  mkdir -p "$S/$id"
  cat > "$S/$id/SKILL.md" <<EOF
---
name: $name
description: "$desc"
metadata:
  author: $author
  version: "$ver"
  skillport:
    category: $cat
    tags: [$tags]
---
# $name

Use this skill when the task matches the description above.

## Steps

1. Read the input files the user names.
2. Apply the checklist in this file.
3. Report what you changed and why.
EOF
}

skill api-docs development "openapi, docs" carol 1.1.0 "Write and update OpenAPI reference docs from route handlers."
skill changelog-writer writing "changelog, release" erin 0.3.0 "Draft CHANGELOG entries from merged pull requests."
skill commit-message development "git, conventional" bob 1.4.2 "Write Conventional Commits messages for staged changes."
skill csv-clean data "csv, cleaning" alice 0.4.1 "Clean CSV files: fix encodings, trim whitespace, dedupe rows."
skill docker-compose ops "docker, containers" dan 2.1.0 "Create and debug docker-compose files for local development stacks."
skill excel-report documents "excel, reporting" alice 1.0.0 "Build Excel reports with charts & pivot tables from CSV or SQL results."
skill frontend-design design "css, ui" frank 0.9.0 "Design production-grade web interfaces with a consistent visual language, accessible color contrast, responsive layouts for phones and desktops, and components that follow the existing design system of the project."
skill git-review development "git, review" bob 1.0.3 "Review a git diff for bugs, missing tests and unclear names."
skill image-resize design "images" frank 0.2.0 "Resize and compress images for the web."
skill json-schema development "json, validation" carol 1.3.0 "Write JSON Schema files and validate sample documents against them."
skill k8s-debug ops "kubernetes, debugging" dan 0.7.1 "Debug failing Kubernetes pods: events, logs, probes and resource limits."
skill latex-paper writing "latex, academic" erin 1.0.0 "Format academic papers in LaTeX with BibTeX references."
skill log-analyzer ops "logs, observability" dan 1.2.0 "Find error patterns and spikes in application logs."
skill markdown-lint writing "markdown, lint" erin 0.5.0 "Fix Markdown style issues reported by markdownlint."
skill pdf-tools documents "pdf, extraction" alice 1.2.0 "Extract text and tables from PDF files, merge and split documents."
skill pptx-builder documents "pptx, slides" grace 0.8.0 "Create PowerPoint decks from an outline."
skill pytest-runner testing "pytest, python" bob 2.2.0 "Run pytest, read failures and propose minimal fixes."
skill regex-builder development "regex" carol 0.1.0 "Build and explain regular expressions with test cases."
skill sql-helper data "sql, postgres" alice 2.0.0 "Write and optimize PostgreSQL queries; explain query plans."
skill test-fixtures testing "fixtures, python" bob 0.6.0 "Create pytest fixtures and factory data for tests."
skill ml/feature-store data "features, ml" ivan 0.2.0 "Define and backfill features in the team feature store."
skill ml/train-eval testing "ml, evaluation" ivan 0.4.0 "Run training and evaluation jobs and compare metrics with the baseline."
# ml/model-card: like the others, plus an unquoted YAML date (a datetime.date after parsing).
mkdir -p "$S/ml/model-card"
cat > "$S/ml/model-card/SKILL.md" <<'EOF'
---
name: model-card
description: "Write model cards: intended use, metrics, limitations."
metadata:
  author: ivan
  version: "1.0.0"
  reviewed: 2026-05-20
  skillport:
    category: documents
    tags: [ml, documentation]
---
# model-card

Use this skill when the task matches the description above.

## Steps

1. Read the input files the user names.
2. Apply the checklist in this file.
3. Report what you changed and why.
EOF
skill team/incident-response ops "incident, oncall" heidi 1.0.0 "Run the incident response checklist and write the postmortem."
skill team/release-notes writing "release, team" erin 0.9.2 "Write customer-facing release notes from the release branch."

# web-scraper: the description is not quoted and contains ": ", so the YAML frontmatter does
# not parse; skillport then treats the file as having no frontmatter (list shows an empty
# description, validate reports missing keys).
mkdir -p "$S/web-scraper"
cat > "$S/web-scraper/SKILL.md" <<'EOF'
---
name: web-scraper
description: Scrape web pages politely: robots.txt, rate limits, retries.
metadata:
  author: carol
  version: "1.1.1"
  skillport:
    category: data
    tags: [scraping, http]
---
# Web scraper

Respect robots.txt and back off on HTTP 429.
EOF

# A minimal skill: name and description only, no metadata block.
mkdir -p "$S/hello-world"
cat > "$S/hello-world/SKILL.md" <<'EOF'
---
name: hello-world
description: A sample skill that greets the user.
---
# Hello World

Say hello to the user by name.
EOF

# A multi-line (folded) description.
mkdir -p "$S/security-audit"
cat > "$S/security-audit/SKILL.md" <<'EOF'
---
name: security-audit
description: >
  Audit a code base for common security problems:
  injection, unsafe deserialization, secrets in code
  and outdated dependencies.
metadata:
  author: heidi
  version: "1.5.0"
  skillport:
    category: development
    tags: [security, review]
---
# Security audit

Check each item of the OWASP list against the code.
EOF

# A valid skill with a long SKILL.md (620 lines: validate warns above 500).
mkdir -p "$S/onboarding-guide"
{
  cat <<'EOF'
---
name: onboarding-guide
description: Walk a new team member through the first week of setup and reading.
metadata:
  author: grace
  version: "3.0.0"
  skillport:
    category: writing
    tags: [onboarding]
---
# Onboarding guide

EOF
  for i in $(seq 1 608); do printf 'Step %d: read the next section of the handbook.\n' "$i"; done
} > "$S/onboarding-guide/SKILL.md"

# The skill with the most fields: license, compatibility, allowed-tools, extra metadata
# (owners list, a date), a body with headings, a list, a code block and a table.
mkdir -p "$S/team/code-review"
cat > "$S/team/code-review/SKILL.md" <<'EOF'
---
name: code-review
description: Review pull requests against the team checklist (correctness, tests, naming, security) and write review comments.
license: MIT
compatibility: Requires git 2.30 or newer and the gh CLI.
allowed-tools: Read, Grep, Bash(git diff:*)
metadata:
  author: gota
  version: "1.2.0"
  owners: [gota, heidi]
  updated: "2026-03-01"
  skillport:
    category: development
    tags: [review, quality, team]
    alwaysApply: false
---
# Code review

Review the pull request in three passes.

## Checklist

- Correctness: does the code do what the description says?
- Tests: is every changed behavior covered?
- Naming: are new names clear?
- Security: inputs validated, no secrets in code.

## Commands

```bash
git diff --stat origin/main...HEAD
gh pr view --comments
```

## Severity

| Level | Meaning |
|-------|---------|
| blocker | must be fixed before merge |
| nit | optional |
EOF

# --- drafts: skills outside the skills dir, for `validate ./drafts` --------------
# Bad_Skill: invalid characters in name, no description key.
mkdir -p "$D/drafts/Bad_Skill"
cat > "$D/drafts/Bad_Skill/SKILL.md" <<'EOF'
---
name: Bad_Skill
metadata:
  author: zed
---
# Bad skill
EOF
# claude-helper: reserved word in name, XML tag in description, unknown top-level key.
mkdir -p "$D/drafts/claude-helper"
cat > "$D/drafts/claude-helper/SKILL.md" <<'EOF'
---
name: claude-helper
description: Wraps <tool> calls for the assistant.
version: 0.1.0
---
# Helper
EOF
# data-export: name does not match the folder, compatibility too long, 520 lines (warning).
mkdir -p "$D/drafts/data-export"
{
  printf -- '---\nname: data-exporter\ndescription: Export tables to Parquet.\ncompatibility: "'
  for i in $(seq 1 60); do printf 'python3.%02d ' "$i"; done
  printf '"\n---\n# Data export\n\n'
  for i in $(seq 1 510); do printf 'Line %d of the export notes.\n' "$i"; done
} > "$D/drafts/data-export/SKILL.md"
# notes: no frontmatter at all.
mkdir -p "$D/drafts/notes"
printf '# Notes\n\nJust some notes, no frontmatter.\n' > "$D/drafts/notes/SKILL.md"
# ok-skill: valid.
mkdir -p "$D/drafts/ok-skill"
cat > "$D/drafts/ok-skill/SKILL.md" <<'EOF'
---
name: ok-skill
description: A draft that already passes validation.
---
# OK skill
EOF

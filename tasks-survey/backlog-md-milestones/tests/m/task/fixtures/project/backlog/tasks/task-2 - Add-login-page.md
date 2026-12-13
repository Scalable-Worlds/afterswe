---
id: TASK-2
title: Add login page
status: In Progress
assignee:
  - '@bob'
  - '@alice'
created_date: '2026-01-05 10:00'
updated_date: '2026-01-14 11:20'
due_date: '2026-02-20'
labels:
  - ui
  - auth
milestone: m-1
dependencies:
  - TASK-1
references:
  - 'https://example.invalid/design/login'
  - src/auth/login.ts
documentation:
  - doc-2
modified_files:
  - src/ui/LoginPage.tsx
  - src/auth/session.ts
priority: high
type: feature
ordinal: 1000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Users sign in with email and password before they see their notes.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Form validates email
- [ ] #2 Wrong password shows an error
- [ ] #3 Session cookie is set
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Reviewed by a second person
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. Build the form
2. Wire the auth endpoint
3. Add error states
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Form done; endpoint wiring in progress.
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @alice
created: 2026-01-14 11:20

---

Blocked on the session API for a day.

---
<!-- COMMENTS:END -->

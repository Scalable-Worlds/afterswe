# Design

## Context
Notes are rows in one table; there is no tag table yet.

## Decisions
- Store tags in a separate table (note_id, tag) to allow filtering with an index.

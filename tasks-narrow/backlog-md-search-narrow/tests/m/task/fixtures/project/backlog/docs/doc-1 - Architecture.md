---
id: doc-1
title: Architecture
type: specification
created_date: '2026-01-05 09:00'
---

# Architecture

Notes are stored as Markdown files on disk. The storage layer reads and
writes files; a parser turns them into objects. Search builds an in-memory
index at start-up.

#!/bin/sh
# Build the tool from the project as it is now (run from the project folder) and start it.
# Used for reading the tool's --help; the probes build it the same way.
bin="${TMPDIR:-/tmp}/chezmoi-current-$$"
go build -o "$bin" . >/dev/null 2>&1 || { echo "build failed" >&2; exit 98; }
HOME=/nonexistent-home "$bin" "$@"; code=$?; rm -f "$bin"; exit $code

#!/bin/sh
# Build the tool from the project as it is now (run from the project folder) and start it.
# Used for reading the tool's --help; the probes build it the same way.
cargo build --quiet >/dev/null 2>&1 || { echo "build failed" >&2; exit 98; }
exec "${CARGO_TARGET_DIR:-target}/debug/zoxide" "$@"

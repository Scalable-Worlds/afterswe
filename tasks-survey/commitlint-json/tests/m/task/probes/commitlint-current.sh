#!/bin/sh
# Build the tool from the project as it is now (run from the project folder) and start it.
pnpm run build >/dev/null 2>&1 || { echo "build failed" >&2; exit 98; }
exec node @commitlint/cli/cli.js "$@"

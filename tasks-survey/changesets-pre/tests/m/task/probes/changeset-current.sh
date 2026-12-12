#!/bin/sh
# Build the tool from the project as it is now (run from the project folder) and start it.
python "$(dirname "$0")/build.py" >/dev/null 2>&1 || python3 "$(dirname "$0")/build.py" >/dev/null 2>&1 || { echo "build failed" >&2; exit 98; }
exec node packages/cli/bin.js "$@"

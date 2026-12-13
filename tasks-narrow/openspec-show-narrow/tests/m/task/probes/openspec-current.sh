#!/bin/sh
# Build the tool from the project as it is now (run from the project folder) and start it.
# Used for reading the tool's --help; the probes build it the same way (build.py).
python "$(dirname "$0")/build.py" >/dev/null 2>&1 || { echo "build failed" >&2; exit 98; }
OPENSPEC_TELEMETRY=0 OPENSPEC_NO_UPDATE_CHECK=1 exec node bin/openspec.js "$@"

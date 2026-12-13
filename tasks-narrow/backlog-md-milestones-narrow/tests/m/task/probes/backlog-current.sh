#!/bin/sh
# Start the tool from the project's sources as they are now (run from the project folder).
# Used for reading the tool's --help; the probes start it the same way (`bun src/cli.ts`,
# which `bun run build` compiles into the released binary). Bun's transpiler cache is off so
# that nothing is written under HOME.
BUN_RUNTIME_TRANSPILER_CACHE_PATH=0 DO_NOT_TRACK=1 exec bun "$PWD/src/cli.ts" "$@"

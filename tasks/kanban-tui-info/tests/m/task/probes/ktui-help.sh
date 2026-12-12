#!/bin/sh
# ktui with its HOME and XDG folders in a temporary folder that is removed afterwards: any ktui
# subcommand, even --help, writes config.toml, the auth folder and the database under the XDG
# folders, and reading the interface must not leave them in the agent's home. Used as help_app.
d=$(mktemp -d "${TMPDIR:-/tmp}/ktui-help-XXXXXX") || exit 1
env -u KANBAN_TUI_CONFIG_FILE -u KANBAN_TUI_DATABASE_FILE -u KANBAN_TUI_AUTH_FILE \
    HOME="$d" XDG_CONFIG_HOME="$d/.config" XDG_DATA_HOME="$d/.local/share" \
    XDG_STATE_HOME="$d/.local/state" XDG_CACHE_HOME="$d/.cache" \
    ktui "$@" </dev/null
code=$?
rm -rf "$d"
exit $code

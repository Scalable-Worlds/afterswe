"""help_app of t64-todoman: `todo` with a throwaway config, for help_surface.py.

    python todo_help.py [ARGS ...]   ->   todo --config <tmp>/config.py ARGS ...

todoman reads its config, globs the list folders and opens its cache in the root group's
callback, which runs before a subcommand parses `--help`: without a config every
`todo <subcommand> --help` fails ("Error: No configuration file found.", exit 1). This wrapper
gives it a config with one empty list folder and a cache, all in a temporary folder that is
removed afterwards, so the help of every subcommand can be read and nothing of the real home
folder (the agent's ~/.config/todoman) is used.
"""
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

todo = shutil.which("todo", path=os.path.dirname(sys.executable) + os.pathsep + os.environ.get("PATH", ""))
if todo is None:
    print("the `todo` console script is not installed", file=sys.stderr)
    sys.exit(97)
top = Path(tempfile.mkdtemp(prefix="todo-help-"))
try:
    (top / "cal" / "help").mkdir(parents=True)
    conf = top / "config.py"
    conf.write_text(f'path = "{top}/cal/*"\n'
                    f'cache_path = "{top}/cache.sqlite3"\n'
                    'date_format = "%Y-%m-%d"\n'
                    'time_format = "%H:%M"\n'
                    'color = "never"\n')
    env = {k: v for k, v in os.environ.items() if not k.startswith("TODOMAN_")}
    env.update(HOME=str(top), XDG_CONFIG_HOME=str(top / "config"), XDG_CACHE_HOME=str(top / "cache"),
               XDG_DATA_HOME=str(top / "data"), TZ="UTC")
    r = subprocess.run([todo, "--config", str(conf), *sys.argv[1:]], env=env, stdin=subprocess.DEVNULL)
finally:
    shutil.rmtree(top, ignore_errors=True)
sys.exit(r.returncode)

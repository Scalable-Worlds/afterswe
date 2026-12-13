"""Behaviour probes for khard: one existing invocation on a fixed set of contacts, everything a
user would see.

    python probe.py <name>        (run from the project folder)

The tool is the project's console script `khard` from the virtualenv, an editable install, so
it runs the project as it is now. Each probe runs in a fresh temporary folder (under $TMPDIR)
that holds its own home folder, XDG folders and the fixture, built by ../fixtures/fixture.sh:
  full     khard.conf and 31 hand-written vCards (fixed UIDs, no REV) in three address books
           (family 7, friends 10, work 14)
  empty    the same config and address book folders, with every .vcf file removed
khard is always called with `-c <folder>/fx/khard.conf` (KHARD_CONFIG is removed from the
environment), stdin from /dev/null, TZ=UTC, LC_ALL=C.UTF-8 (khard sorts with the locale),
COLUMNS=100, PYTHONHASHSEED=0, NO_COLOR=1. The config sets localize_dates = no, so dates are
ISO text and not in the locale's format.

Every query of `show` matches exactly one contact (a full UID): a query that matches several
contacts makes khard prompt, and with stdin at end of file the prompt repeats without end
(about 56 MB/s). So every call also has a timeout and a file-size limit on its output, and
only the first part of a very long output is printed.

Printed: stdout, stderr and the exit status. Masks: the temporary folder is written as
<PROBE> (no output shows it today). Nothing else varies: no read command prints a date that
depends on today, and the fixture's files have fixed UIDs and no REV.
"""
import os
import resource
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

FIXTURE = Path(__file__).resolve().parent.parent / "fixtures" / "fixture.sh"
PRIYA = "uid:a04783eb-c68f-470e-ac87-688d6e737581"    # Priya Natarajan (work, vCard 3.0)
PROBES = {
    # name: (arguments after `khard -c khard.conf`, fixture)
    "list": (["list"], "full"),
    "list-empty": (["list"], "empty"),
    "list-filter": (["list", "-a", "work", "-s", "first_name", "acme"], "full"),
    "list-parsable": (["list", "-p"], "full"),
    "list-fields": (["list", "-F", "name,organisations,birthday,uid", "acme"], "full"),
    "birthdays": (["birthdays"], "full"),
    "birthdays-parsable": (["birthdays", "-p"], "full"),
    "birthdays-work": (["birthdays", "-a", "work", "-d", "last_name"], "full"),
    "birthdays-empty": (["birthdays"], "empty"),
    "email": (["email"], "full"),
    "email-parsable": (["email", "-p"], "full"),
    "email-search": (["email", "acme"], "full"),
    "email-none": (["email", "-p", "nobodyxyz"], "full"),
    "phone": (["phone"], "full"),
    "phone-parsable": (["phone", "-p"], "full"),
    "phone-search": (["phone", "0118"], "full"),
    "phone-books": (["phone", "-a", "family,friends"], "full"),
    "postaddress": (["postaddress"], "full"),
    "show": (["show", PRIYA], "full"),
}
TIMEOUT = 60                 # seconds; a normal call takes well under 2 s
FSIZE = 16 * 1024 * 1024     # bytes per output file; the largest normal output is about 5 KB
SHOWN = 64 * 1024            # characters of one stream printed at most

name = sys.argv[1]
args, fixture = PROBES[name]
top = Path(tempfile.mkdtemp(prefix="probe-"))
for d in ("home", "config", "data", "cache"):
    (top / d).mkdir()
fx = top / "fx"
b = subprocess.run(["bash", str(FIXTURE), str(fx)], capture_output=True, text=True, stdin=subprocess.DEVNULL)
if b.returncode != 0:
    print("the fixture could not be built:\n" + b.stdout + b.stderr)
    sys.exit(96)
if fixture == "empty":
    for f in fx.glob("contacts/*/*.vcf"):
        f.unlink()

env = {k: v for k, v in os.environ.items() if not k.startswith("KHARD")}
env.update(HOME=str(top / "home"), XDG_CONFIG_HOME=str(top / "config"), XDG_DATA_HOME=str(top / "data"),
           XDG_CACHE_HOME=str(top / "cache"), TZ="UTC", LC_ALL="C.UTF-8", LANG="C.UTF-8", COLUMNS="100",
           PYTHONHASHSEED="0", NO_COLOR="1", TERM="dumb")
env.pop("LANGUAGE", None)
khard = shutil.which("khard", path=os.path.dirname(sys.executable) + os.pathsep + env.get("PATH", ""))
if khard is None:
    print("the `khard` console script is not installed")
    sys.exit(97)


def limit():
    resource.setrlimit(resource.RLIMIT_FSIZE, (FSIZE, FSIZE))


out, err = top / "stdout", top / "stderr"
with open(out, "wb") as o, open(err, "wb") as e:
    p = subprocess.Popen([khard, "-c", str(fx / "khard.conf"), *args], cwd=top, env=env,
                         stdin=subprocess.DEVNULL, stdout=o, stderr=e, preexec_fn=limit)
    try:
        code = p.wait(timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        p.kill()
        p.wait()
        code = "timeout"


def show(path):
    size = path.stat().st_size
    with open(path, "rb") as f:
        text = f.read(SHOWN).decode("utf-8", errors="replace")
    if size > SHOWN:
        text += f"\n<output cut: {size} bytes in all>\n"
    for form in sorted({str(top), str(top.resolve())}, key=len, reverse=True):
        text = text.replace(form, "<PROBE>")
    return text


print("--- stdout\n" + show(out) + "--- stderr\n" + show(err) + f"--- exit {code}")
shutil.rmtree(top, ignore_errors=True)
sys.exit(124 if code == "timeout" else 128 - code if code < 0 else code)

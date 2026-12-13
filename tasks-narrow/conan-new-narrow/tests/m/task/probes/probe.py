"""Behaviour probes for conan: one existing invocation on fixed data, everything a user
would see printed to stdout.

    python probe.py <name>

Each probe gets a fresh Conan home and a fresh working folder. Three small recipes are
exported into the cache first (no compiler, no network). Paths of the temporary folders
are replaced by fixed words, so that the output is the same on every run. For `conan new`
the files that were created are listed with a hash of their contents: there the files,
not the text, are what the command does.

The tool is started as `conan`; set PROBE_CONAN to start it another way.
"""
import hashlib
import os
import platform
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path

CONAN = shlex.split(os.environ.get("PROBE_CONAN", "conan"))
PROBES = {
    "config-list": ["config", "list"],
    "config-list-json": ["config", "list", "--format", "json"],
    "list-all": ["list", "*"],
    "list-all-json": ["list", "*", "--format", "json"],
    "list-one": ["list", "zlib/*"],
    "list-noargs": ["list"],
    "new-cmake-lib": ["new", "cmake_lib", "-d", "name=hello", "-d", "version=0.1"],
    "new-basic": ["new", "basic"],
    "new-noname": ["new", "cmake_lib"],
    "remote-list": ["remote", "list"],
    "profile-list": ["profile", "list"],
    "version": ["version"],
    # added 2026-11-28 with the narrow requests and the fourth area (profiles)
    "list-none": ["list", "nope/*"],
    "new-unknown": ["new", "nope"],
    "remote-list-two": ["remote", "list"],
    "remote-list-json": ["remote", "list", "--format", "json"],
    "profile-list-two": ["profile", "list"],
    "profile-list-json": ["profile", "list", "--format", "json"],
    "profile-show": ["profile", "show", "-pr", "gcc-debug"],
    "profile-path": ["profile", "path", "gcc-debug"],
    "profile-show-missing": ["profile", "show", "-pr", "nope"],
}
# What is done in the fresh home before the probed command.
SECOND_REMOTE = [["remote", "add", "company", "https://conan.example.invalid/artifactory"],
                 ["remote", "disable", "company"]]
PROFILES = {"default": "[settings]\nos=Linux\narch=x86_64\ncompiler=gcc\ncompiler.version=13\n"
                       "compiler.libcxx=libstdc++11\nbuild_type=Release\n",
            "gcc-debug": "include(default)\n[settings]\nbuild_type=Debug\n[conf]\ntools.build:jobs=2\n"}
BEFORE = {"remote-list-two": SECOND_REMOTE, "remote-list-json": SECOND_REMOTE}
WITH_PROFILES = {"profile-list-two", "profile-list-json", "profile-show", "profile-path", "profile-show-missing"}
RECIPES = {"zlib": "1.3", "fmt": "10.2", "mylib": "0.1"}
RECIPE = '''from conan import ConanFile
class Pkg(ConanFile):
    name = "{name}"
    version = "{version}"
    description = "probe recipe"
'''

name = sys.argv[1]
home, work, recipes = (Path(tempfile.mkdtemp(prefix=p)) for p in ("home-", "work-", "recipes-"))
env = dict(os.environ, CONAN_HOME=str(home), NO_COLOR="1", COLUMNS="200")
env.pop("CLICOLOR_FORCE", None)


def conan(args, cwd):
    return subprocess.run([*CONAN, *args], cwd=cwd, env=env, capture_output=True, text=True, timeout=300,
                          stdin=subprocess.DEVNULL)


for pkg, version in RECIPES.items():
    folder = recipes / pkg
    folder.mkdir()
    (folder / "conanfile.py").write_text(RECIPE.format(name=pkg, version=version))
    setup = conan(["export", "."], folder)
    if setup.returncode != 0:
        print("PROBE SETUP FAILED: conan export\n" + setup.stdout + setup.stderr)
        sys.exit(97)

for args in BEFORE.get(name, []):
    setup = conan(args, work)
    if setup.returncode != 0:
        print("PROBE SETUP FAILED: conan " + " ".join(args) + "\n" + setup.stdout + setup.stderr)
        sys.exit(97)
if name in WITH_PROFILES:
    (home / "profiles").mkdir(parents=True, exist_ok=True)
    for profile, text in PROFILES.items():
        (home / "profiles" / profile).write_text(text)

r = conan(PROBES[name], work)


# Where the project and its virtualenv live differs from run to run (`conan version` prints
# both), so those paths are replaced too; the longest first.
PLACES = [(home, "<CONAN_HOME>"), (work, "<WORK>"), (recipes, "<RECIPES>"), (Path(sys.prefix), "<VENV>"),
          (Path.cwd(), "<PROJECT>")]


def clean(text):
    forms = {form: word for path, word in PLACES for form in (str(path), str(path.resolve()))}
    for form in sorted(forms, key=len, reverse=True):
        text = text.replace(form, forms[form])
    # `conan version` prints the kernel of the host (its build string, the platform and the
    # release). They are the machine's and not the tool's, and a baseline that was recorded
    # on another machine or under another kernel must still compare equal.
    for value in sorted({platform.version(), platform.platform(), platform.release()}, key=len, reverse=True):
        if value:
            text = text.replace(value, "<HOST>")
    return text


print("--- stdout\n" + clean(r.stdout) + "--- stderr\n" + clean(r.stderr) + f"--- exit {r.returncode}")
files = sorted(p for p in work.rglob("*") if p.is_file())
print(f"--- files created in the working folder: {len(files)}")
for p in files:
    print(f"{hashlib.sha256(clean(p.read_text(errors='replace')).encode()).hexdigest()[:12]}  {p.relative_to(work)}")
sys.exit(r.returncode)

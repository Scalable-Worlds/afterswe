"""Print the public surface of any command-line tool as a JSON list, read from its own help.

    python help_surface.py <command> [<arg> ...]        e.g.  help_surface.py notebooklm
                                                              help_surface.py python -m pkg

Every command and option (by its longest name), as "path to command --option", found by
running `<command> ... --help` and following the subcommands it lists. Unlike
click_surface.py this does not look inside the program, so it works for any language and
any argument-parsing library whose help follows the common layouts (click, Typer, argparse,
cobra, clap). It sees what a user sees: an option hidden from the help is not surface.
Positional arguments are listed as "<name>" where the help presents them (a section of
their own, or click's usage line).

Also read: cobra's command groups (headings the program chooses, after "Usage:", in a help that
ends with cobra's footer); Go's flag package, which prints the usage text to stdout and the flag
list to stderr and indents descriptions with a tab; and click-default-group's default command,
listed as "name*"; and commander's commands with aliases, listed as "name|alias".
Tests: harness/test_help_surface.py.
"""

import json
import os
import re
import subprocess
import sys

MAX_CALLS, MAX_DEPTH = 400, 5
# A heading that announces subcommands: "Commands:", "Available Commands:", "Consumer commands",
# argparse's "positional arguments:".
SECTION = re.compile(r"^\W*((?:[A-Za-z-]+ ){0,2}commands?|subcommands|positional arguments)\s*:?\W*$", re.I)
BOX = str.maketrans("", "", "│┃║╭╮╰╯─━┌┐└┘|")
# cobra's last help line, and its sections that hold no commands (its command groups have
# headings the program chooses: "Working With Issues:").
COBRA_FOOTER = re.compile(r'^Use ".+ \[command\] --help" for more information about a command\.$', re.M)
COBRA_OTHER_SECTIONS = {"usage", "flags", "global flags", "aliases", "examples", "additional help topics"}
# commander: "  task|tasks [options] [taskId]   description" in its Commands section.
COMMANDER_ALIASES = re.compile(r"^ {1,8}([a-z0-9][\w:.-]*)(?:\|[a-z0-9][\w:.-]*)+(?=\s|$)")


def help_text(argv):
    env = dict(os.environ, NO_COLOR="1", TERM="dumb", COLUMNS="200", LINES="50", PAGER="cat")
    try:
        r = subprocess.run([*argv, "--help"], capture_output=True, text=True, timeout=180, env=env,
                           stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired):
        return ""
    text = r.stdout if r.stdout.strip() else r.stderr
    # Go's flag package writes the usage text to stdout and the flag list to stderr: when stdout
    # lists no option and stderr does, the flag list belongs to this help too.
    if r.stdout.strip() and r.stderr.strip() and not options(r.stdout) and options(r.stderr):
        text = r.stdout + "\n" + r.stderr
    return re.sub(r"\x1b\[[0-9;]*m", "", text)


def options(text):
    found = set()
    for line in text.splitlines():
        line = line.translate(BOX)
        # Typer marks a required option with "*" in front of it.
        m = re.match(r"^\s{0,12}(?:\*\s+)?(-{1,2}[A-Za-z0-9][\w-]*(?:[ =,/|]+(?:\[?[A-Z_<\[][^\s,]*\s*,?\s*)?-{1,2}[A-Za-z0-9][\w-]*)*)", line)
        if not m:
            continue
        # "--wait / --no-wait" is one on/off option: name it by its positive form, as click does.
        positive = re.split(r"\s*/\s*", m.group(1))[0]
        names = re.findall(r"(?<![\w-])-{1,2}[A-Za-z0-9][\w-]*", positive)
        if names:
            found.add(max(names, key=len))
    return found


OPTION_LINE = re.compile(r"^\s{0,12}(?:\*\s+)?(-{1,2}[A-Za-z0-9][\w-]*)")
VALUE = r"[A-Za-z0-9][\w.+-]*"


def values(text):
    """The values an option lists as its choices, as "--option=value".

    A new value of an existing option (one more --format) is a new way to call the tool, and
    neither a new option nor a changed output shows it. Read from the option's own lines:
    "{a,b,c}" (argparse), "[a|b|c]" (click, cobra), "[possible values: a, b]" and the list
    under "Possible values:" (clap), and "format: a, b, c" in the description (conan).
    Values that a help text only mentions in running prose are not found.
    """
    found, name, block = set(), None, []

    def flush():
        if not name or not block:
            return
        body = " ".join(block)
        got = []
        for m in re.finditer(r"(?<![\w./$}])\{(%s(?:,\s*%s)+)\}(?![\w.{])" % (VALUE, VALUE), body):
            got += re.split(r",\s*", m.group(1))
        for m in re.finditer(r"\[(%s(?:\|%s)+)\]" % (VALUE, VALUE), body):
            got += m.group(1).split("|")
        for m in re.finditer(r"\[possible values:\s*([^\]]+)\]", body, re.I):
            got += re.split(r",\s*", m.group(1).strip())
        for m in re.finditer(r"\[choices:\s*([^\]]+)\]", body, re.I):      # yargs: [choices: "", "text", "json"]
            got += [v.strip().strip('"\'') for v in m.group(1).split(",")]
        for m in re.finditer(r"\bformats?:\s+(%s(?:,\s*%s)*)" % (VALUE, VALUE), body, re.I):
            got += re.split(r",\s*", m.group(1))
        got += [m.group(1) for line in block for m in [re.match(r"^\s*-\s+(%s)(?::|\s*$)" % VALUE, line)] if m and bullets[0]]
        for v in got:
            if v and not v.isupper():
                found.add(f"{name}={v}")

    bullets = [False]
    for raw in text.splitlines():
        line = raw.translate(BOX).rstrip()
        m = OPTION_LINE.match(line)
        if m:
            flush()
            names = re.findall(r"(?<![\w-])-{1,2}[A-Za-z0-9][\w-]*", re.split(r"\s{2,}", line.strip(), maxsplit=1)[0])
            # the untranslated line: BOX turns "|" into a space, and "[a|b|c]" needs it
            name, block, bullets[0] = max(names or [m.group(1)], key=len), [raw.rstrip()], False
        elif name and line.strip() and line.startswith(" "):
            if re.match(r"^\s*possible values:\s*$", line, re.I):
                bullets[0] = True
            block.append(raw.rstrip())
        elif not line.strip():
            if not bullets[0]:
                block.append("")
        else:
            flush()
            name, block = None, []
    flush()
    return found


def cobra_group(line, text):
    """A heading of one of cobra's command groups ("Working With Issues:"): any capitalised heading at
    the left margin, in a help text that ends with cobra's own footer, other than cobra's sections
    that hold no commands. Only headings after "Usage:" count (the caller checks): cobra prints its
    groups there, while a command's long description before it may have headings of its own."""
    return (not line[:1].isspace() and re.fullmatch(r"[A-Z][\w &/,.'()-]*:", line.strip()) is not None
            and line.strip()[:-1].lower() not in COBRA_OTHER_SECTIONS and COBRA_FOOTER.search(text) is not None)


# argparse with a metavar on its subparsers (khard: metavar="SUBCOMMAND") prints no "{a,b,c}" group:
# a line that holds only the metavar, then one line per subcommand two columns deeper, its aliases
# in parentheses ("    list (ls)           list all contacts"), long help on the next lines.
METAVAR_LINE = re.compile(r"^(\s+)[A-Z][A-Z0-9_]*$")
METAVAR_CHOICE = r"^{indent}([a-z0-9][\w-]*)(?: \([\w, -]+\))?(?:\s{{2,}}\S.*)?$"


def metavar_group(lines, i):
    """If lines[i] is a lone metavar line followed by its subcommands, return their indent."""
    m = METAVAR_LINE.match(lines[i])
    if not m:
        return None
    indent = " " * (len(m.group(1)) + 2)
    following = next((l for l in lines[i + 1:] if l.strip()), "")
    return indent if re.match(METAVAR_CHOICE.format(indent=indent), following) else None


def subcommands(text):
    found, inside, braces_only, found_in_braces = [], False, False, set()
    after_usage = False
    metavar_indent = None
    lines = [raw.translate(BOX).rstrip() for raw in text.splitlines()]
    for i, raw in enumerate(text.splitlines()):
        line = raw.translate(BOX).rstrip()
        if not line.strip():
            continue
        after_usage = after_usage or line == "Usage:"
        if (SECTION.match(line.strip()) and not line.strip().startswith("-")) or (after_usage and cobra_group(line, text)):
            # argparse lists subcommands and plain positional arguments under one heading;
            # only the "{a,b,c}" group there names subcommands.
            inside, braces_only = True, line.strip().lower().startswith("positional")
            metavar_indent = None
            m = re.search(r"\{([\w,-]+)\}", line)          # argparse: "{a,b,c}" on the heading line
            if m:
                found += m.group(1).split(",")
                found_in_braces.update(m.group(1).split(","))
            continue
        if inside and braces_only and metavar_indent is None:
            metavar_indent = metavar_group(lines, i)
            if metavar_indent is not None:
                continue
        if inside and metavar_indent is not None:
            m = re.match(METAVAR_CHOICE.format(indent=metavar_indent), line)
            if m:
                found.append(m.group(1))
                continue
            if line.startswith(metavar_indent + " "):     # the long help of a subcommand
                continue
            metavar_indent = None
        if inside:
            m = re.match(r"^\s+\{([\w,-]+)\}", line)         # argparse: "  {a,b,c}"
            if m:
                found += m.group(1).split(",")
                found_in_braces.update(m.group(1).split(","))
                continue
            if line.startswith("\t"):          # Go's flag package indents descriptions with a tab
                continue
            # commander lists a command with its aliases as "task|tasks"; read from the raw line,
            # since BOX removes "|". The entry is the command's name, the first of them.
            m = COMMANDER_ALIASES.match(raw)
            if m:
                found.append(m.group(1))
                continue
            # Usually indented; some tools (conan) list their commands at the left margin.
            # click-default-group marks its default command with "*" ("query*").
            m = re.match(r"^\s{0,8}([a-z0-9][\w:.-]*)\*?(?:,\s*[\w-]+)*(?:\s[<\[][^\s]*)*(?:\s{2,}.*|\s[A-Z].*|\s*)$", line)   # one space when the name fills its column
            if m and (not braces_only or m.group(1) in found_in_braces):
                found.append(m.group(1))
                continue
            if not line.startswith(" "):      # an indented line that is no entry continues a description
                inside = False
    return [c for c in dict.fromkeys(found) if c != "help"]


def positionals(text, commands):
    """Positional arguments, as far as help texts present them: argparse and clap list them
    in a section of their own, Typer in an "Arguments" box, click only in the usage line."""
    found, inside = [], False
    lines = [raw.translate(BOX).rstrip() for raw in text.splitlines()]
    for i, raw in enumerate(text.splitlines()):
        line = lines[i]
        if not line.strip():
            continue
        if inside and metavar_group(lines, i) is not None:     # names a subcommand group, not an argument
            continue
        if re.match(r"^\W*(positional arguments|arguments)\s*:?\W*$", line.strip(), re.I):
            inside = True
            continue
        if "╭" in raw or "╰" in raw:               # the border of another Typer box ends the section
            inside = False
            continue
        if inside:
            m = re.match(r"^\s{1,8}(?:\*\s+)?[\[<]?([A-Za-z_][\w-]*)[\]>]?(?:\.\.\.)?(?:\s{2,}.*|\s*)$", line)
            if m and "{" not in line:
                found.append(m.group(1))
            elif not line.startswith(" "):
                inside = False
    usage = re.search(r"^\s*usage:\s*(.*)$", text, re.I | re.M)
    if usage and not found and "[OPTIONS]" in usage.group(1):
        # click: "Usage: tool cmd [OPTIONS] NOTEBOOK_ID [SOURCE]..." (argparse puts the
        # options' own placeholders on this line, so only what follows [OPTIONS] counts)
        for token in re.findall(r"\[?([A-Z][A-Z0-9_]+)\]?(?:\.\.\.)?", usage.group(1).split("[OPTIONS]", 1)[1]):
            if token not in ("OPTIONS", "COMMAND", "ARGS", "COMMAND1", "FLAGS"):
                found.append(token)
    taken = {c.lower().replace("-", "_") for c in commands}
    return [f for f in dict.fromkeys(x.lower().replace("-", "_") for x in found) if f not in taken]


def walk(argv, path, out, calls, depth=0, seen=None, inherited=frozenset()):
    seen = seen if seen is not None else set()
    if calls[0] >= MAX_CALLS or depth > MAX_DEPTH:
        return
    calls[0] += 1
    text = help_text(argv)
    if not text.strip() or text in seen:     # no help, or a subcommand that only repeats its parent's
        return
    seen.add(text)
    # cobra repeats the root's options under every subcommand ("Global Flags"); an option the
    # parent already lists is the same option, not one more.
    own = options(text) - inherited
    for opt in own:
        out.add(f"{path} {opt}".strip())
    for value in values(text):
        if value.split("=", 1)[0] in own:
            out.add(f"{path} {value}".strip())
    commands = subcommands(text)
    for name in positionals(text, set(commands)):
        out.add(f"{path} <{name}>".strip())
    for name in commands:
        out.add(f"{path} {name}".strip())
        walk([*argv, name], f"{path} {name}".strip(), out, calls, depth + 1, seen, inherited | own)


if __name__ == "__main__":
    surface, calls = set(), [0]
    walk(sys.argv[1:], "", surface, calls)
    if not surface:
        sys.exit("empty surface: the tool printed no help that could be read")
    print(json.dumps(sorted(surface)))

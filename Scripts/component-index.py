#!/usr/bin/env python3
"""The component index, made from the compiled examples in Examples/Components.

  Scripts/component-index.py            write the index: the reference page, the README's table of families,
                                        the Catalog's copy and the list of examples that the tests draw
  Scripts/component-index.py --check    fail when one of them is out of date, when a public component or
                                        modifier has no entry, or when an entry names something that isn't there
  Scripts/component-index.py --check --symbols DIR
                                        the same, with the names from a symbol graph instead of the source files

Each file in Examples/Components is one family. It starts with a comment: the family's name, then how to
choose among its members, then "See also:" with members of other families. Each entry is a comment

  // LumenBanner                 the component, or several names for one thing: // .lumenPlain, LumenPlainButtonStyle
  // Part of: LumenNoticeStack   only when it makes sense inside another one
  // For: What it is for, as a sentence.
  // Instead: What to use for something close to it.
  // Shown: Toolbar, States & Rows

followed by a struct whose stored properties and body are the code that people copy. An entry that is part of
another one may leave the struct out. Helper functions at the end of the file are not shown.
"""
import json, re, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXAMPLES = ROOT / "Examples/Components"
PAGE = ROOT / "Docs/reference/components.md"
README = ROOT / "README.md"
README_START, README_END = "<!-- Scripts/component-index.py writes this table. -->\n", "<!-- End of the table. -->\n"
RESOURCE = ROOT / "Sources/LumenCatalog/Resources/components.json"
EXAMPLE_LIST = EXAMPLES / "ComponentExampleList.swift"
NOT_FAMILIES = {EXAMPLE_LIST.name}
# The order of the page: windows first, then what is in them, then what holds everywhere.
FAMILIES = ["Windows", "Welcome and About", "Splits and Panels", "Tabs", "Toolbars", "Sidebars", "Inspectors",
            "Lists and Tables", "Notices", "Status and Progress", "Buttons", "Choices", "Entry", "Pickers",
            "Settings", "Forms and Sheets", "Search and Commands", "Menus and Popovers", "Text and Labels",
            "Icons", "Charts", "Code and Logs", "Debugging", "Comparing Versions", "Themes", "Depth and Motion",
            "Layout Rules"]
# What a component can be. The modules are the ones an app draws with.
MODULES = ["LumenUI", "LumenIntents"]
PROTOCOLS = {"View", "ViewModifier", "ButtonStyle", "PrimitiveButtonStyle", "ToggleStyle", "NSViewRepresentable",
             "NSViewControllerRepresentable", "Commands"}
EXTENDED = {"View", "Scene", "ToolbarContent", "ToolbarItem", "ButtonStyle", "PrimitiveButtonStyle", "ToggleStyle",
            "ShapeStyle"}
NAME = r"(?:Lumen\w+|\.lumen\w*)"
WIDTH = 100
problems: list[str] = []


def problem(where, text):
    problems.append(f"{where}: {text}")


# MARK: What the library offers

def public_names_from_sources() -> set[str]:
    names = set()
    for module in MODULES:
        for path in sorted((ROOT / "Sources" / module).rglob("*.swift")):
            text = path.read_text()
            for name, inherited in re.findall(
                    r"^public (?:final )?(?:struct|class|enum|actor) (Lumen\w+)(?:<[^{]*?>)?\s*:\s*([^{]+?)\s*(?:where [^{]+)?\{", text, re.M):
                if PROTOCOLS & set(re.findall(r"\w+", inherited)):
                    names.add(name)
            for name, inherited in re.findall(r"^(?:public )?extension (Lumen\w+)\s*:\s*([^{]+?)\s*(?:where [^{]+)?\{", text, re.M):
                if PROTOCOLS & set(re.findall(r"\w+", inherited)) and re.search(rf"^public (?:final )?(?:struct|class|enum) {name}\b", text, re.M):
                    names.add(name)
            # The members of a public extension are public, those of a plain one only when they say so.
            for is_public, extended, body in re.findall(r"^(public )?extension (\w+)[^{\n]*\{\n(.*?)^\}", text, re.M | re.S):
                if extended not in EXTENDED:
                    continue
                for access, name in re.findall(r"^    (?:@\w+(?:\([^)\n]*\))? )*((?:public |internal |private |fileprivate |package )?)(?:static )?(?:nonisolated )?(?:static )?(?:func|var) (lumen\w*)", body, re.M):
                    if access.strip() == "public" or (is_public and not access.strip()):
                        names.add("." + name)
    return names


def public_names_from_symbols(folder: Path) -> set[str]:
    names = set()
    for module in MODULES:
        for path in [folder / f"{module}.symbols.json", *folder.glob(f"{module}@*.symbols.json")]:
            graph = json.loads(path.read_text())
            by_id = {}
            for symbol in graph["symbols"]:
                parts = symbol["pathComponents"]
                if len(parts) == 1 and parts[0].startswith("Lumen"):
                    by_id[symbol["identifier"]["precise"]] = parts[0]
                elif len(parts) == 2 and parts[0] in EXTENDED and parts[1].startswith("lumen"):
                    names.add("." + parts[1].split("(")[0])
            for relation in graph["relationships"]:
                target = relation.get("targetFallback", relation["target"]).split(".")[-1]
                if relation["kind"] == "conformsTo" and relation["source"] in by_id and target in PROTOCOLS:
                    names.add(by_id[relation["source"]])
    return names


def catalog_places() -> set[str]:
    """The Catalog's pages and windows, by the names people see."""
    app = (ROOT / "Sources/LumenCatalog/LumenCatalogApp.swift").read_text()
    pages = app.split("enum CatalogPage", 1)[1].split("var id:", 1)[0]
    places = set(re.findall(r'\w+ = "([^"]+)"', pages))
    return places | set(re.findall(r'\bcase \w+ = "([^"]+)"', app.split("enum CatalogWindowPlace", 1)[1].split("}", 1)[0]
                                   if "enum CatalogWindowPlace" in app else ""))


# MARK: The examples

def read_family(path: Path) -> dict:
    lines = path.read_text().split("\n")
    where = path.name
    index = 0
    while index < len(lines) and (not lines[index].strip() or lines[index].startswith(("import ", "@testable "))):
        index += 1
    head = []
    while index < len(lines) and lines[index].startswith("//"):
        head.append(lines[index][2:].strip())
        index += 1
    if not head:
        problem(where, "starts without the family's name")
        return {"name": path.stem, "intro": "", "see": [], "entries": []}
    see = [name.strip() for line in head[1:] if line.startswith("See also:") for name in line[9:].split(",")]
    family = {"name": head[0], "intro": " ".join(line for line in head[1:] if not line.startswith("See also:")),
              "see": see, "entries": []}
    while index < len(lines):
        if not re.match(rf"// {NAME}(?:, {NAME})*$", lines[index]):
            index += 1
            continue
        start = index + 1
        entry = {"names": lines[index][3:].split(", "), "for": "", "instead": "", "part": "", "shown": [], "code": "", "example": ""}
        index += 1
        key = None
        while index < len(lines) and lines[index].startswith("// "):
            text = lines[index][3:].strip()
            found = re.match(r"(For|Instead|Part of|Shown): (.+)$", text)
            if found:
                key = {"For": "for", "Instead": "instead", "Part of": "part", "Shown": "shown"}[found[1]]
                entry[key] = found[2]
            elif key in ("for", "instead"):
                entry[key] += " " + text
            else:
                problem(f"{where}:{index + 1}", f"not one of For, Instead, Part of, Shown: {text}")
            index += 1
        entry["shown"] = [place.strip() for place in entry["shown"].split(",")] if entry["shown"] else []
        found = re.match(r"struct (\w+)\s*:\s*(\w+)", lines[index]) if index < len(lines) else None
        if found:
            block = []
            while index < len(lines):
                block.append(lines[index])
                index += 1
                if block[-1] == "}":
                    break
            entry["example"] = found[1] if found[2] == "View" else ""  # A scene or a menu can't be drawn in a test.
            entry["code"] = shown_code(block, f"{where}:{start}")
        entry["where"] = f"{where}:{start}"
        family["entries"].append(entry)
    return family


def shown_code(block: list[str], where: str) -> str:
    """The stored properties, then what is in the body, each moved to the left edge."""
    opening = next((i for i, line in enumerate(block) if re.match(r"    var body: some \w+ \{$", line)), None)
    if opening is None:
        problem(where, "the example has no `var body: some View {` on a line of its own")
        return ""
    closing = next((i for i in range(opening + 1, len(block)) if block[i] == "    }"), None)
    if closing is None or any(line.strip() for line in block[closing + 1:-1]):
        problem(where, "the body must be the last thing in the example")
        return ""
    before = [line[4:].rstrip() for line in block[1:opening]]
    if any(line.startswith("@ViewBuilder") for line in before):
        before = [line for line in before if not line.startswith("@ViewBuilder")]
    while before and not before[-1]:
        before.pop()
    body = [line[8:].rstrip() for line in block[opening + 1:closing]]
    code = "\n".join(before + ([""] if before else []) + body)
    for line in code.split("\n"):
        if len(line) > WIDTH:
            problem(where, f"a line of code is longer than {WIDTH} characters: {line.strip()[:60]}")
    return code


def check(families: list[dict], known: set[str]) -> None:
    listed: dict[str, str] = {}
    places = catalog_places()
    everything = "\n".join(p.read_text() for m in ["LumenUI", "LumenTokens", "LumenIntents", "LumenConformance"]
                           for p in (ROOT / "Sources" / m).rglob("*.swift"))
    words = set(re.findall(r"\w+", everything))
    for family in families:
        if family["name"] not in FAMILIES:
            problem(family["name"], "is not in the list of families in Scripts/component-index.py")
        if not family["intro"]:
            problem(family["name"], "says nothing about how to choose")
        texts = [(family["name"], family["intro"])]
        for name in family["see"]:
            if name not in known:
                problem(family["name"], f"see also names {name}, which isn't a public component")
        for entry in family["entries"]:
            where = f'{entry["where"]} {entry["names"][0]}'
            for name in entry["names"]:
                if name in listed:
                    problem(where, f"{name} is already in {listed[name]}")
                listed[name] = entry["where"]
                if name not in known:
                    problem(where, f"{name} isn't a public component or modifier")
            if not entry["for"].endswith(".") or len(entry["for"]) > 170:
                problem(where, "needs one sentence after For: (at most 170 characters, with a period)")
            if entry["instead"] and not entry["instead"].endswith("."):
                problem(where, "the text after Instead: needs a period")
            if entry["part"] and entry["part"] not in known and entry["part"].lstrip(".") not in words:
                problem(where, f'is part of {entry["part"]}, which isn\'t in the library')
            if not entry["code"] and not entry["part"]:
                problem(where, "has no example")
            if entry["code"] and not any(re.search(rf'\b{re.escape(n.lstrip("."))}\b', entry["code"]) for n in entry["names"]):
                problem(where, "its example doesn't use it")
            for place in entry["shown"]:
                if place not in places:
                    problem(where, f"the Catalog has no page or window named {place}")
            texts += [(where, entry["for"]), (where, entry["instead"])]
        for where, text in texts:
            for name in re.findall(r"`\.?(\w+)", text):
                if re.match(r"[Ll]umen", name) and name not in words:
                    problem(where, f"names {name}, which isn't in the library")
    for name in sorted(known - set(listed)):
        problem("no entry", name)


# MARK: What it writes

def anchor(heading: str) -> str:
    """The name GitHub gives a heading, for links to it."""
    return re.sub(r"[^\w\- ]", "", heading).strip().lower().replace(" ", "-")


def titles(entry: dict) -> str:
    return ", ".join(f"`{name}`" for name in entry["names"])


def page(families: list[dict]) -> str:
    count = sum(len(entry["names"]) for family in families for entry in family["entries"])
    out = ["# Component index", "",
           f"Every public view, control style and modifier of LumenUI and LumenIntents ({count}), by what it is for. "
           "Each family starts with how to choose among its members. The code is at the end of the page, and in the Catalog, "
           "where the same index has a search field and a Copy button (⌘K, then a name).", "",
           "`Scripts/component-index.py` writes this page from the compiled examples in `Examples/Components`.", "",
           "| Family | How to choose |", "|---|---|"]
    out += [f'| [{f["name"]}](#{anchor(f["name"])}) | {f["intro"]} |' for f in families]
    headings = {name: titles(entry) for f in families for entry in f["entries"] for name in entry["names"]}
    has_code = {name for f in families for e in f["entries"] if e["code"] for name in e["names"]}

    def link(name: str) -> str:
        return f"[`{name}`](#{anchor(headings[name])})" if name in has_code else f"`{name}`"

    for f in families:
        out += ["", f'## {f["name"]}', "", f["intro"]]
        if f["see"]:
            out += ["", "See also: " + ", ".join(link(name) for name in f["see"]) + "."]
        out += ["", "| Component | Use it for | Instead | In the Catalog |", "|---|---|---|---|"]
        for e in f["entries"]:
            names = ", ".join(link(name) for name in e["names"])
            part = f' Part of {link(e["part"])}.' if e["part"] else ""
            out.append(f'| {names} | {e["for"]}{part} | {e["instead"]} | {", ".join(e["shown"])} |')
    out += ["", "## Code", "", "Each example compiles as the properties and the body of a view."]
    for f in families:
        for e in f["entries"]:
            if e["code"]:
                out += ["", f"### {titles(e)}", "", "```swift", e["code"], "```"]
    return "\n".join(out) + "\n"


def readme(families: list[dict]) -> str:
    """The README with a current table of the families between its two markers."""
    text = README.read_text()
    if text.count(README_START) != 1 or README_END not in text.split(README_START)[-1]:
        problem("README.md", f"needs the lines {README_START.strip()} and {README_END.strip()} around its table of components")
        return text
    before, rest = text.split(README_START)
    out = ["| Family | Among its components |", "|---|---|"]
    for f in families:
        names = [e["names"][0] for e in sorted(f["entries"], key=lambda e: e["part"] != "")]  # The parts of others last.
        more = len(names) - 5
        out.append(f'| [{f["name"]}]({PAGE.relative_to(ROOT)}#{anchor(f["name"])}) | ' + ", ".join(f"`{n}`" for n in names[:5])
                   + (f", {more} more" if more > 0 else "") + " |")
    return before + README_START + "\n".join(out) + "\n" + README_END + rest.split(README_END, 1)[1]


def resource(families: list[dict]) -> str:
    keep = [{"name": f["name"], "intro": f["intro"], "see": f["see"],
             "entries": [{"names": e["names"], "use": e["for"], "instead": e["instead"], "part": e["part"],
                          "shown": e["shown"], "code": e["code"]} for e in f["entries"]]} for f in families]
    return json.dumps(keep, ensure_ascii=False, indent=1) + "\n"


def example_list(families: list[dict]) -> str:
    out = ["// Written by Scripts/component-index.py.", "import SwiftUI", "",
           "/// Every example of the index, so a test can draw each one.", "@MainActor let componentExamples: [(name: String, view: AnyView)] = ["]
    for f in families:
        out += [f'    ("{e["names"][0]}", AnyView({e["example"]}())),' for e in f["entries"] if e["example"]]
    return "\n".join(out + ["]", ""])


def main() -> int:
    arguments = sys.argv[1:]
    if any(a in ("-h", "--help") for a in arguments):
        print(__doc__)
        return 0
    symbols = None
    if "--symbols" in arguments:
        at = arguments.index("--symbols")
        if at + 1 >= len(arguments):
            sys.exit("error: --symbols needs a folder")
        symbols = Path(arguments[at + 1])
        if not (symbols / "LumenUI.symbols.json").exists():
            sys.exit(f"error: no symbol graph in {symbols}")
        del arguments[at:at + 2]
    checking = "--check" in arguments
    if [a for a in arguments if a != "--check"]:
        sys.exit(__doc__)
    families = [read_family(path) for path in sorted(EXAMPLES.glob("*.swift"))
                if path.name not in NOT_FAMILIES and not path.name.endswith("Tests.swift")]
    if not families:
        sys.exit(f"error: no examples in {EXAMPLES}")
    families.sort(key=lambda f: FAMILIES.index(f["name"]) if f["name"] in FAMILIES else 99)
    check(families, public_names_from_symbols(symbols) if symbols else public_names_from_sources())
    for path, text in [(PAGE, page(families)), (README, readme(families)), (RESOURCE, resource(families)),
                       (EXAMPLE_LIST, example_list(families))]:
        if checking:
            if not path.exists() or path.read_text() != text:
                problem(path.relative_to(ROOT), "is out of date; run Scripts/component-index.py")
        else:
            path.write_text(text)
    entries = sum(len(f["entries"]) for f in families)
    if problems:
        print(f"{len(problems)} problems in the component index:")
        print("\n".join("  " + p for p in problems))
        return 1
    print(f"The component index is complete: {entries} entries in {len(families)} families")
    return 0


sys.exit(main())

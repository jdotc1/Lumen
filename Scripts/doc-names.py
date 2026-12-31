#!/usr/bin/env python3
"""Fails when a document or a code comment names something that isn't in the code.

  Scripts/doc-names.py

It reads the README, the guides and the reference pages in Docs, and every comment in Sources. A name is
what stands in `backticks` or in a Swift code block:

  LumenThing, .lumenThing, LumenThing.part   has to be declared, and `part` has to be a member of LumenThing
  LumenThing(title:style:)                   each label has to be a parameter of one of its declarations
  toolbar.background                         has to be a theme role, or a chain of names in the code
  anyOtherName                               has to be a word in the code or in Apple's SDK
  LUMEN_SETTING                              has to be read by the code or a script
  Scripts/release.sh, [text](page.md#part)   has to be a file, and a heading in it

An inline name may also be one that the page's own code blocks use. A page that speaks of a name because it
doesn't exist says so in a comment, `<!-- not in the code: LumenThing -->`: that fails too, once the name
exists. The reference index has to link to every page. What the README offers has to be in the release that it
tells apps to use, or in its sentence "Not in <version>: …". The change log is not read: it records
what was so at the time of each release.
"""
import re, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAGES = [ROOT / "README.md", ROOT / "Design/symbols/README.md",
         *sorted(path for folder in ("Docs", "Docs/adoption", "Docs/reference") for path in (ROOT / folder).glob("*.md"))]
INDEX = ROOT / "Docs/reference/README.md"
# Names that a page mentions because they don't exist.
ABSENT = {str(page.relative_to(ROOT)): set(re.findall(r"\w+", " ".join(re.findall(r"<!-- not in the code: (.*?) -->", page.read_text()))))
          for page in PAGES}
# What every type has without declaring it.
INHERITED = {"self"}
# Words that are neither Lumen's code nor in the SDK's interfaces.
OTHER = {
    # Apple's command line tools, and names inside the files they write.
    "ictool", "iconutil", "AccentColor", "IconImageStack", "ISAppearanceTintable", "shouldGenerateSymbol",
    # AppKit's private classes, and the Swift names of its Objective-C methods.
    "NSTabBar", "NSTabBarTrackView", "NSTabButton", "drawBackground(in:)",
    # A debugger's command, and a corner radius that looks like a file.
    "mem", "radius.md",
}
SDK_FRAMEWORKS = ["SwiftUI", "SwiftUICore", "AppKit", "Foundation", "CoreGraphics", "CoreText", "AppIntents", "Charts",
                  "UniformTypeIdentifiers", "XCTest", "Combine", "Observation"]
problems: list[str] = []


def problem(where, text):
    if f"{where}: {text}" not in problems:
        problems.append(f"{where}: {text}")


# MARK: The code

LITERAL = re.compile(r'#+"(?:.|\n)*?"#+|"""(?:.|\n)*?"""|"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*(?:.|\n)*?\*/')
WORD = re.compile(r"[A-Za-z_]\w*")


def without_text(source: str) -> str:
    """The code with its comments and strings blanked."""
    return LITERAL.sub(lambda m: '""' if m.group().lstrip("#").startswith('"') else " ", source)


def text_without_comments(source: str) -> str:
    return LITERAL.sub(lambda m: " " if m.group().startswith("/") else m.group(), source)


def closing(text: str, start: int) -> int:
    """The index of the bracket that closes the one at `start`."""
    depth = 0
    for index in range(start, len(text)):
        if text[index] in "([{":
            depth += 1
        elif text[index] in ")]}":
            depth -= 1
            if depth == 0:
                return index
    return len(text)


def arguments(text: str) -> list[str]:
    """`a: 1, b(c, d), e` split at its own commas."""
    parts, depth, last = [], 0, 0
    for index, character in enumerate(text):
        depth += (character in "([{<") - (character in ")]}") - (character == ">" and text[index - 1] != "-")
        if character == "," and depth <= 0:
            parts.append(text[last:index])
            last = index + 1
    return [part for part in parts + [text[last:]] if part.strip()]


class Code:
    """What the Swift files declare: the members of each type, and the parameter labels of each name."""
    KEYWORD = re.compile(r"\b(struct|class|enum|actor|protocol|extension|func|var|let|case|init|typealias|associatedtype)\b|[{}]")

    def __init__(self, paths):
        self.members: dict[str, set[str]] = {"": set()}
        self.labels: dict[str, set[str]] = {}
        self.parents: dict[str, set[str]] = {}
        self.words: set[str] = set()
        self.strings: set[str] = set()
        for path in paths:
            source = path.read_text()
            self.strings.update(m.group()[1:-1] for m in LITERAL.finditer(source) if re.fullmatch(r'"[\w.-]+"', m.group()))
            text = without_text(source)
            self.words.update(WORD.findall(text))
            self.read(text)

    def read(self, text):
        scopes: list[str | None] = []  # a type's name, or None inside a body
        pending = None
        for match in self.KEYWORD.finditer(text):
            token, rest = match.group(), match.end()
            if token == "{":
                scopes.append(pending)
                pending = None
            elif token == "}":
                if scopes:
                    scopes.pop()
            elif token in ("struct", "class", "enum", "actor", "protocol", "extension"):
                name = re.match(r"\s+([A-Za-z_][\w.]*)([^{\n]*)", text[rest:rest + 400])
                if not name or name.group(1) in ("func", "var", "let", "init", "case", "override", "final", "private"):
                    continue
                pending = name.group(1).split(".")[-1]
                self.members.setdefault(pending, set())
                self.parents.setdefault(pending, set()).update(WORD.findall(name.group(2)))
                if token != "extension":
                    self.declare(scopes, pending)
            elif not scopes or scopes[-1] is not None:
                self.member(token, text, rest, scopes)

    def declare(self, scopes, name):
        if not scopes or scopes[-1] is not None:  # not a type inside a function's body
            self.members[scopes[-1] if scopes else ""].add(name)

    def member(self, token, text, rest, scopes):
        if token == "init":
            start = text.find("(", rest)
            if scopes and start >= 0:
                self.members[scopes[-1]].add("init")
                self.labels.setdefault(scopes[-1], set()).update(self.parameters(text, start))
        elif token == "case":
            line = text[rest:text.find("\n", rest)]
            for part in arguments(line):
                if name := re.match(r"\s*`?(\w+)`?\s*(\(.*)?", part):
                    self.declare(scopes, name.group(1))
                    if name.group(2):
                        self.labels.setdefault(name.group(1), set()).update(self.parameters(name.group(2), 0))
        elif name := re.match(r"\s+`?([A-Za-z_]\w*)`?", text[rest:rest + 200]):
            self.declare(scopes, name.group(1))
            if token == "func":
                start = text.find("(", rest)
                self.labels.setdefault(name.group(1), set()).update(self.parameters(text, start))
            elif token in ("var", "let"):  # `let a, b: CGFloat`
                line = text[rest:text.find("\n", rest)].split(":")[0]
                for other in re.findall(r",\s*(\w+)", line):
                    self.declare(scopes, other)

    @staticmethod
    def parameters(text, start) -> set[str]:
        inside = text[start + 1:closing(text, start)]
        return {m.group(1) for part in arguments(inside) if (m := re.match(r"\s*(?:@\w+(?:\([^)]*\))?\s+)*(\w+)[^:]*:", part))}

    def has(self, kind: str, name: str, seen=()) -> bool:
        """Whether `kind`, or a Lumen type or protocol that it adopts, declares `name`."""
        if name in self.members.get(kind, ()):
            return True
        return any(self.has(parent, name, (*seen, kind)) for parent in self.parents.get(kind, ())
                   if parent in self.members and parent != kind and parent not in seen)


def sdk_words() -> set[str]:
    sdk = Path(subprocess.run(["xcrun", "--show-sdk-path"], capture_output=True, text=True, check=True).stdout.strip())
    words = set()
    for name in SDK_FRAMEWORKS:
        for base in (sdk / "System/Library/Frameworks", sdk.parent.parent / "Library/Frameworks"):
            framework = base / f"{name}.framework"
            for path in [*framework.glob("Versions/Current/Modules/*.swiftmodule/arm64e-apple-macos.swiftinterface"),
                         *framework.glob("Versions/Current/Headers/*.h")]:
                words.update(WORD.findall(path.read_text(errors="replace")))
    if len(words) < 10_000:
        sys.exit("error: could not read Apple's SDK")
    return words


# MARK: The pages

def comments(path: Path):
    """Each run of comment lines in a Swift file, with the line it starts on."""
    block, start = [], 0
    for number, line in enumerate(path.read_text().split("\n") + [""], 1):
        text = line.strip()
        if text.startswith("//"):
            block, start = (block, start) if block else ([], number)
            block.append(re.sub(r"^///? ?", "", text))
        elif block:
            yield start, block
            block = []


def spans(lines: list[str]):
    """Each piece of code in a text: (line offset, code, the language of a block or None for inline code)."""
    fence, language, body = None, "", []
    for offset, line in enumerate(lines):
        if mark := re.match(r"\s*(```+)\s*(\w*)", line):
            if fence is None:
                fence, language, body = offset, mark.group(2), []
            else:
                yield fence + 1, "\n".join(body), language
                fence = None
            continue
        if fence is not None:
            body.append(line)
            continue
    # Inline code may wrap over a line, but not into another paragraph, list item or table row.
    part, start, inside = "", 0, False
    for offset, line in enumerate(lines + [""]):
        mark = re.match(r"\s*```+", line)
        if inside or mark or not line.strip() or re.match(r"\s*(?:[-*|#>]|\d+\.)\s?", line):
            for match in re.finditer(r"(?<!`)(`+)(?!`)(.+?)(?<!`)\1(?!`)", part, re.S):
                yield start + part.count("\n", 0, match.start()), re.sub(r"\s*\n\s*", " ", match.group(2).strip()), None
            part, start = "", offset
        if not inside and not mark:
            part += line + "\n"
        inside ^= bool(mark)


CHAIN = re.compile(r"(?<![\w.\-/$\"])(\.?)((?:Lumen|lumen)\w*)((?:\.\w+)*)(\()?")
FILE = re.compile(r"[\w+-]+\.(?:swift|py|sh|md)")


ENVIRONMENT = re.compile(r"\bLUMEN_[A-Z]+(?:_[A-Z]+)*\b")


def check_shell(where, code: str):
    """Variables and scripts, wherever they are written."""
    for name in ENVIRONMENT.findall(code):
        if name not in library.environment:
            problem(where, f"nothing reads {name}")
    for path in re.findall(r"(?<![\w/.-])Scripts/[\w.-]*\w", code):
        if not (ROOT / path).exists():
            problem(where, f"there is no {path}")


def check_names(where, code: str, absent: set[str]):
    """Lumen's own names in a piece of code."""
    for match in CHAIN.finditer(code):
        dot, first, rest, call = match.groups()
        parts = rest.split(".")[1:]
        if FILE.fullmatch(first + rest):
            if first + rest not in library.files:
                problem(where, f"there is no file {first}{rest}")
            continue
        if first == "lumen" or first in library.modules or code[match.end():match.end() + 1] == "-":
            if first == "lumen" and parts and not library.has_identifier("lumen" + rest):
                problem(where, f"`lumen{rest}` is not a theme, a symbol or an identifier")
            continue
        if first in absent:
            continue
        # A name that the block itself declares.
        if re.search(rf"\b(?:struct|class|enum|func|let|var|extension)\s+{first}\b", code) and not library.known(first):
            continue
        if not library.known(first):
            problem(where, f"`{dot}{first}` doesn't exist")
            continue
        owner, name = first, first
        for part in parts:
            if owner in library.code.members and not library.code.has(owner, part) and part not in INHERITED \
                    or part not in library.words:
                problem(where, f"`{owner}` has no `{part}`")
                break
            owner, name = part, part
        else:
            if call:
                check_labels(where, name, code[match.end():closing(code, match.end() - 1)])


def check_labels(where, name, inside):
    declared = library.code.labels.get(name)
    if declared is None:
        return
    signature = re.fullmatch(r"\s*((?:\w+:)+)\s*", inside)
    labels = signature.group(1).split(":")[:-1] if signature else \
        [m.group(1) for part in arguments(without_text(inside)) if (m := re.match(r"\s*(\w+)\s*:(?!:)", part))]
    for label in labels:
        if label != "_" and label not in declared:
            problem(where, f"`{name}` has no parameter `{label}:`")


def check_word(where, code: str, known: set[str]):
    """Everything else that is written as a name, a role or a path; `known` are the page's own names."""
    if re.search(r"[<>*…]|^https?:|^-", code) or code in OTHER or ENVIRONMENT.match(code):
        return
    if FILE.fullmatch(code):
        if code not in library.files and f'"{code}"' not in library.text:  # or one that the code writes
            problem(where, f"there is no file {code}")
        return
    if re.fullmatch(r"[\w-]+\.(?:png|json)", code):  # what a tool writes
        return
    if re.fullmatch(r"(?:Scripts|Docs|Sources|Tests|Examples|Design|\.github)/[\w./ -]+", code):
        path = code.split(" ")[0].rstrip("/.")
        if not (ROOT / path).exists():
            problem(where, f"`{path}` is not in the repository")
        return
    if role := re.fullmatch(r"([a-z]\w*)((?:\.\w+)+)", code):
        if code in library.roles or code in library.code.strings or any(
                code.startswith(start) and code[len(start):].isalnum() for start in library.role_starts):
            return
        if role.group(1) in library.role_groups and not all(part in library.words | library.sdk for part in code.split(".")):
            return problem(where, f"`{code}` is not a theme role")
    elif not re.fullmatch(r"[.@#]?[A-Za-z_]\w*(?:\.\w+)*(?:\((?:\w+:)*\))?", code):
        return
    for part in WORD.findall(code):
        if not any(part in names for names in (library.words, library.sdk, library.strings, known, OTHER)):
            problem(where, f"`{code}` is neither in the code nor in Apple's SDK")
            return


def slug(heading: str) -> str:
    text = re.sub(r"[`*]|\[([^\]]*)\]\([^)]*\)", lambda m: m.group(1) or "", heading).strip().lower()
    return re.sub(r"[^\w\- ]", "", text).replace(" ", "-")


def check_links(path: Path, lines: list[str]):
    for number, line in enumerate(lines, 1):
        for target in re.findall(r"\]\(([^)\s]+)\)", re.sub(r"`[^`]*`", "", line)):
            if re.match(r"\w+:", target):
                continue
            file, _, anchor = target.partition("#")
            page = (path.parent / file).resolve() if file else path
            where = f"{path.relative_to(ROOT)}:{number}"
            if not page.exists():
                problem(where, f"the link to {target} leads nowhere")
            elif anchor and page.suffix == ".md" and anchor not in {
                    slug(m) for m in re.findall(r"^#+ (.+)$", page.read_text(), re.M)}:
                problem(where, f"{page.name} has no heading #{anchor}")


def check_release(page: Path) -> str:
    """The Lumen names on the page against the release that it tells apps to use. Returns that release, or "" where
    this copy doesn't have its tag."""
    def git(*command): return subprocess.run(["git", *command], cwd=ROOT, capture_output=True, text=True).stdout
    names, text = re.compile(r"\b(?:[Ll]umen[A-Z]\w*|LUMEN_[A-Z_]*[A-Z]\b)"), page.read_text()
    version = re.search(r'from: "([^"]+)"', text).group(1)
    release = set(names.findall(git("grep", "-hE", "[Ll]umen[A-Z]|LUMEN_", f"v{version}", "--", "*.swift", "Scripts")
                                + git("ls-tree", "-r", "--name-only", f"v{version}")))
    if not release:
        return ""
    sentence = re.search(rf"^Not in {re.escape(version)}: .*?(?=\n\n)", text, re.S | re.M)
    listed = set(names.findall(sentence.group())) if sentence else set()
    offered = {name for name in names.findall(text) if library.known(name) or name in library.environment}
    for name in sorted(offered - release - listed):
        problem(page.name, f"offers `{name}`, which {version} doesn't have: add it to the sentence \"Not in {version}: …\"")
    for name in sorted(listed & release):
        problem(page.name, f"says that `{name}` is not in {version}, but it is")
    return version


def file_names() -> set[str]:
    """The names of the package's files: what git lists or, in a copy without git, all outside hidden folders."""
    listed = subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard"], cwd=ROOT, capture_output=True, text=True).stdout
    paths = map(Path, listed.splitlines()) if listed else (path.relative_to(ROOT) for path in ROOT.rglob("*") if path.is_file())
    return {path.name for path in paths if listed or not path.parts[0].startswith(".")}


class Library:
    def __init__(self):
        swift = [path for folder in ("Sources", "Examples", "Tests") for path in sorted((ROOT / folder).rglob("*.swift"))]
        self.code = Code([path for path in swift if ROOT / "Sources" in path.parents or ROOT / "Examples" in path.parents])
        self.modules = {path.name for folder in ("Sources", "Tests", "Examples") for path in (ROOT / folder).iterdir()} | {"Lumen"}
        self.sdk = sdk_words()
        self.words = self.code.words | set(WORD.findall("\n".join(
            without_text(path.read_text()) for path in swift if ROOT / "Tests" in path.parents)))
        others = [ROOT / "Package.swift", *(ROOT / "Scripts").iterdir(), *(ROOT / "Design/symbols").glob("*.py"),
                  *(ROOT / ".github").rglob("*.yml")]
        self.strings = {word for path in others if path.is_file() for word in WORD.findall(path.read_text(errors="replace"))}
        self.strings |= {word for path in swift for literal in LITERAL.findall(path.read_text())
                         if literal.lstrip("#").startswith('"') for word in WORD.findall(literal)}
        # Identifiers with dots: the names of Lumen's symbols, and strings such as "lumen.midnight". A string may
        # end in a value ("lumen.windowStructure.\\(kind)"), and the settings' keys start with the app's name.
        text = "\n".join(path.read_text(errors="replace") for path in [*swift, *others] if path.is_file())
        self.text = text_without_comments(text)
        self.identifiers = {path.stem for path in (ROOT / "Sources").rglob("*.symbolset")} | set(re.findall(r"\blumen(?:\.\w+)+", self.text))
        self.identifier_starts = set(re.findall(r'"(lumen\.[\w.]*)\\\(', text))
        self.environment = set(ENVIRONMENT.findall(self.text))
        self.role_starts = set(re.findall(r'"([a-z]\w*\.[\w.]*)\\\(', text))
        self.files = file_names()
        reference = (ROOT / "Docs/reference/token-reference.md").read_text()
        self.roles = set(re.findall(r"`([a-z]\w*(?:\.\w+)+)`", reference))
        self.role_groups = {role.split(".")[0] for role in self.roles}

    def known(self, name: str) -> bool:
        return name in self.words

    def has_identifier(self, name: str) -> bool:
        return name in self.identifiers or any((name + ".").startswith(start) for start in self.identifier_starts) \
            or re.search(rf'defaultsKeyPrefix\)\.{re.escape(name[6:])}\b', self.text) is not None


if __name__ == "__main__":
    if len(sys.argv) > 1:
        sys.exit(__doc__)
    library = Library()
    if len(library.code.members) < 100 or len(library.roles) < 50:
        sys.exit("error: could not read the code or the theme roles")
    texts = [(str(path.relative_to(ROOT)), 1, path.read_text().split("\n")) for path in PAGES]
    texts += [(str(path.relative_to(ROOT)), start, block) for path in sorted((ROOT / "Sources").rglob("*.swift"))
              for start, block in comments(path)]
    count = 0
    for name, start, lines in texts:
        absent, found = ABSENT.get(name, set()), list(spans(lines))
        own = {word for _, code, language in found if language == "swift" for word in WORD.findall(code)}
        for offset, code, language in found:
            count += 1
            where = f"{name}:{start + offset}"
            check_shell(where, code)
            if language in (None, "swift"):
                check_names(where, code, absent)
            if language is None and not re.search(r"\b[Ll]umen", code):
                check_word(where, code, own)
    for path in PAGES:
        check_links(path, path.read_text().split("\n"))
    linked = {(INDEX.parent / target).resolve() for target in re.findall(r"\]\(([^)#\s]+)", INDEX.read_text())}
    for page in PAGES:
        if page.parent.name in ("reference", "adoption") and page != INDEX and page not in linked:
            problem(INDEX.relative_to(ROOT), f"doesn't link to {page.relative_to(ROOT)}")
    for page, names in ABSENT.items():
        for name in names:
            if library.known(name):
                problem(page, f"says that `{name}` doesn't exist, but it does")
    release = check_release(ROOT / "README.md")
    print("\n".join(problems) or f"Every name exists: {count} in {len(PAGES)} pages and the comments in Sources. "
          + (f"The README fits {release}." if release else "The README's release was not compared: its tag is not here."))
    sys.exit(1 if problems else 0)

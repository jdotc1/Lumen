#!/usr/bin/env python3
"""Prints the declarations that were public at the baseline and that an app can no longer call, though they still exist.

  Scripts/api-hidden.py <baseline>

`swift package diagnose-api-breaking-changes` sees nothing there: it counts `package` declarations as part of the
interface. This compares the source: a line that lost `public`, or has `package` or `internal` in its place.
"""
import re, subprocess, sys

diff = subprocess.run(["git", "diff", "--unified=0", "--no-renames", sys.argv[1], "--", "Sources"],
                      check=True, capture_output=True, text=True).stdout.splitlines()
added = {re.sub(r"\b(package|internal) ", "", line[1:]).strip() for line in diff
         if line.startswith("+") and not re.search(r"\b(public|open) ", line)}
seen = set()
for line in diff:
    if not line.startswith("-") or not (match := re.search(r"\b(?:public|open) (?=.*\b(?:struct|enum|class|actor|protocol|"
                                                             r"typealias|extension|func|var|let|init|case|macro)\b)", line)): continue
    was = line[1:].strip()
    if re.sub(r"\b(public|open) ", "", was) in added and was not in seen:
        seen.add(was)
        print("No longer public: " + was.rstrip(" {"))

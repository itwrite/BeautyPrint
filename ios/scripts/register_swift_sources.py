#!/usr/bin/env python3
from __future__ import annotations
import hashlib, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "BeautyPrintAI.xcodeproj" / "project.pbxproj"
SOURCE_ROOT = ROOT / "BeautyPrintAI"
CORE_GROUP = "16AFB656A0D845CC8EA5864C"
FEATURES_GROUP = "8D2CBA2B9BE5429D8BBA1DDA"
SOURCES_PHASE = "76CCC9360CCA4E89A21A2A3D"
NL = chr(10)
TAB = chr(9)
def oid(label: str) -> str:
    return hashlib.md5(("beautyprint:" + label).encode()).hexdigest().upper()[:24]
def main() -> int:
    text = PROJECT.read_text()
    had_team = "DEVELOPMENT_TEAM" in text
    swift_files = sorted(p for p in SOURCE_ROOT.rglob("*.swift") if "/Tests/" not in p.as_posix())
    existing_names = set(re.findall(r"path = ([A-Za-z0-9_+]+\.swift);", text))
    missing = []
    for path in swift_files:
        rel = path.relative_to(SOURCE_ROOT).as_posix()
        if path.name not in existing_names:
            missing.append((rel, path.name))
    print("missing:", [m[0] for m in missing])
    if not missing:
        print("no new swift files to register")
        return 0
    storage_group = oid("group:Core/Storage")
    photo_group = oid("group:Features/PhotoCapture")
    build_entries = [(rel, name, oid("file:"+rel), oid("build:"+rel)) for rel, name in missing]
    bf_lines = []
    fr_lines = []
    for _, name, fr, bf in build_entries:
        bf_lines.append(TAB*2 + bf + " /* " + name + " in Sources */ = {isa = PBXBuildFile; fileRef = " + fr + " /* " + name + " */; };" + NL)
        fr_lines.append(TAB*2 + fr + " /* " + name + " */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = " + name + "; sourceTree = \"<group>\"; };" + NL)
    text = text.replace("/* Begin PBXBuildFile section */" + NL, "/* Begin PBXBuildFile section */" + NL + "".join(bf_lines), 1)
    text = text.replace("/* Begin PBXFileReference section */" + NL, "/* Begin PBXFileReference section */" + NL + "".join(fr_lines), 1)
    storage_entries = [e for e in build_entries if e[0].startswith("Core/Storage/")]
    photo_entries = [e for e in build_entries if e[0].startswith("Features/PhotoCapture/")]
    def make_group(gid, name, path, entries):
        kids = "".join(TAB*4 + fr + " /* " + n + " */," + NL for _, n, fr, _ in entries)
        return (TAB*2 + gid + " /* " + name + " */ = {" + NL + TAB*3 + "isa = PBXGroup;" + NL + TAB*3 + "children = (" + NL + kids + TAB*3 + ");" + NL + TAB*3 + "path = " + path + ";" + NL + TAB*3 + "sourceTree = \"<group>\";" + NL + TAB*2 + "};" + NL)
    group_blob = ""
    if storage_entries and storage_group not in text:
        group_blob += make_group(storage_group, "Storage", "Storage", storage_entries)
    if photo_entries and photo_group not in text:
        group_blob += make_group(photo_group, "PhotoCapture", "PhotoCapture", photo_entries)
    if group_blob:
        text = text.replace("/* Begin PBXGroup section */" + NL, "/* Begin PBXGroup section */" + NL + group_blob, 1)
    def add_group_child(text_in, parent_id, parent_name, child_id, child_name):
        token = child_id + " /* " + child_name + " */"
        pattern = re.compile(r"(" + parent_id + r" /\* " + re.escape(parent_name) + r" \*/ = \{.*?children = \()(.*?)(\);)", re.S)
        m = pattern.search(text_in)
        if not m:
            print("warn: parent group", parent_name, "not found", file=sys.stderr)
            return text_in
        children = m.group(2)
        if token in children:
            return text_in
        new_children = children + ("" if children.endswith(NL) else NL) + TAB*4 + token + "," + NL
        return text_in[:m.start(2)] + new_children + text_in[m.end(2):]
    if storage_entries:
        text = add_group_child(text, CORE_GROUP, "Core", storage_group, "Storage")
    if photo_entries:
        text = add_group_child(text, FEATURES_GROUP, "Features", photo_group, "PhotoCapture")
    pattern = re.compile(r"(" + SOURCES_PHASE + r" /\* Sources \*/ = \{.*?files = \()(.*?)(\);)", re.S)
    m = pattern.search(text)
    if not m:
        print("Sources phase not found", file=sys.stderr)
        return 1
    files_block = m.group(2)
    additions = ""
    for _, name, fr, bf in build_entries:
        token = bf + " /* " + name + " in Sources */"
        if token not in files_block:
            additions += TAB*4 + token + "," + NL
    if additions:
        text = text[:m.start(2)] + files_block + additions + text[m.end(2):]
    if had_team and "DEVELOPMENT_TEAM" not in text:
        print("refusing: DEVELOPMENT_TEAM would be lost", file=sys.stderr)
        return 2
    PROJECT.write_text(text)
    print("updated", PROJECT, "with", len(build_entries), "files")
    for rel, *_ in build_entries:
        print(" +", rel)
    return 0
if __name__ == "__main__":
    raise SystemExit(main())

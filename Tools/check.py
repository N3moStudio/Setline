"""Dependency-free consistency check for the app resources and the Xcode target."""

from pathlib import Path
import json
import hashlib
import struct
import re
from xml.etree import ElementTree as XML

root = Path(__file__).resolve().parents[1]
assets = root / "Resources"
data = json.loads((assets / "catalog.json").read_text())
spec = [
    line
    for line in (root / "Tools/catalog.txt").read_text().splitlines()
    if line and not line.startswith("#")
]
assert len(spec) == len(data) == 507
art = {path.stem for path in (assets / "Art").glob("*.png")}
assert len(art) == len(data)
assert len({e["name"].casefold() for e in data}) == len(data)
assert {e["id"] for e in data} == art
assert {e["category"] for e in data} == {"Push", "Pull", "Legs", "Core", "Conditioning"}
assert len(set(e["equipment"] for e in data)) >= 30
icons = set()
for e, source in zip(data, spec):
    k = e["id"]
    assert re.fullmatch("[a-z0-9-]+", k), k
    assert source.split("|")[1] == e["name"]
    assert e["name"] not in e["aliases"]
    assert e["target"] not in e.get("secondary", [])
    assert len(set(e.get("secondary", []))) == len(e.get("secondary", []))
    img = (assets / "Art" / f"{k}.png").read_bytes()
    assert img[:8] == b"\x89PNG\r\n\x1a\n"
    assert struct.unpack(">2I", img[16:24]) == (160, 160)
    digest = hashlib.sha256(img).digest()
    assert digest not in icons, k
    icons.add(digest)
assert all(e["aliases"] for e in data[:117])
project = (root / "Setline.xcodeproj/project.pbxproj").read_text()
for f in (root / "Sources").rglob("*.swift"):
    assert str(f.relative_to(root)) in project
    assert '"Programs"' not in f.read_text()
for name in ("Elsepin-MIT.txt", "Elsepin-Source-License.txt"):
    assert (assets / "Credits" / name).is_file()
for item in ("Resources/Art", "Resources/catalog.json", "Resources/Assets.xcassets", "Resources/Credits"):
    assert item in project
scheme = XML.parse(root / "Setline.xcodeproj/xcshareddata/xcschemes/Setline.xcscheme")
for item in scheme.iter("BuildableReference"):
    assert item.get("BlueprintIdentifier") in project
print(
    f"{len(data)} display names • {len(icons)} distinct icons • {len(set(e['equipment'] for e in data))} equipment and setting filters"
)

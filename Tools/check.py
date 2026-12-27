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
manifest = json.loads((assets / "Art" / "Exercises.json").read_text())
active = manifest["exercises"]
assert manifest["version"] == 1
assert len(active) == len({row["id"] for row in active}) == 451
assert len({row["name"].casefold() for row in active}) == len(active)
assert len({tuple(row["steps"]) for row in active}) == len(active)
assert all(3 <= len(row["steps"]) <= 6 and all(row["steps"]) for row in active)
assert all(len(row["mistakes"]) == len(set(row["mistakes"])) == 2 and
           all(tip.strip() and len(tip) <= 160 for tip in row["mistakes"]) for row in active)
alternatives = json.loads((assets / "Art" / "Alternatives.json").read_text())
names = {row["name"] for row in active}
assert all(len(group) == len(set(group)) >= 2 and set(group) <= names for group in alternatives)
assert all("picture" not in row for row in active)
active_ids = {row["id"] for row in active}
legacy_ids = {e["id"] for e in data}
assert len(legacy_ids - active_ids) == 206
assert art == legacy_ids | active_ids
assert len({e["name"].casefold() for e in data}) == len(data)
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
for k in sorted(art):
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
    f"{len(active)} current movements • {len(icons)} icons including archived exercises"
)

studio = assets / "Studio"
assert "Resources/Studio" in project
clips = json.loads((studio / "index.json").read_text())
by_id = {exercise["id"]: exercise for exercise in data}
assert [clip["id"] for clip in clips] == [row["id"] for row in active]
ids = {clip["id"] for clip in clips}
assert len(ids) == len(clips) and "flat-barbell-bench-press" in ids
for extension, field in (("jpg", "posterSHA256"), ("mp4", "videoSHA256")):
    assert {path.stem for path in studio.glob(f"*.{extension}")} == ids
    assert len({clip[field] for clip in clips}) == len(ids)
    for clip in clips:
        path = studio / (clip["id"] + "." + extension)
        assert hashlib.sha256(path.read_bytes()).hexdigest() == clip[field], path
for row, clip in zip(active, clips):
    key = clip["id"]
    original = by_id.get(key, row)
    assert clip["title"] == row["name"] and clip["name"] == original["name"], key
    for field in ("equipment", "metric"):
        assert original[field] == row[field] == clip[field], key
    assert clip["kind"] == "illustration" and clip["author"] == "N3mo Studio"
    assert clip["width"] == 640 and clip["height"] == 416
    assert clip["frame"] == 0 and clip["frames"] >= 24
    assert clip["rate"] == 24 and clip["duration"] == clip["frames"] / 24
print(f"{len(ids)} illustrated animations with matching posters and instructions")

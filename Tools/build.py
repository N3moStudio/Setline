"""Compile the checked-in movement library and its original icon set."""

import json
import re
from pathlib import Path
from multiprocessing import Pool
import cairosvg
from illustrate import draw

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Resources"
# Active icons come from the same articulated model as the exercise demo.
ACTIVE = {r["id"] for r in json.loads((OUT / "Art/Exercises.json").read_text())["exercises"]}
EQUIP = dict(
    bb="Barbell",
    db="Dumbbells",
    kb="Kettlebell",
    body="Bodyweight",
    land="Landmine",
    bar="Pull-up bar",
    parallel="Parallel bars",
    ball="Ball",
    bag="Heavy bag",
    pack="Backpack",
    bike="Stationary bike",
    pool="Pool",
    outdoor="Outdoors",
    wheel="Ab wheel",
    trap="Trap bar",
    cable="Cable",
    bench="Bench / box",
    ez="EZ-bar",
    smith="Smith machine",
    safety="Safety bar",
    sled="Sled",
    rope="Rope",
    plate="Plate",
    sand="Sandbag",
    tread="Treadmill",
    rings="Rings",
    slider="Sliders",
    erg="Rowing machine",
    ghd="GHD",
    machine="Machine",
    stairs="Stair climber",
    skier="Ski ergometer",
    band="Resistance band",
    yoke="Yoke",
    elliptical="Elliptical",
)
GROUP = dict(P="Push", T="Pull", L="Legs", C="Core", A="Conditioning")
LOG = dict(
    w="weightReps",
    r="reps",
    t="time",
    d="distanceTime",
    u="weightTime",
    x="weightDistance",
)


def compile_one(line):
    spec, display, *rest = line.split("|")
    category, muscle, kit, mode, pose = spec.split()
    key = re.sub("[^a-z0-9]+", "-", display.lower().replace("’", "")).strip("-")
    if key not in ACTIVE:
        vector = draw(category, kit, pose, display.lower())
        cairosvg.svg2png(
            bytestring=vector.encode(),
            output_width=160,
            output_height=160,
            write_to=str(OUT / "Art" / (key + ".png")),
        )
    aliases = [term.strip() for group in rest for term in group.split(",")]
    item = dict(
        id=key,
        name=display,
        category=GROUP[category],
        equipment=EQUIP[kit],
        target={"full": "Full body", "abs": "Abs", "quads": "Quads"}.get(
            muscle, muscle.title()
        ),
        metric=LOG[mode],
        aliases=aliases,
    )
    name = display.lower()
    if muscle == "chest" and any(term in name for term in ["press", "push-up", "dip"]):
        item["secondary"] = ["Shoulders", "Triceps"]
    elif muscle == "shoulders" and "press" in name:
        item["secondary"] = ["Triceps"]
    elif muscle == "back" and any(term in name for term in ["row", "pull-up", "pulldown", "chin-up"]):
        item["secondary"] = ["Biceps", "Lats"]
    elif category == "L" and muscle != "glutes":
        if any(term in name for term in ["squat", "lunge", "leg press"]):
            item["secondary"] = ["Glutes"]
        elif "deadlift" in name:
            item["secondary"] = ["Glutes", "Lower back"]
    return item


if __name__ == "__main__":
    (OUT / "Art").mkdir(exist_ok=True, parents=True)
    rows = (ROOT / "Tools/catalog.txt").read_text().splitlines()
    with Pool(4) as pool:
        data = pool.map(compile_one, [r for r in rows if r and not r.startswith("#")])
    assert len(set(r["id"] for r in data)) == len(data)
    (OUT / "catalog.json").write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    )
    print(f"Built {len(data)} exercises.")

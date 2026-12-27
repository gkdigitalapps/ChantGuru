#!/usr/bin/env python3
"""Static checks for the private Screen 1–3 checkpoint."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
base = root / "Content/Development/VishnuSahasranamam/Section01"
candidate = json.loads((base / "candidate-segments.json").read_text(encoding="utf-8"))
learning = json.loads((base / "learning-section.json").read_text(encoding="utf-8"))
slokas = [i for i in learning["items"] if i["kind"] == "sloka"]
flat = [p for i in learning["items"] for p in i["phrases"]]
checks = [
    ("private development only; no word timings or release claim",
     learning["developmentStatus"] == "accepted-for-private-development" and
     learning["wordTimingStatus"] == "not-aligned" and
     not candidate["audio"]["distributionRightsVerified"]),
    ("audio hash and identities are unchanged",
     learning["audioSHA256"] == candidate["audio"]["sha256"] and
     (learning["stotraId"], learning["sectionId"]) == (candidate["stotraId"], candidate["sectionId"])),
    ("all 89 segments referenced once in original order",
     [p["segmentIndex"] for p in flat] == list(range(89))),
    ("21 recorded slokas, book numbering skips confirmed omission only",
     [s["printedVerseNumber"] for s in slokas] == [i for i in range(1,23) if i != 6]
     and learning["omittedPrintedVerses"] == [6]),
    ("learning order is separate and contiguous",
     [s["learningOrder"] for s in slokas] == list(range(1,22))),
    ("opening words intentionally unresolved, all other text present",
     flat[0]["text"] is None and all(isinstance(p["text"], str) and p["text"].strip() for p in flat[1:])),
    ("four candidate padas per recorded sloka in this particular source",
     all(len(s["phrases"]) == 4 for s in slokas)),
    ("three speaker headings and two invocations retained",
     [i["kind"] for i in learning["items"] if i["kind"] != "sloka"] ==
     ["opening", "invocation", "speaker", "speaker", "speaker"]),
    ("learning groups partition the actual printed slokas in recorded order",
     [n for g in learning["groups"] for n in g["printedVerseNumbers"]] ==
     [s["printedVerseNumber"] for s in slokas]),
    ("Purva Pithika kept as one real learning group; no fabricated future sections",
     len(learning["groups"]) == 1 and learning["groups"][0]["id"] == "purva-pithika"),
    ("Xcode resource references include text and acoustic catalogue",
     "learning-section.json in Resources" in (root / "Apple/ChantGuru.xcodeproj/project.pbxproj").read_text()
     and "candidate-segments.json in Resources" in (root / "Apple/ChantGuru.xcodeproj/project.pbxproj").read_text()),
]
for name, ok in checks:
    print(f"{'PASS' if ok else 'FAIL'} | {name}")
print(f"CG03B static checks: {sum(bool(ok) for _,ok in checks)}/{len(checks)} PASS")
raise SystemExit(0 if all(ok for _,ok in checks) else 1)

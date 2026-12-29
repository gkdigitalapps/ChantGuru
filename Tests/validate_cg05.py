"""Cross-check the nine development lessons against the approved phrase fingerprints."""
import hashlib, json, sys
from pathlib import Path
root = Path(__file__).resolve().parents[1]
folder = root / "Content/Development/VishnuSahasranamam"
def read(name):
    return json.loads((folder / (name + ".json")).read_bytes())
def sha(data):
    return hashlib.sha256(data).hexdigest()
assert __debug__
audio = [read("Section01/candidate-segments")] + read("additional-audio-catalogue")
text = [read("Section01/learning-section")] + read("additional-learning-sections")
assert len(audio) == len(text) == 9
keys = set()
verses = []
expected = [
    "4c5fff1699eb2627a4f75cdb6774c77f833746baef9eaaaeb6129fd08cb37a97",
    "da4bceece9e25f7d48958ab6ca9d126f6160c40a62c96874ff11c5eab116f536",
    "94e5e914105df612752eb8d9c30af74e16de34918f8e46ef95141dbb62508554",
    "1f0cac94e5a156187eda891dd0b70c712281be62e5f52441a7196cb25830cc37",
    "75f631c03fd91735288cc89cd7359312aecf39d63ba1bd6381b8196b7f65d0ea",
    "ea8a214fae3cea3dfb0b88b1691041747b456a1915f49d7db688a346e53013e9",
    "756cc57611b494809ac678bbdaeae365fc54e4aca2d8284596bfca4e75b1f9b5",
    "4d8ddba330e49b362861dd3a5ee8a4cb50898523406a676d485fd28f655a03b8",
    "5ca38d30e17ba48b274494b11d3bf94a8f6d276f61425684bbef60ea12db00ca"
]
for i, (a, t) in enumerate(zip(audio, text), 1):
    assert a["sectionId"] == t["sectionId"] == f"section-{i:02}"
    assert a["stotraId"] == t["stotraId"] == "vishnu-sahasranamam"
    meta = a["audio"]
    assert not meta["distributionRightsVerified"] and meta["sha256"] == t["audioSHA256"]
    assert t["wordTimingStatus"] == "not-aligned" and t["developmentStatus"] == "accepted-for-private-development"
    assert meta["sha256"] not in keys
    keys.add(meta["sha256"])
    phrases = [p for item in t["items"] for p in item["phrases"]]
    segments = a["segments"]
    assert a["segmentCount"] == len(segments) == len(phrases) == [89,17,49,13,36,36,36,40,40][i-1]
    rows = []
    for n, (s, p) in enumerate(zip(segments, phrases)):
        assert s["index"] == p["segmentIndex"] == n
        assert s["segmentId"] == f"s{i:02}-a{n:03}"
        assert s["endMs"] > s["startMs"] >= 0
        if n:
            assert abs(segments[n-1]["endMs"] - s["startMs"] - meta["crossfadeMs"]) <= 1
        assert (i, n) == (1,0) or p["text"].strip()
        rows.append([s["segmentId"], s["startMs"], s["endMs"], p["text"]])
    assert segments[0]["startMs"] == 0 and segments[-1]["endMs"] == meta["decodedEditDurationMs"]
    assert sha(json.dumps(rows, separators=(",", ":")).encode()) == expected[i-1], f"Section {i} differs from approved text/timing"
    if i in (2,3):
        assert all(x["kind"] == "passage" and x["printedVerseNumber"] is None for x in t["items"])
    if i >= 4:
        verses.extend(x["printedVerseNumber"] for x in t["items"] if x["kind"] == "sloka")
    if len(sys.argv) > 1:
        data = (Path(sys.argv[1]) / f"teacher-section{i:02}.mp3").read_bytes()
        assert len(data) == meta["byteCount"] and sha(data) == meta["sha256"]
    print(f"PASS Section {i:02} | {len(rows)} phrases")
assert verses == list(range(1,51))
assert text[3]["items"][0]["phrases"][0]["text"] == "ఓం"
assert sum(a["segmentCount"] for a in audio) == 356
pbx = (root / "Apple/ChantGuru.xcodeproj/project.pbxproj").read_text()
for file in ("candidate-segments", "learning-section", "additional-audio-catalogue", "additional-learning-sections"):
    assert file + ".json in Resources" in pbx
print("CG05 PASS | 9 sections | 356 intervals | main slokas 1–50")

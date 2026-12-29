"""Cross-check the twenty development lessons against the approved phrase fingerprints."""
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
assert len(audio) == len(text) == 20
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
    "5ca38d30e17ba48b274494b11d3bf94a8f6d276f61425684bbef60ea12db00ca",
    "bd0180cd9d5f8ee97a53695d49cc403b7c8f949d16dbb80c695223a06465d073",
    "58ff4d98c17b54dc375771dada7c6e0ff13ffbf8b4e6f6290b366f0adedc7fd0",
    "01afb3f83cffd3e0b4169c4bc284e5c8ed146988bbdd7bcdd63cb3742406f956",
    "bb826f69482be02af06ff47c285e735f958b4787b63486a013118bf11e3feec8",
    "ec382f1469b4022c0bbd7a9ca8c9422cff164b9496e0759bfe436fb71977bb2d",
    "37ec5d49f60c095b2ecce7357c033956817e32afa4ddbea72dc06329bc0bb6a4",
    "bddfe3ac339497eba4b5382cddf34056c84c92c7aa7d82234b5f766d7fd390cd",
    "f1fb627e09d4cf5cd6198d258e9648922798e95011ae5333e2b160cfad3405e0",
    "9eb31571b10ebc22d533ea394b141e68fd180a46c3e083d1e33c8b5dacb82c57",
    "e85f890e8659421d19416ec0fb0bc18b43bf8423ae34ebbab4eb5fc74ec1459e",
    "6e143f4eed564041a2a8f23da52ecfb2c29182095a4c88317d1f3af7fe611949"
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
    assert a["segmentCount"] == len(segments) == len(phrases) == [89, 17, 49, 13, 36, 36, 36, 40, 40, 40, 40, 40, 40, 40, 33, 35, 40, 31, 27, 20][i-1]
    rows = []
    for n, (s, p) in enumerate(zip(segments, phrases)):
        assert s["index"] == p["segmentIndex"] == n
        assert s["segmentId"] == f"s{i:02}-a{n + (1 if i == 16 else 0):03}"
        assert s["endMs"] > s["startMs"] >= 0
        if n:
            assert abs(segments[n-1]["endMs"] - s["startMs"] - meta["crossfadeMs"]) <= 1
        assert (i, n) == (1,0) or p["text"].strip()
        rows.append([s["segmentId"], s["startMs"], s["endMs"], p["text"]])
    assert segments[0]["startMs"] == 0 and segments[-1]["endMs"] == meta["decodedEditDurationMs"]
    assert sha(json.dumps(rows, separators=(",", ":")).encode()) == expected[i-1], f"Section {i} differs from approved text/timing"
    if i in (2,3):
        assert all(x["kind"] == "passage" and x["printedVerseNumber"] is None for x in t["items"])
    if 4 <= i <= 15:
        verses.extend(x["printedVerseNumber"] for x in t["items"] if x["kind"] == "sloka")
    if len(sys.argv) > 1:
        data = (Path(sys.argv[1]) / f"teacher-section{i:02}.mp3").read_bytes()
        assert len(data) == meta["byteCount"] and sha(data) == meta["sha256"]
    print(f"PASS Section {i:02} | {len(rows)} phrases")
assert verses == list(range(1,109))
assert text[3]["items"][0]["phrases"][0]["text"] == "ఓం"
assert sum(a["segmentCount"] for a in audio) == 742
pbx = (root / "Apple/ChantGuru.xcodeproj/project.pbxproj").read_text()
for file in ("candidate-segments", "learning-section", "additional-audio-catalogue", "additional-learning-sections"):
    assert file + ".json in Resources" in pbx
print("CG06 PASS | 20 sections | 742 intervals | main slokas 1–108")

assert [n for t in text[15:] for n in t["groups"][0]["printedVerseNumbers"]] == list(range(1,34))
for i in range(10,21):
    j = read(f"AcceptedAlignments/Section{i:02}")
    a,t = audio[i-1],text[i-1]
    assert sha((folder/f"AcceptedAlignments/Section{i:02}.json").read_bytes()) == t["reviewSHA256"]
    assert j["audio"]["sha256"] == a["audio"]["sha256"]
    p = [p for item in t["items"] for p in item["phrases"]]
    for q,s,r in zip(j["phrases"],a["segments"],p):
        assert q["blockId"] == s["sourceBlockId"] == r["sourceBlockId"]
        assert (q["startMs"],q["endMs"],q["reviewText"]) == (s["startMs"],s["endMs"],r["text"])
assert audio[15]["segments"][0]["sourceBlockId"] == "S16-B02"
assert text[19]["items"][-1]["kind"] == "kshamapana"
print("Accepted records, missing teacher phrase, and Kshamapana verified.")

#!/usr/bin/env python3
"""Foundation integrity check. Does not verify pronunciation or lyric alignment."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
checks = []
def check(name, condition):
    checks.append((name, bool(condition)))
    print(("PASS" if condition else "FAIL") + " | " + name)

def run():
    candidate = ROOT / "Content/Development/VishnuSahasranamam/Section01/candidate-segments.json"
    schema_path = ROOT / "Shared/Schemas/section-manifest.schema.json"
    data = json.loads(candidate.read_text(encoding="utf-8"))
    schema = json.loads(schema_path.read_text(encoding="utf-8"))
    audio = data["audio"]
    seg = data["segments"]
    check("candidate schema version is 1", data["schemaVersion"] == 1)
    check("candidate is explicitly not verified", data["alignmentStatus"] == "acoustic-candidate" and data["transcriptStatus"] == "not-yet-verified")
    check("89 candidate segments, not 89 verses", data["segmentCount"] == len(seg) == 89)
    check("segment indices are contiguous", [x["index"] for x in seg] == list(range(89)))
    check("stable candidate IDs have expected shape and are unique", len({x["segmentId"] for x in seg}) == 89 and all(re.fullmatch(r"s01-a\d{3}", x["segmentId"]) for x in seg))
    check("opening invocation candidate only at index zero", seg[0]["kind"] == "opening-invocation-candidate" and all(x["kind"] == "teacher-phrase-candidate" for x in seg[1:]))
    check("every interval has positive duration and lies within edit timeline", all(0 <= x["startMs"] < x["endMs"] <= audio["decodedEditDurationMs"] for x in seg))
    check("start and end indices advance monotonically", all(a["startMs"] < b["startMs"] and a["endMs"] < b["endMs"] for a,b in zip(seg,seg[1:])))
    check("only expected 35 ms join overlap (rounding tolerance 1 ms)", all(abs(a["endMs"] - b["startMs"] - audio["crossfadeMs"]) <= 1 for a,b in zip(seg,seg[1:])))
    check("complete edited timeline covered", seg[0]["startMs"] == 0 and seg[-1]["endMs"] == audio["decodedEditDurationMs"])
    check("encoded duration agrees within 100 ms", abs(audio["containerDurationMs"] - audio["decodedEditDurationMs"]) <= 100)
    check("exact known teacher audio hash, bytes and duration", audio["sha256"] == "1ed6341f24f5c011ef921bb5ce31916dbe6b58bf8415dcb5f4307a0f0cff7a51" and audio["byteCount"] == 6493911 and audio["containerDurationMs"] == 270550)
    check("no candidate is verbally verified or includes transcript", all(x["verified"] is False and "text" not in x for x in seg))
    check("distribution rights not assumed", audio["distributionRightsVerified"] is False)
    check("verified section manifest contract version and gate", schema["properties"]["schemaVersion"]["const"] == 1 and schema["properties"]["alignmentStatus"]["const"] == "verified")
    check("word timing and standalone clip support null", all(any(y.get("type") == "null" for y in schema["properties"]["phrases"]["items"]["properties"]["tokens"]["items"]["properties"][k]["anyOf"]) for k in ("timing", "standaloneClip")))
    check("all core foundation documents present", all((ROOT / p).is_file() for p in ("README.md", "PROJECT_STATUS.md", "Documentation/PRODUCT_REQUIREMENTS.md", "Documentation/ARCHITECTURE.md", "Documentation/CONTENT_ALIGNMENT.md", "Documentation/ROADMAP.md", "Documentation/DECISIONS.md")))
    check("no master audio or release assets accidentally bundled", not any(p.suffix.lower() in {".mp3",".wav",".m4a",".flac",".aac"} for p in ROOT.rglob("*") if ".git" not in p.parts) and not (ROOT / "Content/Release").exists())

if __name__ == "__main__":
    try:
        run()
    except Exception as err:
        print(f"FAIL | unhandled validation error: {err}", file=sys.stderr)
        sys.exit(1)
    failed = sum(not passed for _, passed in checks)
    print(f"Foundation checks: {len(checks)-failed}/{len(checks)} PASS")
    sys.exit(1 if failed else 0)

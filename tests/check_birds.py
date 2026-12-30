"""Check compiled 01/02 aircraft geometry. Run with one or more .audit files."""
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "APBU-A380/CabinLab/bridge"))
from birds import bird_header, bird_layout  # noqa: E402


def check_birds(plan):
    assert "constexpr BirdLayout birdLayout" in bird_header(plan)
    fans, d, f = bird_layout(plan)

    # Sample a short forward-to-aft sweep across each real fan, then
    # try the old points and cosmetic outboard engines.
    def intake(x,y,z):
        return [i for i,(a,b,c) in enumerate(fans)
                if x+1 > a-60 and x-1 < a+300 and (y-b)**2+(z-c)**2 < 96**2]

    pods = plan["service"]["pods"]
    assert len(fans)==2 and len(pods)==4
    for i, pod in enumerate(pods):
        assert intake(*pod["fan"]) == ([i] if i<2 else [])
        if i<2:
            x,y,z = fans[i]
            assert math.dist((x+165,y,z),pod["fan"]) < .01
            assert not intake(x+165,y,z+96.1)
    for y in (-520,520):
        assert not intake(285,y,95)

    # Both sides of the stock wing sweep must meet physical tiles above
    # the old 110 cm ceiling, with unchanged hit and effect band widths.
    assert math.isclose(d["wingMax"]-d["wingMin"],205)
    assert math.isclose(d["wingHigh"]-d["wingLow"],50)
    sides = set()
    for tag,x,y,z,l,_,h,*_ in plan["boxes"]:
        if tag!="wing" or not plan["width"]/2+105 < abs(y) < 1045:
            continue
        hit = 300-.12*abs(y)
        if abs(hit-x)<=l/2:
            sides.add(y>0)
            assert -180 < hit < 330 and z>110
            assert d["wingMin"] < d["wingLow"] <= z+h/2 <= d["wingHigh"] < d["wingMax"]
    assert sides == {False,True}
    assert math.isclose(d["center"]+f["radiusZ"], plan["roofZ"])
    assert math.isclose(d["center"]-f["radiusZ"], plan["baseZ"]-plan["birdHull"]["belly"])
    assert 2*f["radiusY"] == plan["width"]
    assert math.isclose(f["start"]+f["length"],d["fore"])
    assert d["fore"] == f["foreF"] == plan["len"]/2 < f["sweepFore"]

    # Check native nose classification and projected glass X against the
    # actual front-pane vertices, before the original outward FX offset.
    assert plan["baseZ"] < d["glassZ"] < d["smearLow"] < d["smearHigh"] < d["glassTop"]
    errors = []
    for x,y,z in plan["birdHull"]["glass"]:
        if abs(y)>=175 or not d["smearLow"]<=z<=d["smearHigh"]:
            continue
        r = math.hypot(y/(f["radiusY"]+105), (z-d["center"])/(f["radiusZ"]+105))
        assert f["start"]+f["length"]*max(0,1-1.15*r) > d["glassX"]
        projected = f["glassBase"]-(z-f["glassRef"])*f["slope"]-y*y*f["curve"]
        errors.append(abs(x-projected))
    assert errors and max(errors)<8 and sum(errors)/len(errors)<2
    print(f'{plan["signature"]} bird sweep, two intakes, wings and glass '
          f'({len(errors)} vertices, max X error {max(errors):.2f} cm)')


if __name__ == "__main__":
    if not __debug__ or len(sys.argv)<2:
        raise SystemExit("Run python tests/check_birds.py <01.audit> <02.audit> with assertions")
    for filename in sys.argv[1:]:
        check_birds(json.loads(Path(filename).read_text("utf8"))["plan"])

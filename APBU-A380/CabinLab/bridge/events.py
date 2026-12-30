"""Plane-local positions for the original 27472029 events. No event polling."""
from ladders import fmt


def event_header(plan):
    deck, upper, hold = plan["hull"]
    floor = deck[2]
    bins = [s["bin"] for s in plan["seats"] if s["d"] == 0 and s.get("bin") and not s.get("tuck")]
    belt = [p for group in plan["mounts"] if group["rail"] for p in group["points"]]
    if not belt or not bins or not hold[2] < floor < upper[2]:
        raise ValueError("事件定位需要主舱行李架、地绑区和分层地板")

    # Keep the original two random bin sections. Distribute their X offsets
    # along the installed rows and keep the stock ±40 cm scatter per item.
    rear, front = min(b[0] for b in bins), max(b[0] for b in bins)
    middle = (front + rear) / 2
    if rear >= front:
        raise ValueError("主舱缺少顶柜掉落范围")
    lip = min(abs(b[1]) for b in bins) - 23
    sound = min(deck[3]-8, min(b[2] for b in bins)+25)
    # The original fire split selects either occupied cabin rows or freight.
    # Keep the lateral jitter, but avoid the stair in the old aft band.
    cargo_lo, cargo_hi = min(v[0] for v in belt), max(v[0] for v in belt)
    main_lo, main_hi = rear-60, front+60
    flood = front+70
    ramp = plan["cargo"]
    microwave = (plan.get("galley") or {}).get("q", floor)
    points = {
        "chime": [300, 0, min(deck[3]-12, floor+200)],
        "breaker": plan["fuse"],
        "panel": [1190+plan["pilot"]["dx"], 0, floor+90],
        "ramp": [ramp["x"], ramp["y"], ramp["z"]+ramp["h"]/2-120],
        "flood": [flood+70, 60, floor+1],
        "birds": [1300+plan["pilot"]["dx"],0,floor+160],
        "gear": [plan["len"]*.304,0,-40],
        "thunder": [100,0,plan["roofZ"]-12],
    }
    scalars = dict(hold=hold[2], grill=plan["grill"][2]+1, microwave=microwave+2,
                   lipRight=lip, lipLeft=-lip, lipZ=sound)
    ranges = dict(binRearScale=(middle-rear)/32767, binRearOffset=-rear,
                  binFrontScale=(front-middle)/32767, binFrontOffset=middle,
                  bagZ=floor+143, floodStart=flood,
                  cargoScale=(cargo_hi-cargo_lo)/32767, cargoOffset=-cargo_lo,
                  mainScale=(main_hi-main_lo)/32767, mainOffset=-main_lo)
    rows = ["{" + ",".join(map(fmt,v)) + "} /* " + k + " */" for k,v in points.items()]
    strikes = plan["strikes"]
    if len(strikes)!=5 or not all(point and len(point)==3 for point in strikes):
        raise ValueError("雷击落点与机体不符")
    rows.append("{" + ",".join("{" + ",".join(map(fmt,v)) + "}" for v in strikes) + "} /* lightning */")
    rows.extend(f"{fmt(v)} /* {k} */" for k,v in scalars.items())
    rows.extend(f"{fmt(v, 'f')} /* {k} */" for k,v in ranges.items())
    return "constexpr EventLayout eventData={\n    " + ",\n    ".join(rows) + "\n};\n"

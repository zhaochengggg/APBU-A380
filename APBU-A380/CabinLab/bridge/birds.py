"""Plane-local contact points for the demo's bird sweep and glass effect."""
from math import isfinite


def _glass(points):
    # TJPlane places splatter at X = C - B*(Z-Z0) - A*Y². Fit this same
    # surface to front glass only, excluding side panes and cabin windows.
    bottom = min(z for _, _, z in points)
    top = max(z for _, _, z in points)
    low, high = bottom+26, min(bottom+88, top-12)
    samples = [(y*y, z-low, x) for x,y,z in points if abs(y)<=175 and low<=z<=high]
    if not low < high or len(samples) < 6:
        raise ValueError("鸟击定位缺少前风挡采样点")
    mean = [sum(v)/len(v) for v in zip(*samples)]

    def cov(i, j):
        return sum((r[i]-mean[i])*(r[j]-mean[j]) for r in samples)

    uu, uv, vv, ux, vx = (cov(i,j) for i,j in ((0,0),(0,1),(1,1),(0,2),(1,2)))
    det = uu*vv-uv*uv
    if not det > 0:
        raise ValueError("前风挡投影不可解")
    curve, slope = (vx*uv-ux*vv)/det, (ux*uv-vx*uu)/det
    x = mean[2]+curve*mean[0]+slope*mean[1]
    if not (curve > 0 and slope > 0 and
            max(abs(x-curve*u-slope*v-a) for u,v,a in samples) < 12):
        raise ValueError("鸟击投影与风挡曲面不符")
    return (min(p[0] for p in points), bottom, min(top, bottom+122), low, high,
            x, low, slope, curve)


def bird_layout(plan):
    hull = plan["birdHull"]
    nose = plan["len"]/2
    start = nose*hull["nose"]
    width = plan["width"]/2
    half = (plan["roofZ"]-plan["baseZ"]+hull["belly"])/2
    center = plan["roofZ"]-half
    if not (0 < start < nose and 0 < half and 0 < width):
        raise ValueError("缺少鸟击所需的机身截面")

    # The two stock bird contacts are separate from the fire/repair
    # anchors. The game adds 165 cm to the origin for the intake FX.
    pods = plan["service"]["pods"]
    fans = []
    for i,sign in enumerate((-1,1)):
        x,y,z = pods[i]["fan"]
        if not (width < sign*y < sign*pods[i+2]["fan"][1] and
                abs(y)+96 <= 1200 and -400 < z-96 < z+96 < 800):
            raise ValueError("鸟击进气口不在原生双发检测范围内")
        fans.append([x-165,y,z])

    # Retain the original inboard span, chord and 205 cm hit band.
    # Only its vertical origin changes. Sample the actual contact line
    # X=300-.12*|Y| on both wings, outside the padded body ellipse.
    heights = [z+h/2 for tag,x,y,z,l,_,h,*_ in plan["boxes"] if tag == "wing"
               and width+105 < abs(y) < 1045 and abs(x-(300-.12*abs(y))) <= l/2]
    if not heights or max(heights)-min(heights)>50:
        raise ValueError("机翼鸟击投影缺少连续的翼面")
    wing = max(heights)-10
    gx, gz, gt, lo, hi, x, z, slope, curve = _glass(hull["glass"])
    doubles = dict(fore=nose, center=center, wingMin=wing-95, wingMax=wing+110,
                   wingLow=wing-40, wingHigh=wing+10, glassX=gx, glassZ=gz,
                   glassTop=gt, smearLow=lo, smearHigh=hi)
    floats = dict(sweepFore=nose+60, foreF=nose, start=start, inv=1/(nose-start),
                  shrinkY=width*.7, radiusY=width, shrinkZ=half*.7, radiusZ=half,
                  length=nose-start, glassBase=x, glassRef=z, slope=slope, curve=curve)
    return fans, doubles, floats


def bird_header(plan):
    fans, doubles, floats = bird_layout(plan)

    def fmt(v):
        if not isfinite(v) or abs(v)>10000:
            raise ValueError("鸟击坐标超出布局范围")
        return f"{v:.10f}"

    rows = ["{" + ",".join("{"+",".join(map(fmt, p))+"}" for p in fans) + "}"]
    rows.extend(f"{fmt(v)} /* {k} */" for k,v in doubles.items())
    rows.extend(f"{fmt(v)}f /* {k} */" for k,v in floats.items())
    return "constexpr BirdLayout birdLayout={\n    " + ",\n    ".join(rows) + "\n};\n"

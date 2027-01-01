"""Generate the same deck solids as buildPhysics, with the stair voids left open."""
from math import isfinite, radians, cos, sin
from ladders import fmt


def cabin_layers(plan):
    solids = []
    for kind, x, y, z, length, width, height, *angles in plan["boxes"]:
        if kind not in ("deck0", "deck1"):
            continue
        deck = int(kind[-1])
        if any(angles) or abs(z + height / 2 - plan["hull"][deck][2]) > .01:
            raise ValueError("楼板碰撞与舱层高度不符")
        solids.append((x-length/2, x+length/2, y-width/2, y+width/2, z-height/2, z+height/2))
    lanes = []
    seats = plan["seats"]
    for deck in (0, 1):
        rows = [s for s in seats if s["d"] == deck]
        # Use the widest aisle between the actual seat banks, not Y=0.
        # Keep a passenger radius of clearance at both seat edges.
        bands = sorted((s["y"]-s["w"]/2, s["y"]+s["w"]/2) for s in rows)
        gaps = []
        far = bands[0][1]
        for start, end in bands[1:]:
            gaps.append((start-far, (start+far)/2))
            far = max(far, end)
        gap, center = max(gaps, default=(0, 0))
        if gap < 54 or any(s["a"] % 180 for s in rows):
            raise ValueError("离座路线需要核对座位之间的直通走道")
        rear = min(s["x"]-s["l"]/2 for s in rows)
        front = max(s["x"]+s["l"]/2 for s in rows)
        lanes.append((rear, front, center, min(50, gap/2-27), plan["hull"][deck][2]))
    targets = [(route[-1][0], route[-1][1], seat["z"])
               for route, seat in zip(plan["routes"], seats, strict=True)]
    if not solids or not targets:
        raise ValueError("缺少楼板或回座定位点")
    return solids, lanes, targets


def layer_header(plan):
    def table(kind, name, rows):
        if not all(isfinite(x) and abs(x)<10000 for row in rows for x in row):
            raise ValueError("舱层坐标无效")
        return f"constexpr {kind} {name}[]={{\n" + "".join(
            "    {" + ",".join(map(fmt, row)) + "},\n" for row in rows) + "};\n"
    # Outward normals of the actual sloping inner faces (UE roll).
    # A standing capsule needs more clearance than a fallen body.
    faces=[]
    for kind,x,y,z,length,width,height,_,_,roll in plan["boxes"]:
        if kind not in ("skin0","skin1","crown"):
            continue
        r=radians(roll)
        if kind=="crown":
            ny,nz,thickness=sin(r),cos(r),height
        else:
            side=1 if y>0 else -1
            ny,nz,thickness=side*cos(r),-side*sin(r),width
        faces.append((x-length/2,x+length/2,ny,nz,y*ny+z*nz-thickness/2,
                      plan["hull"][kind!="skin0"][2]))
    if not faces:
        raise ValueError("起身定位缺少机舱侧壁")
    solids, lanes, targets = cabin_layers(plan)
    return (table("layers::Solid", "slabs", solids) + table("layers::Lane", "lanes", lanes)
            + table("layers::Point", "approaches", targets)
            + table("layers::StandingFace","standingFaces",faces)
            + "constexpr double upperCeiling=" + fmt(plan["hull"][1][3]) + ";\n"
            + "constexpr double holdCeiling=" + fmt(plan["hull"][2][3]) + ";\n"
            + "constexpr double mainCeiling=" + fmt(plan["hull"][0][3]) + ";\n"
            + "constexpr double wingExitX=" + fmt(plan["service"]["ex"]) + ";\n")

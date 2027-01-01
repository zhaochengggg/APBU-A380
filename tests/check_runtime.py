"""Compile both tracked layouts and check the game-side projection without the game."""
import json
from collections import Counter
import math
import re
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
CABIN = ROOT / "APBU-A380" / "CabinLab"
sys.path.insert(0, str(CABIN / "bridge"))
import snapshots  # noqa: E402
import passengers  # noqa: E402
import ladders  # noqa: E402
import cargo as freight  # noqa: E402
from check_layers import check_layers  # noqa: E402
from check_birds import check_birds  # noqa: E402


def seated_eye(plan):
    """Centred, settled TJ pilot camera in plane space (cm)."""
    pilot = plan['pilot']
    return pilot['x'] + 17, plan['baseZ'] + 146 + pilot['eyeLift']


def check_nose(lua, plan):
    """Use the rounded vertices actually sent to UE, including both glass halves."""
    edges = Counter()
    parts = set()
    eye_x, eye_z = seated_eye(plan)
    assert 315 < plan['len']/2-eye_x < 330
    sight = {-60: [], 0: [], 60: []}
    for line in lua.splitlines():
        if not line.startswith('draw('):
            continue
        part = line.split('"',2)[1]
        if part == 'WindshieldFrame':
            assert line.endswith('},false)'), 'front trim must not change nose collision'
        elif part == 'Coaming':
            assert '},true,{' in line, 'the glare shield and ceiling use shared normals'
        elif part == 'FrontWalls':
            assert line.endswith('},true)')
        elif '},true,{' not in line:
            continue
        parts.add(part)
        raw, normals = line.split('{',1)[1].split('},false' if part == 'WindshieldFrame' else '},true')
        data = list(map(float, raw.split(',')))
        shell = part in ('Glass','SkinL','SkinR')
        if normals.startswith(',{'):
            smooth = list(map(float, normals[2:-2].split(',')))
            assert len(smooth)*4 == len(data)*3
            assert all(abs(math.hypot(*smooth[i:i+3])-1)<.001 for i in range(0,len(smooth),3))
        for i in range(0,len(data),12):
            a,b,c = (tuple(data[j:j+3]) for j in (i,i+3,i+6))
            sides = ((a,b),(b,c),(c,a))
            if shell:
                for edge in sides:
                    edges[tuple(sorted(edge))] += 1
            if max(a[0], b[0], c[0]) <= eye_x:
                continue
            for y, spans in sight.items():
                angles = []
                for u, v in sides:
                    if (u[1] <= y) == (v[1] <= y):
                        continue
                    t = (y-u[1]) / (v[1]-u[1])
                    dx = u[0]+t*(v[0]-u[0])-eye_x
                    dz = u[2]+t*(v[2]-u[2])-eye_z
                    angles.append(math.degrees(math.atan2(dz, dx)))
                if angles:
                    spans.append((min(angles), max(angles), part))
    for y, spans in sight.items():
        glass = [(lo,hi) for lo,hi,part in spans if part == 'Glass']
        trim = [(lo,hi) for lo,hi,part in spans if part == 'WindshieldFrame']
        assert trim, ('missing front frame', y)
        if y == 0:
            # A structural centre post, with a liner inside the shell.
            assert not glass
            for angle in range(-17, 30):
                assert any(lo <= angle <= hi and part.startswith('Skin') for lo,hi,part in spans)
                assert any(lo <= angle <= hi for lo,hi in trim)
            continue
        # Both pilots need one uninterrupted pane. A high glass tip above
        # the original arch would pass a simple max-elevation check.
        lower, upper = min(x[0] for x in glass), max(x[1] for x in glass)
        end = lower
        for lo, hi in sorted(glass):
            assert lo <= end + .01, (y, end, lo)
            end = max(end, hi)
        for angle in (lower, upper):
            assert any(lo <= angle <= hi for lo,hi in trim), (y, angle)
        opaque = [(lo,hi) for lo,hi,part in spans if part != 'Glass']
        bottom = max(hi for lo,hi in opaque if lo <= 0)
        top = min(lo for lo,hi in opaque if hi >= 0)
        assert -20 < bottom < -18 and 30 < top < 32, (y, bottom, top)
    assert parts == {'SkinL','SkinR','Glass','Coaming','FrontWalls','WindshieldFrame'}
    start = min(a[0] for a,b in edges)
    assert start < plan['pilot']['x']
    assert min(a[2] for a,b in edges) < plan['baseZ']-plan['birdHull']['belly']
    # Only the ring that joins the straight cabin may have a free edge.
    for (a,b),count in edges.items():
        assert count == (1 if b[0]==start else 2), (a,b,count)


def check_cockpit_liners(lua, plan):
    # Intersect the emitted glass and mouldings with rays at each pilot's
    # seated eye height. The side windows now extend behind these eyes.
    ex, ez = seated_eye(plan)
    parts = ('Glass','CockpitSides','WindshieldFrame')
    spans = {(side,part):[] for side in (-1,1) for part in parts}
    edges = {'CockpitSides': set(), 'WindshieldFrame': set()}
    for line in lua.splitlines():
        if not line.startswith('draw('):
            continue
        part = line.split('"')[1]
        if part not in parts:
            continue
        if part != 'Glass':
            assert line.endswith('},false)'), 'liner must not change nose collision'
        data = list(map(float,line.split('{',1)[1].split('}',1)[0].split(',')))
        for j in range(0,len(data),12):
            a,b,c = (tuple(data[i:i+3]) for i in (j,j+3,j+6))
            if part == 'Glass' and min(a[0],b[0],c[0]) > plan['len']*.346:
                for x,_,z in (a,b,c):
                    # No glazing leaking up the changing slope of the header.
                    start = plan['len']*.39+6
                    t = min(1,max(0,(x-start)/(plan['len']*.423-start)))
                    assert z-plan['baseZ'] <= 197+58*t*t*(3-2*t)+.6, (x,z)
            segment = []
            for u,v in ((a,b),(b,c),(c,a)):
                if part in edges and u[2] != v[2]:
                    edges[part].add((u,v) if u[2] < v[2] else (v,u))
                if (u[2] < ez) == (v[2] < ez):
                    continue
                t = (ez-u[2])/(v[2]-u[2])
                x,y = (u[k]+t*(v[k]-u[k]) for k in (0,1))
                if x>plan['len']*.346:
                    segment.append((x,y))
            if len(segment)==2:
                side = 1 if sum(p[1] for p in segment)>0 else -1
                spans[side,part].append([(x,side*y) for x,y in segment])
    joints = edges['CockpitSides'] & edges['WindshieldFrame']
    heights = [z for x,y,z in plan['birdHull']['glass']]
    for side in (-1,1):
        # The side and front liners share one continuous edge chain
        # from below the sill to above the glass, even after rounding.
        seam = sorted(((u,v) for u,v in joints if u[1]*side > 0), key=lambda e:e[0][2])
        assert seam and seam[0][0][2] <= min(heights) and seam[-1][1][2] >= max(heights), side
        assert all(a[1] == b[0] for a,b in zip(seam,seam[1:])), side
        trim=spans[side,'CockpitSides']
        assert trim, 'missing cockpit side reveal'
        openings=[]
        for seg in sorted(spans[side,'Glass'], key=min):
            lo,hi=sorted(seg)
            if openings and lo[0]<=openings[-1][1][0]+.02:
                openings[-1][1]=hi
            else:
                openings.append([lo,hi])
        assert len(openings)==4, openings
        def slope(p):
            return math.degrees(math.atan2(p[0]-ex,p[1]-60))
        for left,right in openings[:3]:
            # A deep jamb on both edges. A dark line on the glass fails.
            for x,_ in (left,right):
                ys=[v for seg in trim for u,v in seg if abs(u-x)<6]
                assert ys and max(ys)-min(ys)>7, (side,x,ys)
            # Keep at least the middle 88% open from the pilot's viewpoint.
            lo,hi=slope(left),slope(right)
            margin=(hi-lo)*.06
            for seg in trim:
                a,b=sorted(map(slope,seg))
                assert b<=lo+margin or a>=hi-margin, (side,lo,hi,a,b)
        # A single pane runs from the last jamb to the centre post.
        front = spans[side,'WindshieldFrame']
        rays = [sorted(map(slope,seg)) for seg in front]
        left,right = openings[3]
        for pt in (left,right):
            assert any(a <= slope(pt) <= b for a,b in rays), (side,pt)
        lo,hi = slope(left),slope(right)
        margin = (hi-lo)*.08
        assert all(b<=lo+margin or a>=hi-margin for a,b in rays), (side,rays)
        assert 46 < lo < 50 and 102 < hi < 105, (side,lo,hi)


def check_panels(lua, plan):
    """Compare the physical faces to the dash and their UVs to the painted frames."""
    def calls(name):
        for values in re.findall(r'(?m)^\s*' + name + r'\(([-\d., ]+)\)', lua):
            yield tuple(map(float, values.split(',')))

    size = re.search(r'local\s+W,\s*H\s*=\s*(\d+),\s*(\d+)', lua)
    assert size, "Missing instrument render target dimensions"
    width, height = map(int, size.groups())
    frames = [(u,v,w,h) for u,v,w,h,_ in calls('frame')]
    assert all(0 <= u < u+w <= width and 0 <= v < v+h <= height for u,v,w,h in frames)
    faces, samples = [], []
    for a,b,low,high,u,v,w,h in calls('pair'):
        assert a > 0
        faces.extend([(-b,-a,low,high), (a,b,low,high)])
        samples.append((u,v,w,h))
    for a,b,low,high,u,v,w,h,_,_ in calls('face'):
        assert a < 0 < b
        faces.append((a,b,low,high))
        # The shared centre face specifies its one-pixel inset directly.
        samples.append((u-1,v-1,w+2,h+2))
    assert len(faces) == 9 and len(set(frames)) == 5 and sorted(samples) == sorted(frames)
    _,_,y,z,_,span,h,*_ = next(box for box in plan['boxes'] if box[0] == 'dash')
    dash_top = z + h/2 - plan['baseZ']
    ex, ez = seated_eye(plan)
    for i, (a,b,low,high) in enumerate(faces):
        assert y-span/2 <= a < b <= y+span/2, faces[i]
        assert dash_top < low < high < 146, faces[i]
        if a < 60 < b or a < -60 < b:
            # Include the top edge of the sloping instrument housing.
            top = high + .3
            far = plan['pilot']['dx']+1250.5+(top-114)*.428+3.8
            depression = math.degrees(math.atan2(ez-plan['baseZ']-top,far-ex))
            assert 18 < depression < 20, (faces[i],depression)
        for left,right,bottom,top in faces[:i]:
            assert b <= left or a >= right or high <= bottom or low >= top, (
                faces[i], (left,right,bottom,top))


def check_fixed_grid(plan):
    ids, cols, _, _, local, tags, racks = freight.fixed_grid(plan)
    dual=sum(m["rail"] for m in plan["mounts"])==2
    floor_count=88 if dual else 44
    rack_count=sum(len(m["points"]) for m in plan["mounts"] if not m["rail"])
    total=floor_count+rack_count
    assert cols == 22 and len(ids) == len(local) == total
    assert ids == list(range(floor_count+1,total+1)) + list(range(1,floor_count+1))
    assert sorted(k for rack in racks for k in rack if k>=0)==list(range(rack_count))
    assert len(tags) == len(set(tags.values())) == (378 if dual else 189)+rack_count
    by_code = {code: {ids[b] for b in range(total) if mask & (1 << b)}
               for mask,code in tags.items()}
    for t,cells in by_code.items():
        assert 0<t<=65535
        if min(cells)>floor_count:
            assert t==min(cells)-floor_count and len(cells)==1
        else:
            assert t>>8 and (t&255)==int(min(cells)>44)
    expected = [{i} for i in range(floor_count+1,total+1)]
    for start in ([1,45] if dual else [1]):
        for n in (1,2,3):
            for i in range(start,start+cols-n+1):
                front = set(range(i,i+n))
                back = {c+cols for c in front}
                expected.extend([front,back,front|back])
    assert sorted(map(sorted, expected)) == sorted(map(sorted, by_code.values()))
    for code,(target,query) in enumerate(local):
        assert query[target] == code
        neighbors = {ids[j] for j in query if j >= 0}
        # A player can aim at either end of a 2x1 or any corner of a 2x2.
        for shape in expected:
            if ids[code] in shape and len(shape) in (1,2,4):
                assert shape <= neighbors, (code,shape,neighbors)
        assert len(neighbors) == sum(j >= 0 for j in query)
        assert all(0 <= j < len(ids) for j in query if j != -1)


def check_events(plan, header):
    rows = header.split("constexpr EventLayout eventData={",1)[1].split("};",1)[0]
    values = {key:float(value) for value,key in re.findall(r"(-?\d+\.\d+)f? /\* (\w+) \*/",rows)}
    main, upper, hold = plan["hull"]
    assert values["hold"]==hold[2] and values["bagZ"]==main[2]+143
    assert values["grill"]==plan["grill"][2]+1
    assert values["microwave"]==plan["galley"]["q"]+2
    # The updated game chooses a real bin actor. Validate its location
    # and the drop height instead of the old synthetic shelf sound origin.
    bins = [s["bin"] for s in plan["seats"] if s["d"] == 0 and s.get("bin") and not s.get("tuck")]
    assert bins and all(main[2] < pos[2] < main[3] for pos in bins)
    assert main[2] < values["bagZ"] < main[3]
    assert values["upperBagZ"] == upper[2]+143 < upper[3]
    def supported(deck,x,y):
        return any(abs(x-a)<=length/2+.01 and abs(y-b)<=width/2+.01
                   for tag,a,b,c,length,width,*_ in plan["boxes"] if tag=="deck"+str(deck))
    # Sweep full lateral ranges against the physical floor, including
    # apertures, rather than checking the generated header in isolation.
    for deck,zone in ((0,"main"),(2,"cargo")):
        lo = -values[zone+"Offset"]
        hi = lo+32767*values[zone+"Scale"]
        assert hi>lo
        for i in range(101):
            for y in range(-60,61,15):
                assert supported(deck,lo+(hi-lo)*i/100,y), (zone,i,y)
    for dx in range(0,141,10):
        assert all(supported(0,values["floodStart"]+dx,y) for y in (-70,0,70))
    left,right,nose,tail,radio = plan["strikes"]
    assert left[1]<-plan["width"] and right[1]>plan["width"]
    assert nose[0] > plan["pilot"]["x"] and tail[0]<0 and tail[2]>plan["roofZ"]
    assert radio==plan["radio"]
    assert "/* lightning */" in rows


def check_projection(data, version, signature, expected):
    p = data["plan"]
    meshes = data["report"]["meshes"]
    boxes = p["boxes"]

    def parts(tag):
        return [b for b in boxes if b[0] == tag]

    assert p["signature"] == signature and p["counts"] == expected
    seats = p["seats"]
    assert len(seats) == sum(expected) == len(p["routes"])
    order = passengers.boarding_order(p)
    assert sorted(order) == list(range(len(seats)))
    assert {seats[i]["d"] for i in order[:3]} == {0, 1}
    assert all(route[0][-1] == "desk" and route[-1][-1] == "seat" for route in p["routes"])
    assert len({tuple(row["bin"]) for row in seats}) == len(seats)
    assert not any(row.get("tuck") for row in seats)
    assert len(parts("personal")) == len(seats)
    assert len(p["wcs"]) == 1
    wc = p["wcs"][0]
    assert any(abs(x - wc["keyX"]) < length / 2 for _, x, _, _, length, *_ in parts("lavface"))
    assert abs(wc["keyX"] - wc["x"]) > wc["l"]
    cargo = p["cargo"]
    assert cargo["deck"] == 2 and cargo["kind"] == 8
    main = [d for d in p["doors"] if d["kind"] == 7]
    assert len(main) == 3 and all(d["deck"] == 0 and "travel" not in d for d in main)
    assert p["entry"] in main and p["entry"]["index"] == 0
    assert p["rear"] in main and p["rear"]["index"] != 0
    assert len({d["index"] for d in main}) == 3
    assert sorted(d["kind"] for d in p["doors"]) == [7, 7, 7, 8, 9, 10]
    # The stock attitude ball is 103.05 cm ahead of the pilot. Its full
    # observed pitch travel must stay above the same console on both layouts.
    for cx, cz in [(1256.05, 114.26), (1255.64, 113.31), (1256.41, 115.10), (1255.51, 113.00)]:
        x, y, z = p["pilot"]["dx"] + cx, -76.5, p["baseZ"] + cz
        assert p["hull"][0][2] < z < p["hull"][0][3]
        assert any(abs(x-a) < length/2 and abs(y-b) < width/2 and 25 < z-c-height/2 < 40
                   for _, a,b,c,length,width,height,*_ in parts("dash"))
    for door in p["doors"]:
        art = meshes["Leaf" + str(door["id"])]
        if door["kind"] in (9, 10):
            # The panel's origin is the forward jamb. Fully aft, the
            # forward-most point of the panel must be clear of the opening.
            assert door["travel"] >= door["l"] + 10
            assert door["plug"] >= 15
            assert art["max"][0] + door["l"] - door["travel"] < 0
        if door["kind"] == 8:
            # Top of the lowered ramp meets the fixed platform. A closed
            # door has no separate invisible blocker across the opening.
            assert len(door["ramp"]) == 4
            assert all(abs(r[2]*door["s"]+79-90)<42 for r in door["ramp"])
            y, z = door["lip"]
            assert door["pivot"][0] == door["x"] and z < door["z"]
            apron=parts('apron'+str(door['id']))
            assert any(abs(k+t/2-z)<1 and abs(m-y)<w/2 for _,x,m,k,l,w,t,*_ in apron)
        if door["kind"] in (9, 10):
            assert not parts("apron" + str(door["id"]))
            for seat in seats:
                if seat["d"] == 0:
                    assert abs(door["x"] - seat["x"]) >= (door["l"] + seat["l"]) / 2
            for wall in parts("skin0"):
                _, x, y, z, length, _, height, *_ = wall
                if y * door["s"] > 0 and abs(x - door["x"]) < (length + door["l"]) / 2 - .1:
                    assert z - height / 2 > door["z"] + 136, "wing hatch blocked"
        if door["deck"] == 2:
            assert parts("apron" + str(door["id"]))

    # A broken window has a real aperture on both sides, even with a
    # sliding panel parked behind the adjacent door. No duplicate rows.
    rows = p["damageRows"]
    assert len(rows) == len({x for x, _, _ in rows}) == 5
    assert all(a[0] > b[0] for a, b in zip(rows, rows[1:]))
    for x, y, z in rows:
        assert p["baseZ"] < z < p["hull"][0][3]
        for side in (-1, 1):
            assert any(sign == side and math.dist((x, side*y, z), (a, b, c)) < .02
                       for a,b,c,sign in p["windows"])
        for d in p["doors"]:
            if d["deck"] == 0:
                gap = (d["l"] + p["windowWidth"]) / 2
                assert x < d["x"]-gap-d.get("travel",0) or x > d["x"]+gap
    bx, by, bz, roll = cargo["bail"]
    assert 8 <= abs(bx-cargo["x"]) - cargo["l"]/2 <= 35
    assert cargo["z"] + 40 < bz < cargo["z"] + cargo["h"] - 10
    assert by*cargo["s"] > 0 and abs(roll) < 60

    decks = p["mounts"]
    ground = [point for m in decks if m["rail"] for point in m["points"]]
    shelves = [point for m in decks if not m["rail"] for point in m["points"]]
    # Check the lower deck width independently of the wing.
    assert max(abs(b[2]) + b[5] / 2 for b in parts("deck2")) < 202
    dual = version in ("06","07")
    n_ground,n_shelves={"06":(88,0),"07":(88,4)}.get(version,(44,16))
    total = n_ground + n_shelves
    assert (len(ground),len(shelves)) == (n_ground,n_shelves)
    assert len({tuple(point) for point in ground + shelves}) == total
    # Each stock cargo operation can address 3x2 floor cells or 4x2 shelf
    # cells. Check both shipped layouts retain the pitches used by the game.
    for bank in decks:
        assert bank["a"] == 0
        cols = bank["cols"]
        assert len(bank["points"]) == 2 * cols
        x0, y0, z0 = bank["points"][0]
        for i, (x, y, z) in enumerate(bank["points"]):
            row, col = divmod(i, cols)
            if bank["rail"]:
                assert (x, y, z) == (x0 + 88 * col, y0 + 80 * row, z0)
            else:
                assert (x, y) == (x0 + 84 * col, y0)
                assert abs(z - z0 - 80 * row) < 9
    check_fixed_grid(p)
    views = freight.groups(p)
    assert len(views) == {"06":40,"07":41}.get(version,22)
    assert sorted(set().union(*(set(view[-1]) for view in views))) == list(range(1,total+1))
    for rail, x, y, z, mask in views:
        assert sorted(mask.values()) == (list(range(8,14)) if rail else [0,1,4,5] if version=="07" else list(range(8)))
        table = freight.floor_data(x,y,z,3) if rail else freight.shelf_data(x,y,z,4)
        for cell, bit in mask.items():
            row, column = divmod(bit - (8 if rail else 0), 3 if rail else 4)
            pitch = 88 if rail else 84
            projected = [table[0]+pitch*(column+.5), table[5]+80*row-40 if rail else table[3]-40,
                         (table[2] if rail else table[7+row])+.55]
            assert math.dist(projected, (ground+shelves)[cell-1]) < .001
    for start in ([1,45] if dual else [1]):
        for i in range(start,start+21):
            assert any({i,i+1,i+22,i+23} <= set(v[-1]) for v in views), "2x2 seam"
    if dual:
        assert bool(parts("rackTray"))==bool(parts("rackPost"))==bool(n_shelves)
        assert {(x,-y,z) for x,y,z in ground[:44]}==set(map(tuple,ground[44:]))
        assert min(abs(y) for x,y,z in ground)==65
    else:
        assert parts("rackTray") and parts("rackPost")
    for x, y, z in shelves:
        for _, a, b, c, length, width, height, *_ in parts("rackTray") + parts("rackPost"):
            if abs(x - a) < length / 2 + 27 and abs(y - b) < width / 2 + 20:
                assert c + height / 2 <= z + .5 or c - height / 2 >= z + 50

    service = p["service"]
    assert len(parts("wingStep")) == 2 and not parts("crankBase")
    assert len(service["pods"]) == 4
    for side, port, pod in zip((-1, 1), service["engine"], service["pods"]):
        rail = [b for b in parts("wingRail") if b[2]*side > 0]
        assert rail and all(abs(b[6]-57) < .001 for b in rail)
        assert all(lo-.05 <= x <= hi+.05 for x, (lo, hi) in zip(port, pod["bounds"]))
        assert abs(port[1]-pod["fan"][1]) < 1 and pod["leading"] < port[0] < pod["fan"][0]
        stand = pod["approach"]
        assert math.dist([*stand[:2], stand[2]+110], [*port[:2], port[2]+20]) < 175
        assert any(abs(stand[0]-x) < l/2 and abs(stand[1]-y) < w/2 and abs(stand[2]-z) < 12
                   for _, x, y, z, l, w, *_ in parts("wing"))
    assert len(set(map(tuple, service['faults']))) == 10
    check_birds(p)
    header = passengers.aircraft(p)
    check_events(p,header)
    assert "double faults" in header
    # Model, original pan, and native overflow must share one origin.
    x, y, z = wc["pan"]
    assert z == p["baseZ"] and tuple(wc["pan"]) != (-650,137,0)
    assert "{" + ",".join(map(ladders.fmt, (x,y,z))) + "} /* pan */" in header
    # The stock source is 42 cm ahead of the bowl. Check that this
    # offset still reaches the lavatory floor and misses the vanity.
    assert any(abs(x+42-a) < length/2 and abs(y-b) < width/2 and abs(z-c-height/2) < 1
               for _,a,b,c,length,width,height,*_ in parts("deck0"))
    assert all(abs(x+42-a) > length/2 or abs(y-b) > width/2
               for _,a,b,c,length,width,*_ in parts("basin"))
    for deck, key in enumerate(("mainFloor", "upperFloor")):
        floor = p["hull"][deck][2]
        assert f"{ladders.fmt(floor)} /* {key} */" in header
        assert all(seat["z"] == floor for seat in seats if seat["d"] == deck)
    assert "/* windowRows */" in header and "/* headLimit */" in header
    assert all(ladders.fmt(x-20, "f") in header for x,y,z in rows)
    # The cabin ladder permits the interior approach. The exterior ladder
    # must keep the outside-only condition even near a wing exit.
    for tag, flag in (("exterior",1),("cabin",0)):
        section = header.split("constexpr Rail " + tag + "={",1)[1].split("};",1)[0]
        assert section.strip().endswith(",\n    " + str(flag))
    for index, (x, y, z) in enumerate(service['faults']):
        assert (index < 5) == (y < 0)
        if index % 5:
            assert abs(y) - abs(service['faults'][index-1][1]) > 100
        for dx, dz in ((0,0),(-22,2)):
            assert any(abs(x+dx-a) < length/2 and abs(y-b) < width/2 and -3 < z+dz-c < 23
                       for _, a,b,c,length,width,*_ in parts("wing")), (index,x,y,z)
    assert "HatchCover" in meshes and parts("roofWalk") and parts("guard")
    for ladder in (p["hatch"], service["ladder"]):
        knots = list(ladders.sample([a[1:] for a in ladder["rungs"]]))
        assert len(knots) == 39
        assert all(math.isclose(math.hypot(ny,nz),1) for _,_,ny,nz,_ in knots)
        assert all(q[4] > v[4] for v,q in zip(knots,knots[1:]))
        assert all(abs(k[0]-ladder["x"])<.01 for k in ladder["rungs"])
        path = ladder["path"]
        assert abs(path[-1][2] - p["roofZ"]) < 5
        assert abs(path[-1][1]) < 2
        # The cabin ladder is one continuous vertical segment. Only
        # the endpoints must lie on physical supports.
        assert all(math.dist(a, b) > 0 for a, b in zip(path, path[1:]))
        x, y, z = path[-1]
        assert any(abs(x - a) < length / 2 and abs(y - b) < width / 2 and abs(z - c - h / 2) < 5
                   for _, a, b, c, length, width, h, *_ in parts("roofWalk"))
    exterior = service["ladder"]["path"]
    x, y, z = exterior[0]
    assert any(abs(x - a) < length / 2 and abs(y - b) < width / 2 and abs(z - c - h / 2) < 14
               for _, a, b, c, length, width, h, *_ in parts("ladderFoot"))
    assert all(abs(x - a) > length / 2 + 20 for _, a, b, _, length, *_ in parts("guard")
               if b > 0 and length > 120)
    assert p["hatch"]["path"][0] == [p["hatch"]["x"], p["hatch"]["y"], p["hull"][1][2]]
    print(f"PASS {version} {signature}: {len(seats)} seats, {total} cells, matched doors, both service routes")


def run():
    if not __debug__:
        raise RuntimeError("Run with Python assertions enabled")
    layouts = {s["id"]: s for s in snapshots.saved()}
    with TemporaryDirectory(prefix="CabinLab-tests-") as tmp:
        folder = Path(tmp)
        js = folder / "check.cjs"
        subprocess.run(["node", CABIN / "bridge" / "compile.cjs", js], cwd=CABIN, check=True)
        for version, expected in (("01", [8, 18]), ("02", [18, 18]), ("05", [18, 18]), ("06", [18, 18]), ("07", [18, 18])):
            layout = layouts[version]
            signature = snapshots.sig(layout)
            source = json.dumps({"model": layout["model"], "sig": signature}).encode("utf-8")
            out = folder / version
            subprocess.run(["node", js, out], cwd=CABIN, input=source, check=True)
            data = json.loads(out.with_suffix(".audit").read_text("utf-8"))
            check_projection(data, version, signature, expected)
            if version == "05":
                reference = data["plan"]
            if version == "06":
                # Apart from the mounts and rack collision pieces the whole plane stays identical.
                actual = data["plan"]
                assert actual["mounts"][0] == reference["mounts"][0]
                assert actual["boxes"] == [b for b in reference["boxes"] if b[0] not in ("rackTray","rackPost")]
                for k in reference.keys() - {"signature","mounts","boxes"}:
                    assert actual[k] == reference[k], k
            if version == "07":
                assert layout["model"]["parts"][:-1] == layouts["06"]["model"]["parts"]
                shelf=layout["model"]["parts"][-1]
                assert (shelf["type"], shelf["x"], shelf["y"])==("shelf",-965,-140)
                actual=data["plan"]
                assert actual["mounts"][:2]==previous["mounts"]
                assert [b for b in actual["boxes"] if b[0] not in ("rackTray","rackPost")]==previous["boxes"]
                for k in previous.keys()-{"signature","mounts","boxes"}:
                    assert actual[k]==previous[k], k
            previous = data["plan"]
            if version in ("05","06","07"):
                assert not data["report"]["issues"] and not data["report"]["omitted"]
                for d, start, pitch, cols in [(0, 550, 174, (-145, 40, 135)), (1, 335, 166, (-135, 40, 145))]:
                    actual = [(s["x"], s["y"]) for s in data["plan"]["seats"] if s["d"] == d]
                    assert actual == [(start-i*pitch, y) for i in range(6) for y in cols]
                rear = data["plan"]["stairs"][2]
                assert (rear["x"], rear["y"], rear["sub"]) == (-950, 145, 0)
            geometry = out.with_suffix(".lua").read_text("utf8")
            check_nose(geometry, data["plan"])
            check_cockpit_liners(geometry, data["plan"])
            if "--native" in sys.argv:
                check_layers(data["plan"])
            player = folder / (version + "-player.lua")
            subprocess.run([sys.executable, CABIN / "bridge" / "launch.py",
                            "--version", version, "--dest", player], check=True)
            code = player.read_text("utf-8")
            assert out.with_suffix(".lua").read_text("utf-8") in code
            modules = ("fit", "attach", "interaction", "hold", "systems", "overhead",
                       "routing", "manifest", "operations", "instruments", "boarding", "uld", "trailer", "cases", "cabinOps", "flight", "deck", "live")
            sequence = "\n".join((CABIN / "src" / (name + ".lua")).read_text("utf-8-sig")
                                 for name in modules)
            assert code.endswith(sequence)
            assert "GATE_LOAD_FAILED preview only" in code.splitlines()[0]
            assert "package.loadlib" not in code
            cargo = freight.cargo_script(data["plan"])
            assert "loadLayoutFunction(" not in cargo
            ids,_,_,_,_,tags,_ = freight.fixed_grid(data["plan"])
            assert list(map(int, re.findall(r"\d+",cargo.splitlines()[0]))) == ids
            encoded = {int(tag): list(map(int, slots.split(",")))
                       for tag,slots in re.findall(r"\[(\d+)\]=\{([\d,]+)\}",cargo)}
            assert encoded == {tag: sorted(ids[b] for b in range(len(ids)) if mask & (1<<b))
                               for mask,tag in tags.items()}
            assert not re.search(r"spawn\([^,]+,\s*['\"]TJHazard", code)
            assert all(tag not in code for tag in ("EventQA", "SpillQA", "EVENT_DONE"))
            # The panel and the physical boarding key share the same text
            # helper. Neither may add a screen-space overlay.
            instruments = (CABIN / "src/instruments.lua").read_text("utf-8")
            assert code.count(instruments) == 1
            check_panels(instruments, data["plan"])
            assert "makePrompt" not in code and "K2_DrawText" not in code.replace(instruments, "")
            assert instruments.count(":K2_DrawText(") == 1
            boarding = (CABIN / "src/boarding.lua").read_text("utf-8")
            assert "g.s.GatePax" in boarding and "a.GateStage==2" in boarding
            assert "K2_AttachToComponent(desk," in boarding and "AddToViewport" not in boarding
            assert "ServerInteract(" not in boarding and "acceptNext()" in boarding
            for text in ("BeginDrawCanvasToRenderTarget", "EndDrawCanvasToRenderTarget",
                         "pcall(paint,cv.Canvas", "mesh:SetCollisionEnabled(0)",
                         "g.p.F", "m.zones", "m.cells", "v.targets"):
                assert text in instruments
            # The base game owns localized failure names, repair directions and audio.
            # A failure or normal status must not become another PFD, F8 or TTS line.
            for key in ("Instruments.status", "screen.Text:ToString()", "self:say(status)", "flightIssue("):
                assert key not in sequence
            pfd = instruments.split("frame(0,0,800,700,6)", 1)[1].split("frame(800,0,640,588,5)", 1)[0]
            assert "status" not in pfd and "SPD  KT" in pfd and "ALT  M" in pfd
            for text in ("Server", "InputKey", "RegisterHook", "io.open", "SetVisibility",
                         "SetHiddenInGame", "SetWorld", "SetRelative", "AddToViewport",
                         "MultiToast", "ForceNetUpdate", "spawn("):
                assert text not in instruments
            assert not re.search(r"\.(?:[A-Z]\w*|b[A-Z]\w*)\s*=(?!=)", instruments)
            assert "K2_DrawText" not in (CABIN / "src/multiplayer.lua").read_text("utf-8")
            for key in ("油路渗漏","自动驾驶跳闸","备用电源过热","cgX","cgY","cargoKg","F1 选择难度"):
                assert key not in code
            assert not re.search(r"\.(Fuel|Roll|Pitch|Hull|bPower|bEng0|bEng1)\s*=(?!=)", code)
            # Reject fake tickets and success states even if a scripted flight ends.
            assert not re.search(r"\.(SeatsTaken|SeatIndex|GatePax|bSelected|PState|Need|NeedStart|NeedDeadline)\s*=(?!=)", code)
            assert not re.search(r"spawn\(\w+,\s*['\"]TJPassenger", code)
            assert all(i not in code for i in ("startClimb(", "climbStep(", "serviceHazards(", "SetMovementMode(5"))
            assert all(i not in code for i in ("transferCabinBags", "reclaimDropped", "ServerUse(", "SetActorTickEnabled("))
            assert "TJCrew:ServerRelease" in code
            # Neither the standalone script nor co-op may rewrite the item
            # under another player or submit a synthetic placement request.
            runtime = code + (CABIN / "src/multiplayer.lua").read_text("utf-8")
            assert all(k not in runtime for k in ("TJCrew:ServerWorkCargo", "ServerWorkCargo(",
                       "CargoTie.bTurned=", "cargoViews", "shareView", "offGrid"))
            assert runtime.count(":OnRep_CargoTie()") == 1
            assert runtime.count("initializeExistingCargo()") == 2
            assert runtime.index(" g.hold:reset()") < runtime.rindex(" initializeExistingCargo()") < runtime.index("out('MP_CLIENT'")
            assert not re.search(r"\.CargoTie\.(Cells|bTurned)\s*=(?!=)", runtime)
            assert all(i not in code for i in ("ServerInteract(", "ServerRelease(", "monitorCockpit(",
                                               "ServerClimbOff(", "ServerStowHeld("))
            assert not re.search(r"[\x27\x22]F[45679][\x27\x22]", code)
            assert "F8" in code and "F10" in code
            assert all(i not in code for i in ("SetWorldOriginLocation", "GetWorldOriginLocation", "framePending",
                "ServerWorkCargo(", "ServerGrab(", "CargoTie.bTurned=", "GrabComponentAtLocation",
                "SetActorTickEnabled", "strap_fasten", "strap_release", "hold:place(", "hold:press("))
            assert "SetGlobalTimeDilation" not in code and "ServerPilot(" not in code


if __name__ == "__main__":
    run()

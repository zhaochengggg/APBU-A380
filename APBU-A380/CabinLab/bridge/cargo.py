"""Project the demo's two grids onto adjacent, real cells in the layout."""
from math import isfinite
from ladders import fmt


def groups(plan):
    # Numbered like aimSlots, including independent pairs of short racks.
    available = {}
    for mount in plan["mounts"]:
        rail, cols = mount["rail"], mount["cols"]
        points = mount["points"]
        if len(points) != cols * 2 or cols < 1 or mount["a"] % 360 != 0:
            raise ValueError("原版货位需沿机身正向布置，每组两排")
        for index, (x, y, z) in enumerate(points):
            if not all(isfinite(v) and abs(v) < 9000 for v in (x, y, z)):
                raise ValueError("货位坐标有误")
            row = index // cols
            if not rail and y >= 0:
                raise ValueError("原版矮架从过道往左放入，需位于负 Y 侧")
            key = (rail, round(x, 3), round(y, 3), round(z, 3), row)
            if key in available:
                raise ValueError("货位重叠")
            available[key] = len(available) + 1
    windows = []
    used = set()
    for (rail, x, y, z, row), identifier in available.items():
        if row:
            continue
        columns, pitch, offset = (3, 88, 8) if rail else (4, 84, 0)
        mask = {}
        for k in range(columns):
            pair = []
            for j in range(2):
                key = (rail, round(x + k*pitch,3), round(y + (80*j if rail else 0),3),
                       round(z + (0 if rail else 72.5*j),3), j)
                pair.append(available.get(key))
            if not all(pair):
                break
            for j, cell in enumerate(pair):
                mask[cell] = offset + columns*j + k
        # Prefer the full width. At an isolated short rack the projection
        # stops at the actual end face, not at the next imaginary column.
        if len(mask) < 2*columns and identifier in used:
            continue
        if rail and len(mask) != 6:
            raise ValueError("原生地绑轨道需要连续三列或更多")
        if len(mask) < 2:
            raise ValueError("需要相邻两排的标准货位")
        windows.append((rail, x, y, z, mask))
        used.update(mask)
    if len(used) != len(available):
        raise ValueError("货位间距与原版不一致")
    return windows


def floor_data(x, y, z, cols):
    # First and second rows have centres at y and y+80. All authored
    # surfaces include the game's .55 cm settling allowance.
    left, bottom, mid = x-44, z-.55, y+40
    return [left, left+88*cols, bottom, y-41, y+120, mid, y-40, bottom+40,
            -left, -(left+88), bottom+152, mid]


def shelf_data(x, y, z, cols):
    left, face, bottom = x-42, y+40, z-.55
    return [left, left+84*cols, face-5, face, bottom-11, bottom+72.5+69,
            bottom+72, bottom, bottom+72.5, -left, -(left+84), face-80, -face-2, -face-3]


def cargo_header(plan):
    aft, fore, floor, ceiling = plan["hull"][2][:4]
    width = max(abs(y)+w*.5 for typ, _, y, _, _, w, *_ in plan["boxes"] if typ == "deck2")
    values = [aft-30,fore+9,ceiling,width+5,aft,fore,floor+10,ceiling,width]
    def table(values, f32=False):
        return "{" + ",".join(fmt(x, "f" if f32 and i == len(values)-1 else "")
                             for i,x in enumerate(values)) + "}"
    floors, racks, methods = [], [], []
    for i,(rail,x,y,z,mask) in enumerate(groups(plan),1):
        kind = "floor" if rail else "rack"
        data = (floor_data if rail else shelf_data)(x,y,z,len(mask)//2)
        target = floors if rail else racks
        target.append(table(data,rail))
        methods.append(f'extern "C" __declspec(dllexport) int CabinLabCargo{i}(void*) {{\n'
                       f'    auto p=cargo27472029::installed; if (!p) return 0;\n'
                       f'    p->{kind}={kind}Rows[{len(target)-1}]; return 1;\n}}\n')
    # A layout without one of the banks has an empty selection interval.
    if not floors:
        floors.append(table(floor_data(aft,0,floor,0),True))
    if not racks:
        racks.append(table(shelf_data(aft,-130,floor,0)))
    return ("constexpr CargoFloor floorRows[]={\n" + ",\n".join(floors) + "};\n"
            "constexpr CargoRack rackRows[]={\n" + ",\n".join(racks) + "};\n"
            "constexpr CargoSpace initialCargo=" + table(values)[:-1] +
            ",floorRows[0],rackRows[0]};\n" + "".join(methods))


def cargo_script(plan, path):
    rows = ["local cargoViews={}"]
    for i,(rail,x,y,z,mask) in enumerate(groups(plan),1):
        bits = ",".join(f"[{cell}]={bit}" for cell,bit in mask.items())
        mx = x + (len(mask)//2-1)*(44 if rail else 42)
        rows.append(f"cargoViews[{i}]={{rail={str(rail).lower()},x={fmt(mx)},y={fmt(y)},"
                    f"map={{{bits}}},load=assert(package.loadlib('{path}','CabinLabCargo{i}'))}}")
    return "\n".join(rows) + "\n"

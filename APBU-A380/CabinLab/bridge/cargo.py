"""Project the demo's two grids onto adjacent, real cells in the layout."""
from math import isfinite, dist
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


def fixed_grid(plan):
    """Compile permanent physical addresses. Only Fit's scratch space uses bits."""
    windows = groups(plan)
    points = [pt for mount in plan["mounts"] for pt in mount["points"]]
    floors = [w for w in windows if w[0]]
    racks = [w for w in windows if not w[0]]
    if not floors:
        raise ValueError("需要地绑区")
    banks=[m for m in plan["mounts"] if m["rail"]]
    if racks and any(w[2:4]!=racks[0][2:4] for w in racks):
        raise ValueError("各组矮架的正面和底面需要对齐")
    shelf_ids = sorted({i for w in racks for i in w[-1]})
    if len(shelf_ids)>255:
        raise ValueError("矮架超出占格编号范围")
    if len(banks)==1:
        floors.sort(key=lambda w:w[1])
        if any(abs(w[1]-floors[0][1]-88*i)>.01 or w[2:4]!=floors[0][2:4]
               for i,w in enumerate(floors)):
            raise ValueError("地绑位必须形成一段连续的双排轨道")
        cols = len(floors)+2
        ground_ids = sorted({i for w in floors for i in w[-1]},
                            key=lambda i: (points[i-1][1],points[i-1][0]))
        ids = shelf_ids+ground_ids
        if len(ground_ids)!=cols*2 or len(ids)>64:
            raise ValueError("此布局的货位超出固定编号表范围")
    else:
        # Two authored banks. Keep the stock solver facing starboard even
        # if an editor serializes the port fixture first (BIT-ZY Cargo4).
        if len(banks)!=2 or banks[0]["cols"]!=banks[1]["cols"]:
            raise ValueError("双侧布局需要两条等长双排地绑区")
        cols=banks[0]["cols"]
        floors.sort(key=lambda w:(-w[2],w[1]))
        right,left=floors[0],floors[cols-2]
        if right[2]<40 or left[2]>-120 or right[3]!=left[3] or cols>22:
            raise ValueError("地绑区必须分居中线两侧、同高，每侧至多 22 列")
        ids=shelf_ids.copy()
        for first in (right,left):
            for row in range(2):
                origin=next(k for k,v in first[-1].items() if v==8+3*row)
                for col in range(cols):
                    cell=origin+col
                    if dist(points[cell-1],(first[1]+88*col,first[2]+80*row,first[3]))>.002:
                        raise ValueError("地绑位间距与原版不一致")
                    ids.append(cell)
        # Native loop bounds compare signed byte immediates.
        if len(ids)>127:
            raise ValueError("双侧地绑和矮架总格数不能超过 127")
    if sorted(ids)!=list(range(1,len(points)+1)):
        raise ValueError("货位未能一一对应")
    # Preserve the original rack and starboard codes. For two floor
    # banks only, the low bit of the native 16-bit field selects the side.
    tags = {1<<i:i+1 for i in range(len(shelf_ids))}
    for side in range(len(banks)):
        index=0
        offset=len(shelf_ids)+2*cols*side
        for width in range(1,4):
            for rows in ((0,), (1,), (0,1)):
                for col in range(cols-width+1):
                    mask=sum(1<<(offset+j*cols+col+i) for i in range(width) for j in rows)
                    index+=1
                    tags[mask]=(index<<8)|side
        if index>255:
            raise ValueError("连续轨道的矩形占格组合超过编码容量")
    def view(w):
        bits = [-1]*14
        for identifier, bit in w[-1].items():
            bits[bit]=ids.index(identifier)
        return bits
    local=[]
    for i in ids:
        w=min((w for w in floors+racks if i in w[-1]),
              key=lambda w:abs(w[1]+(88 if w[0] else 126)-points[i-1][0]))
        local.append((w[-1][i],view(w)))
    return ids, cols, floors, racks, local, tags, [view(w)[:8] for w in racks]


def cargo_header(plan):
    ids,cols,floors,racks,local,tags,shelves=fixed_grid(plan)
    aft,fore,floor,ceiling=plan["hull"][2][:4]
    width=max(abs(y)+w*.5 for typ,_,y,_,_,w,*_ in plan["boxes"] if typ=="deck2")
    values=[aft-30,fore+9,ceiling,width+5,aft,fore,floor+10,ceiling,width]
    def nums(values, f32=False):
        return "{" + ",".join(fmt(x,"f" if f32 and i==len(values)-1 else "")
                               for i,x in enumerate(values)) + "}"
    def seq(values):
        return "{"+",".join(map(str,values))+"}"
    def arr(kind,name,rows):
        return f"constexpr {kind} {name}[]={{\n    "+",\n    ".join(rows)+"};\n"
    points=[pt for mount in plan['mounts'] for pt in mount['points']]
    rack_count=sum(len(m["points"]) for m in plan["mounts"] if not m["rail"])
    def box(code,i):
        x,y,z=points[i-1]
        floor=code>=rack_count
        d=44 if floor else 42
        z-=.55
        return "{"+nums([x-d,y-40,z])+","+nums([x+d,y+40,z+(152 if floor else 72)])+",1,{}}"
    geom="constexpr CargoSpace initialCargo="+nums(values)[:-1]+",\n    "
    rack_origin=racks[0][1:4] if racks else (-9000,-9000,-9000)
    geom+=nums(floor_data(*floors[0][1:4],cols),True)+",\n    "+nums(shelf_data(*rack_origin,4))+"};\n"
    geom+=f"constexpr int cargoCols={cols},cargoRacks={rack_count},cargoCount={len(ids)};\n"
    geom+=arr("CellBox","cargoBoxes",[box(code,i) for code,i in enumerate(ids)])
    geom+=arr("CellQuery","queries",["{"+str(bit)+","+seq(m)+"}" for bit,m in local])
    # Keep a harmless empty projection for a floor-only layout.
    faces=["{"+fmt(racks[0][1]-w[1])+","+seq(row)+"}" for w,row in zip(racks,shelves)]
    geom+=arr("RackFace","rackFaces",faces or ["{0,"+seq([-1]*8)+"}"])
    if len(ids)-rack_count==4*cols:
        return geom+arr("TieShape","shapes",[
            "{{"+hex(mask & ((1<<64)-1))+"ULL,"+hex(mask>>64)+"ULL},"+str(t)+"}"
            for mask,t in tags.items()])
    return geom+arr("TieShape","shapes",["{"+hex(mask)+"ULL,"+str(t)+"}" for mask,t in tags.items()])


def cargo_script(plan):
    ids,_,_,_,_,tags,_=fixed_grid(plan)
    mapping="local fixedCells={"+",".join(map(str,ids))+"}\n"
    shapes=[]
    for mask,tag in tags.items():
        cells=sorted(i for bit,i in enumerate(ids) if mask&(1<<bit))
        shapes.append("["+str(tag)+"]={"+",".join(map(str,cells))+"}")
    return mapping+"local tiedCells={"+",".join(shapes)+"}\n"

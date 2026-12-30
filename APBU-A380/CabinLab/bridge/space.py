"""Layout inputs for TrashJet's built-in volume tests and tool returns."""
from ladders import fmt

def dimensions(plan):
    deck, upper, hold=plan["hull"]
    wing=[b for b in plan["boxes"] if b[0]=='wing']
    y0=plan["width"]*.5
    radius=y0-8
    aft=min(deck[0],upper[0],hold[0])-12
    fore=deck[1]+12
    taper=upper[1]
    if not aft<taper<fore or not 80<=radius<500:
        raise ValueError("机身边界不完整")
    z=hold[2]
    crown=plan["roofZ"]
    # Project the original allowances onto the collidable wing patches.
    lo=min(b[1]-b[4]/2 for b in wing)
    hi=max(b[1]+b[4]/2 for b in wing)
    tip=max(b[2]+b[5]/2 for b in wing)
    low=min(b[3] for b in wing)-30
    high=max(b[3] for b in wing)+300
    t=plan.get("tools")
    if t is None:
        raise ValueError("需要布置原版工具柜")
    x,y,q,k,s=[t[key] for key in ('x','y','q','scale','s')]
    face=y-s*(plan["toolDepth"]/2+2.5)
    if s not in (-1,1) or not 0.5<=k<=1.01:
        raise ValueError("无效工具柜")
    return dict(aft=aft,fore=fore,taper=taper,radius=radius,slope=(radius*.36)/(fore-taper),
        lower=z-12,upper=crown,roofEdge=crown-52,roofLimit=crown+268,
        # No aft ground ramp projecting through the tail of this plane.
        sill=aft+12,tailSlope=0,wingStart=y0-11,outer=tip+25,
        trailing=lo-20,leading=hi+20,wingMin=low,wingMax=high,
        wideTrail=lo-40,wideLead=hi+40,wideTip=tip+55,
        closetX=x,closetY=y,closetZ=q,scale=k,sign=s,
        direction=s*.12,aimY=face,minY=min(face+s*6,face-s*159),maxY=max(face+s*6,face-s*159),
        minX=x-145*k,maxX=x+145*k,hitMinX=x-122*k,hitMaxX=x+122*k,hitMinZ=q+5,hitMaxZ=q+196,
        mainLow=deck[2]-10,mainHigh=min(upper[2],deck[3]+6),
        mainLandingF=deck[2]+2.5,radiusF=radius,rootF=y0-11,spanF=1/(tip+25-(y0-11)))

def envelope(plan):
    fields=dimensions(plan)
    rows=plan['damageRows']
    if (len(rows)!=5 or len(set(r[0] for r in rows))!=5 or
        any(abs(y-rows[0][1])>1.5 or abs(z-rows[0][2])>.1 for _,y,z in rows)):
        raise ValueError("需要五对同高度、侧壁平直的舷窗")
    # Stock breakage and hammer checks use the row coordinate + 20 cm.
    extent=sum(w[1] for w in rows)/5+3.38
    fields.update(leftGlass=-extent,rightGlass=extent,glassZ=rows[0][2],
                  windowRows=[w[0]-20 for w in rows])
    aft, fore=plan['hull'][0][:2]
    floor=plan['hull'][2][2]
    roof=plan['roofZ']
    # Original offsets relative to the floor (0) and the roof (252).
    fields.update(centerLo=floor-10,centerHi=roof+60,headLimit=roof-6,footLimit=floor-5,searchTop=roof+48,
             cabinFront=fore-160,aisleFront=plan['entry']['x'],aisleAft=aft+90,cabinBack=-aft-22)

    # Preserve the game's cockpit-only capture volume and trolley park test.
    # The dock rails, trolley and automatic return all use one layout anchor.
    dx, z = plan['pilot']['dx'], plan['baseZ']
    dock = plan['dock']
    if len(dock) != 3 or abs(dock[2]-z) > .01:
        raise ValueError("餐车停靠位应在主舱地面")
    fields.update(monitorAft=1075+dx,monitorFront=1330+dx,
                  monitorBottom=z-30,monitorTop=z+270,
                  dock=dock,dockCeiling=dock[2]+40)

    # Same pan origin used to position SM_Toilet in fit.lua. The game owns
    # the source offset and spreads water from the resulting hazard.
    lavs = plan["wcs"]
    if not lavs or len(lavs[0]["pan"]) != 3:
        raise ValueError("缺少原版马桶的安装位置")
    main, upper = (h[2] for h in plan["hull"][:2])
    pan = lavs[0]["pan"]
    if not main < upper or pan[2] not in (main, upper):
        raise ValueError("马桶与客舱地板高度不一致")
    fields.update(pan=pan,mainFloor=main,upperFloor=upper)

    def value(key, number):
        if key in ("dock", "pan"):
            return '{' + ','.join(fmt(x) for x in number) + '}'
        if key == 'windowRows':
            return '{' + ','.join(fmt(x, 'f') for x in number) + '}'
        return fmt(number,'f' if key.endswith('F') or key == 'cabinBack' else '')

    return "constexpr CabinBounds geometry={\n    "+",\n    ".join(
        f"{value(k, v)} /* {k} */" for k,v in fields.items())+"\n};\n"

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
    raw=[fmt(v,'f' if k.endswith('F') else '') for k,v in fields.items()]
    return "constexpr CabinBounds geometry={\n    "+",\n    ".join(
        f"{v} /* {n} */" for n,v in zip(fields,raw))+"\n};\n"

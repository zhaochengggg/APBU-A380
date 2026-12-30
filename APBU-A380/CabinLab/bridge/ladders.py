"""Fit the demo's existing 39-sample climb curve to each installed rail."""
from math import hypot, isfinite
from bisect import bisect_right

def sample(points):
    distance=[0.]
    for a,b in zip(points,points[1:]):
        step=hypot(a[0]-b[0],a[1]-b[1])
        if not 0.01<step<1000:
            raise ValueError("无效梯段")
        distance.append(distance[-1]+step)
    if not 90 < distance[-1] < 2200:
        raise ValueError("竖梯长度超出范围")
    result=[]
    for i in range(39):
        d=distance[-1]*i/38
        j=min(len(points)-1,bisect_right(distance,d))
        f=(d-distance[j-1])/(distance[j]-distance[j-1])
        y,z=[a+(b-a)*f for a,b in zip(points[j-1],points[j])]
        result.append((y,z,d))
    for i,(y,z,d) in enumerate(result):
        y0,z0,_=result[max(0,i-1)]
        y1,z1,_=result[min(38,i+1)]
        norm=hypot(y1-y0,z1-z0)
        yield y,z,(z1-z0)/norm,(y0-y1)/norm,d

def fmt(v,suffix=''):
    if not isfinite(v) or abs(v)>10000:
        raise ValueError("无效竖梯坐标")
    return f"{v:.7f}"+suffix

def profile(tag,rail,lower,upper):
    x=rail[0][0]
    if not all(abs(pt[0]-x)<.01 for pt in rail):
        raise ValueError("竖梯应在同一横截面")
    knots=list(sample([(pt[1],pt[2]) for pt in rail]))
    end_y,end_z,_,_,length=knots[-1]
    split=(lower[2]+upper[2])*.5
    # Native character has a 66 cm half-height. Dismount offsets are
    # expressed as capsule centres, not the surface of the step.
    fl=[length,end_y,end_y-1,end_z,upper[2]-66,66-lower[2],end_z+24,end_z+104,0]
    lines=[f"constexpr Rail {tag}={{", "    {"]
    lines.extend("        {"+','.join(fmt(v,'f') for v in row)+"}," for row in knots)
    lines+=["    },","    "+','.join(fmt(a,'f') for a in fl)+",",
            "    "+','.join(fmt(a) for a in (x,-x,split,split+42,end_y-10,0)) + ","]
    for a in [lower,upper]:
        lines.append("    {"+','.join(fmt(v) for v in a)+"},")
    lines.append("    1" if tag=='exterior' else "    0")
    return '\n'.join(lines+["};",""])

def ladders(plan):
    w=plan['service']['ladder']
    x=w['x']
    wing=profile('exterior',w['rungs'],[x,w['path'][0][1],w['foot']+70],[x,30,plan['roofZ']+68.5])
    h=plan.get('hatch')
    if h:
        x,y=h['x'],h['y']
        inner=profile('cabin',h['rungs'],[x,y,h['q']+68.5],[x+h['l']/2+35,y,h['ht']+68.5])
    else:
        inner='constexpr Rail cabin=exterior;\n'
    return wing+inner

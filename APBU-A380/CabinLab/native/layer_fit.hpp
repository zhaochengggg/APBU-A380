#pragma once
// Include after the generated cabin tables. All positions are aircraft-local.
extern "C" int CrossesFloor(const layers::Point* start,const layers::Point* end) {
    // Nearly all cone candidates are on the same side of both floors.
    const double low=start->z<end->z?start->z:end->z;
    const double high=start->z<end->z?end->z:start->z;
    if((low>=geometry.upperFloor) || (high<=holdCeiling)
       || (low>=geometry.mainFloor && high<=mainCeiling)) return 0;
    for(const auto& slab:slabs) if(slab.crosses(*start,*end)) return 1;
    return 0;
}

namespace layers {
using byte=unsigned char;
template<typename T> inline T field(const byte* address,size_t offset) {
    T value;
    memcpy(&value,address+offset,sizeof value);
    return value;
}
struct Route { Point* data; int count, max, cursor; };
static_assert(sizeof(Point)==24 && offsetof(Route,cursor)==16);
inline double limit(double x,double lo,double hi) { return x<lo?lo:x>hi?hi:x; }

// A stock get-up trace starts 40 cm above the fallen torso. Near the
// upper sidewall it can hit the curved shell. Just under a deck it can
// hit the floor above. Test the proposed upright capsule on the actual
// supporting panel before the native get-up consumes the landing point.
// No running pose, ticket, timer or movement state is touched.
extern "C" void FitStand(const Point* hip,Point* result,float half,float radius) {
    if(!(radius>0 && half>=radius && half<120)) return;
    const bool upper=hip->z>=geometry.upperFloor;
    const double floor=upper?geometry.upperFloor:geometry.mainFloor;
    const double ceiling=upper?upperCeiling:mainCeiling;
    if(!(hip->z>=floor && hip->z<ceiling)) return;
    const Solid* support=nullptr;
    for(const auto& s:slabs) {
        if(s.top==floor && hip->x>=s.left && hip->x<=s.right &&
           hip->y>=s.nearY && hip->y<=s.farY) {support=&s;break;}
    }
    if(!support) return; // No floor under the torso: stairs and exterior.
    const double standZ=floor+half+2.5;
    if(standZ+half>=ceiling) return;
    bool invalid=result->z<floor+half-.5 || result->z+half>ceiling;
    double lo=support->nearY,hi=support->farY;
    bool left=false,right=false;
    for(const auto& panel:standingFaces) {
        if(panel.floor!=floor || hip->x<panel.left || hip->x>panel.right) continue;
        const double ny=panel.ny,nz=panel.nz;
        if(hip->y*ny+hip->z*nz>panel.offset+1) return;
        const double margin=radius+(half-radius)*(nz<0?-nz:nz)+1.5;
        if(result->y*ny+result->z*nz+margin>panel.offset) invalid=true;
        const double free=panel.offset-margin-standZ*nz;
        if(ny>.00001) {
            right=true;
            if(hi>free/ny) hi=free/ny;
        } else if(ny<-.00001) {
            left=true;
            if(lo<free/ny) lo=free/ny;
        } else if(free<0) return;
    }
    if(!invalid || !left || !right || lo>hi) return;
    // Use the stock settling allowance and the nearest point on the
    // same continuous slab. Do not cross a stair cut or pull in a fall.
    *result={hip->x,limit(hip->y,lo,hi),standZ};
}

// The first path read follows the native state transition and path builder.
// The same points are used for steering and the native 3.5 s stuck check.
// No allocation, insertion or changes to path length, cursor or timers.
extern "C" void FitFlightPath(const byte* actor) {
    const auto state=actor[0x940];
    if(state!=4 && state!=5) return;
    const auto path=field<Route>(actor,0xb68);
    if(!path.data || path.cursor!=0 || path.count<1 || path.count>path.max || path.count>12) return;
    const auto root=field<const byte*>(actor,0x1b8);
    if(!root) return;
    const auto here=field<Point>(root,0x210);
    if(!(here.z>=geometry.mainFloor && here.z<=geometry.upperFloor+250)) return;
    const Lane& lane=lanes[here.z>=geometry.upperFloor?1:0];
    Point* p=path.data;
    // A pursuit can end at an actual scene position. Never remap the live
    // endpoint, the outside airport path, or previously converted points.
    bool fixed=true;
    for(int i=0;i<path.count;++i) {
        if(p[i].z!=0) fixed=false;
        else p[i].z=lane.floor;
    }
    if(!fixed) return;
    if(state==5) {
        const int seat=field<int>(actor,0x990);
        if(seat<0 || seat>=int(sizeof(approaches)/sizeof(approaches[0]))) return;
        const auto& goal=approaches[seat];
        if(goal.z!=lane.floor) return;
        // Stock return builds one to three approach points. Its pair index
        // and odd/even side do not identify the third seat of an A380 row.
        p[path.count-1]=goal;
        if(path.count>=2) p[path.count-2]={goal.x,lane.center,lane.floor};
        if(path.count>=3) p[path.count-3]={here.x,lane.center,lane.floor};
        return;
    }
    if(path.count!=2 || actor[0x914]) return;
    auto& target=p[1];
    if(p[0].x==85 && target.x==85 && (target.y==140 || target.y==-140)) {
        // The stock troublemaker heads for a wing exit. Keep the selected
        // side and behaviour. Never transfer upstairs passengers downstairs.
        p[0]={wingExitX,lane.center,lane.floor};
        target.x=wingExitX;
        return;
    }
    // Original random aisle band is [-1000,950], or [780,960] for
    // front-seeking travellers. Keep both draws and the order of the steps.
    const bool front=field<int>(actor,0x928)==3 && !actor[0xbd4];
    const auto fraction=front?(target.x-780)/180:(target.x+1000)/1950;
    const auto lo=front?lane.front-180:lane.rear;
    p[0].y=lane.center+limit(p[0].y,-30,30)*lane.jitter/30;
    target.x=lo+(lane.front-lo)*limit(fraction,0,1);
    target.y=lane.center+limit(target.y,-50,50)*lane.jitter/50;
}
}

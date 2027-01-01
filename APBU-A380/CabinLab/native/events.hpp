// 27809580 aircraft-local event operands. Do not redirect the shared Unreal
// constants: the same values also represent unit vectors, forces and timers.
#pragma once
extern "C" {
    void ImpactWater();
    void TrailWater();
    void TrailWaterLate();
    void ItemFire();
    void PassengerFire();
    void RandomFire();
    void SpreadFire();
    void FloodNormal();
    void FlapSound();
    void WalkPath();
    void StandSurface();
    void FireRange();
    void ItemRange();
    void CrewRange();
    void PassengerRange();
    void SlipHeight();
    void FloodPassengers();
    void BinPassengers();
    void CheckBinHeight();
    void DropBinBag();
}
using HeightFn=void (*)();
struct alignas(16) EventPoint { double x,y,z,padding=0; };
struct EventLayout {
    EventPoint chime,breaker,panel,ramp,flood,birds,gear,thunder;
    double lightning[5][3];
    double hold,grill,microwave;
    float bagZ,upperBagZ,floodStart;
    float cargoScale,cargoOffset,mainScale,mainOffset;
    HeightFn impact=ImpactWater,trail=TrailWater,trailLate=TrailWaterLate,explosion=ItemFire,firework=PassengerFire;
    HeightFn ignition=RandomFire,spread=SpreadFire,normal=FloodNormal,flaps=FlapSound;
    HeightFn path=WalkPath, aim=FireRange, slip=SlipHeight;
    HeightFn loose=ItemRange, crew=CrewRange, passenger=PassengerRange;
    HeightFn splash=FloodPassengers, overhead=BinPassengers;
    HeightFn shelf=CheckBinHeight, drop=DropBinBag, stand=StandSurface;
};
namespace events {
using byte=unsigned char;
struct Read { int at,stock; size_t field; };
#define E(field) offsetof(EventLayout,field)
constexpr Read reads[]={
    // The same flood origin feeds the sound, particles and nearby reactions.
    {0x4a8b1da,0x8614670,E(flood)}, {0x4a8b211,0x78afba0,E(flood)+16},
    {0x4a8b247,0x85e41d0,E(floodStart)},
    // Keep relative XY for kitchen fires. The microwave's base is above
    // the floor so its own Z must not be used for the flame.
    {0x4b23020,0x78afba0,E(grill)}, {0x4b233cb,0x78e0598,E(microwave)},
    {0x4a90e57,0x8613758,E(cargoScale)}, {0x4a90e5f,0x8601578,E(cargoOffset)},
    {0x4a90e69,0x8613794,E(mainScale)}, {0x4a90e71,0x85e41b8,E(mainOffset)},
    // Lightning endpoints, thunder and birds.
    {0x4a8d743,0x98f4800,E(lightning)},
    {0x4a8dcb8,0x7e25d00,E(thunder)}, {0x4a8dce7,0x8297f68,E(thunder)+16},
    {0x4a8fae7,0x8613f60,E(birds)}, {0x4a8faf4,0x85ed5a0,E(birds)+16},
    // Gear fault and switch. The separate impulse is not a sound origin.
    {0x4a8b493,0x85ed870,E(gear)}, {0x4a8b4e6,0x85ed870,E(gear)},
    {0x4a9da5e,0x85ed870,E(gear)},
    // Ramp opening, power loss (direct or lightning), power restoration.
    {0x4a8f928,0x98f4438,E(ramp)}, {0x4a8f94c,0x98f4448,E(ramp)+16},
    {0x4a9e180,0x85ed840,E(chime)}, {0x4a9e1a4,0x79ed160,E(chime)+16},
    {0x4a8caec,0x85ed840,E(chime)}, {0x4a8cb10,0x79ed160,E(chime)+16},
    {0x4a8ebed,0x86148c0,E(breaker)}, {0x4a8ec11,0x822ef08,E(breaker)+16},
    // Seat belt fault and switch.
    {0x4a8299b,0x85ed840,E(chime)}, {0x4a829e7,0x85ed840,E(chime)},
    {0x4a829bc,0x79ed160,E(chime)+16},
    {0x4a9d90a,0x85ed840,E(chime)}, {0x4a9d935,0x79ed160,E(chime)+16},
    // AP disconnect, course warnings and failed engage at the flight deck.
    {0x4a8c830,0x8613eb0,E(panel)}, {0x4a8c851,0x78dc6e8,E(panel)+16},
    {0x4a949bc,0x8613eb0,E(panel)}, {0x4a949d8,0x78dc6e8,E(panel)+16},
    {0x4a94b67,0x8613eb0,E(panel)}, {0x4a94b83,0x78dc6e8,E(panel)+16},
    {0x4a9737b,0x8613eb0,E(panel)}, {0x4a973a7,0x78dc6e8,E(panel)+16},
    {0x4a9d8bc,0x8613eb0,E(panel)}, {0x4a9d8d1,0x78dc6e8,E(panel)+16},
    {0x4a9e0b6,0x8613eb0,E(panel)}, {0x4a9e0f5,0x8613eb0,E(panel)},
    {0x4a9e0c5,0x78dc6e8,E(panel)+16}
};
struct Surface {int at,size; size_t field; const char* original;};
constexpr Surface surfaces[]={
    // Stock eligibility and drop use the same existing item. Preserve
    // ownership, side, selection order, random scatter and item count.
    {0x4a89192,11,E(shelf),"\x66\x0f\x2f\xc7\x0f\x10\x89\x10\x01\x00\x00"},
    {0x4a89434,8,E(drop),"\xf3\x0f\x58\x05\x00\xa7\xb8\x03"},
    {0x49d3a00,8,E(stand),"\x45\x33\xc9\xc6\x44\x24\x20\x01"},
    {0x4a647d0,7,E(path),"\x48\x63\x93\x78\x0b\x00\x00"},
    {0x4a025bd,8,E(aim),"\x66\x0f\x51\xc2\x66\x0f\x5a\xd8"},
    {0x4a0273a,8,E(loose),"\xf2\x0f\x51\xc2\x66\x0f\x5a\xf0"},
    {0x4a029c3,8,E(crew),"\x66\x0f\x51\xc2\x66\x0f\x5a\xe8"},
    {0x4a02db2,8,E(passenger),"\x66\x0f\x51\xc2\x66\x0f\x5a\xf0"},
    {0x494b8d4,9,E(slip),"\xf2\x0f\x5c\x44\x24\x50\x0f\x54\xc6"},
    {0x4a8b3e6,12,E(splash),"\xf2\x0f\x59\xc0\xf2\x0f\x59\xc9\xf2\x0f\x58\xc1"},
    {0x4a89676,12,E(overhead),"\xf2\x0f\x59\xc0\xf2\x0f\x59\xc9\xf2\x0f\x58\xc1"},
    {0x4a4d5bf,8,E(impact),"\xf2\x0f\x10\x05\xd9\x25\xe6\x02"},
    {0x4a4d6ea,8,E(impact),"\xf2\x0f\x10\x05\xae\x24\xe6\x02"},
    {0x4a5c303,6,E(trail),"\xf2\x44\x0f\x11\x55\xb0"},
    {0x4a5d02d,6,E(trailLate),"\xf2\x44\x0f\x11\x5d\xb0"},
    {0x4a4f9ea,8,E(explosion),"\xf2\x0f\x10\x05\xa6\x0b\xe9\x02"},
    {0x4a4ff82,8,E(explosion),"\xf2\x0f\x10\x05\x0e\x06\xe9\x02"},
    {0x4a78bcf,8,E(firework),"\xf2\x0f\x10\x05\xc1\x79\xe6\x02"},
    {0x4a90e75,8,E(ignition),"\xf2\x0f\x10\x0d\x1b\xf7\xe4\x02"},
    {0x494a5e3,8,E(spread),"\xf2\x0f\x10\x05\xad\x5f\xf9\x02"},
    {0x4a8b14c,6,E(flaps),"\xf2\x0f\x11\x44\x24\x40"},
    {0x4a9d9ea,6,E(flaps),"\xf2\x0f\x11\x44\x24\x40"},
    {0x4a8b319,7,E(normal),"\xf2\x44\x0f\x11\x44\x24\x70"}
};
#undef E
inline bool matches(const byte* base) {
    // Check torso, capsule size fields and the landing argument together.
    if(memcmp(base+0x49d360d,"\x48\x8d\x55\x98",4) ||
       memcmp(base+0x49d39a4,"\x48\x8b\x83\x38\x03\x00\x00",7) ||
       memcmp(base+0x49d39b8,"\xf3\x0f\x10\x9b\x5c\x07\x00\x00",8) ||
       memcmp(base+0x49d39db,"\xf3\x0f\x10\x80\x9c\x05\x00\x00",8) ||
       memcmp(base+0x49d3a08,"\x45\x33\xc0\x48\x8d\x54\x24\x78",8)) return false;
    for(auto r:reads) {
        int delta;
        memcpy(&delta,base+r.at,4);
        if(delta!=r.stock-r.at-4 || r.field>=sizeof(EventLayout)) return false;
    }
    for(auto s:surfaces)
        if(memcmp(base+s.at,s.original,s.size)) return false;
    return true;
}
inline void fit(byte* base,const EventLayout* layout) {
    const int table=int(uintptr_t(layout)-uintptr_t(base));
    for(auto r:reads) {
        const int delta=table+int(r.field)-r.at-4;
        memcpy(base+r.at,&delta,4);
    }
    for(auto s:surfaces) {
        const int delta=table+int(s.field)-s.at-6;
        memcpy(base+s.at,"\xff\x15",2);
        memcpy(base+s.at+2,&delta,4);
        memset(base+s.at+6,0x90,s.size-6);
    }
}
}

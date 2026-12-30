// 27472029 aircraft-local event operands. Do not redirect the shared Unreal
// constants: the same values also represent unit vectors, forces and timers.
#pragma once
extern "C" {
    void ImpactWater();
    void TrailWater();
    void ItemFire();
    void PassengerFire();
    void RandomFire();
    void SpreadFire();
    void FloodNormal();
    void FlapSound();
    void WalkPath();
    void FireRange();
    void ItemRange();
    void CrewRange();
    void PassengerRange();
    void SlipHeight();
    void FloodPassengers();
    void BinPassengers();
}
using HeightFn=void (*)();
struct alignas(16) EventPoint { double x,y,z,padding=0; };
struct EventLayout {
    EventPoint chime,breaker,panel,ramp,flood,birds,gear,thunder;
    double lightning[5][3];
    double hold,grill,microwave,lipRight,lipLeft,lipZ;
    float binRearScale,binRearOffset,binFrontScale,binFrontOffset,bagZ,floodStart;
    float cargoScale,cargoOffset,mainScale,mainOffset;
    HeightFn impact=ImpactWater,trail=TrailWater,explosion=ItemFire,firework=PassengerFire;
    HeightFn ignition=RandomFire,spread=SpreadFire,normal=FloodNormal,flaps=FlapSound;
    HeightFn path=WalkPath, aim=FireRange, slip=SlipHeight;
    HeightFn loose=ItemRange, crew=CrewRange, passenger=PassengerRange;
    HeightFn splash=FloodPassengers, overhead=BinPassengers;
};
namespace events {
using byte=unsigned char;
struct Read { int at,stock; size_t field; };
#define E(field) offsetof(EventLayout,field)
constexpr Read reads[]={
    // The native random branches still choose the side, counts, velocities
    // and scatter. Move the two longitudinal ranges, shelf lip and drops.
    {0x4a94532,0x85fd5e0,E(lipRight)}, {0x4a94560,0x85fd930,E(lipLeft)},
    {0x4a945c2,0x85cff34,E(binRearScale)}, {0x4a945ca,0x85d75d0,E(binRearOffset)},
    {0x4a945d4,0x85fd430,E(binFrontScale)}, {0x4a945dc,0x815f504,E(binFrontOffset)},
    {0x4a945e4,0x85f5280,E(lipZ)}, {0x4a946c3,0x85fd814,E(bagZ)},
    // The same flood origin feeds the sound, particles and nearby reactions.
    {0x4a964ca,0x85fe340,E(flood)}, {0x4a96501,0x789aaa8,E(flood)+16},
    {0x4a96537,0x85d00b0,E(floodStart)},
    // Keep relative XY for kitchen fires. The microwave's base is above
    // the floor so its own Z must not be used for the flame.
    {0x4b2a8ff,0x789aaa8,E(grill)}, {0x4b2aca3,0x78cb498,E(microwave)},
    {0x4a9c027,0x85fd420,E(cargoScale)}, {0x4a9c02f,0x85cd330,E(cargoOffset)},
    {0x4a9c039,0x85fd460,E(mainScale)}, {0x4a9c041,0x85d0098,E(mainOffset)},
    // Lightning endpoints, thunder and birds.
    {0x4a98a33,0x98d9860,E(lightning)},
    {0x4a98fa8,0x7e10ac0,E(thunder)}, {0x4a98fd7,0x82825a8,E(thunder)+16},
    {0x4a9acb7,0x85fdc30,E(birds)}, {0x4a9acc4,0x85d9de8,E(birds)+16},
    // Gear fault and switch. The separate impulse is not a sound origin.
    {0x4a96783,0x85da000,E(gear)}, {0x4a967d6,0x85da000,E(gear)},
    {0x4aa88be,0x85da000,E(gear)},
    // Ramp opening, power loss (direct or lightning), power restoration.
    {0x4a9aaf8,0x98d9498,E(ramp)}, {0x4a9ab1c,0x98d94a8,E(ramp)+16},
    {0x4aa8fe0,0x85d9fd0,E(chime)}, {0x4aa9004,0x79d7f20,E(chime)+16},
    {0x4a97ddc,0x85d9fd0,E(chime)}, {0x4a97e00,0x79d7f20,E(chime)+16},
    {0x4a99edd,0x85fe590,E(breaker)}, {0x4a99f01,0x8219548,E(breaker)+16},
    // Seat belt fault and switch.
    {0x4a8de0b,0x85d9fd0,E(chime)}, {0x4a8de57,0x85d9fd0,E(chime)},
    {0x4a8de2c,0x79d7f20,E(chime)+16},
    {0x4aa876a,0x85d9fd0,E(chime)}, {0x4aa8795,0x79d7f20,E(chime)+16},
    // AP disconnect, course warnings and failed engage at the flight deck.
    {0x4a97b20,0x85fdb80,E(panel)}, {0x4a97b41,0x78c75e8,E(panel)+16},
    {0x4a9fad7,0x85fdb80,E(panel)}, {0x4a9faf3,0x78c75e8,E(panel)+16},
    {0x4a9fc82,0x85fdb80,E(panel)}, {0x4a9fc9e,0x78c75e8,E(panel)+16},
    {0x4aa2152,0x85fdb80,E(panel)}, {0x4aa217e,0x78c75e8,E(panel)+16},
    {0x4aa871c,0x85fdb80,E(panel)}, {0x4aa8731,0x78c75e8,E(panel)+16},
    {0x4aa8f16,0x85fdb80,E(panel)}, {0x4aa8f55,0x85fdb80,E(panel)},
    {0x4aa8f25,0x78c75e8,E(panel)+16}
};
struct Surface {int at,size; size_t field; const char* original;};
constexpr Surface surfaces[]={
    {0x4a75dd0,7,E(path),"\x48\x63\x93\x78\x0b\x00\x00"},
    {0x4a1f5dd,8,E(aim),"\xf2\x0f\x51\xc2\x66\x0f\x5a\xe8"},
    {0x4a1f75b,8,E(loose),"\xf2\x0f\x51\xc2\x66\x0f\x5a\xf0"},
    {0x4a1f9d2,8,E(crew),"\x66\x0f\x51\xc2\x66\x0f\x5a\xe8"},
    {0x4a1fdcb,8,E(passenger),"\x66\x0f\x51\xc2\x66\x0f\x5a\xf0"},
    {0x495b2b4,9,E(slip),"\xf2\x0f\x5c\x44\x24\x50\x0f\x54\xc6"},
    {0x4a966d6,12,E(splash),"\xf2\x0f\x59\xc0\xf2\x0f\x59\xc9\xf2\x0f\x58\xc1"},
    {0x4a94995,12,E(overhead),"\xf2\x0f\x59\xc0\xf2\x0f\x59\xc9\xf2\x0f\x58\xc1"},
    {0x4a5f50f,8,E(impact),"\xf2\x0f\x10\x05\x91\xb5\xe3\x02"},
    {0x4a5f63a,8,E(impact),"\xf2\x0f\x10\x05\x66\xb4\xe3\x02"},
    {0x4a6deb3,6,E(trail),"\xf2\x44\x0f\x11\x55\xd0"},
    {0x4a6ea35,6,E(trail),"\xf2\x44\x0f\x11\x55\xd0"},
    {0x4a618ba,8,E(explosion),"\xf2\x0f\x10\x05\xd6\x9b\xe6\x02"},
    {0x4a61e52,8,E(explosion),"\xf2\x0f\x10\x05\x3e\x96\xe6\x02"},
    {0x4a89e1f,8,E(firework),"\xf2\x0f\x10\x05\x71\x16\xe4\x02"},
    {0x4a9c045,8,E(ignition),"\xf2\x0f\x10\x0d\x4b\xf4\xe2\x02"},
    {0x4959fc3,8,E(spread),"\xf2\x0f\x10\x05\xcd\x14\xf7\x02"},
    {0x4a9643c,6,E(flaps),"\xf2\x0f\x11\x44\x24\x40"},
    {0x4aa884a,6,E(flaps),"\xf2\x0f\x11\x44\x24\x40"},
    {0x4a96609,7,E(normal),"\xf2\x44\x0f\x11\x44\x24\x70"}
};
#undef E
inline bool matches(const byte* base) {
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

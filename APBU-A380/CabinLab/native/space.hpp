// Plane-local bounds used by the 27472029 wind, cleanup, tools and
// placement checks. Preserve the different extents for each operation.
#pragma once
#include <cstddef>
extern "C" void PassengerSurface();
struct CabinBounds {
    double aft,fore,taper,radius,slope,lower,upper,roofEdge,roofLimit;
    double sill,tailSlope,wingStart,outer,trailing,leading,wingMin,wingMax;
    double wideTrail,wideLead,wideTip;
    double closetX,closetY,closetZ,scale,sign;
    double direction,aimY,minY,maxY,minX,maxX,hitMinX,hitMaxX,hitMinZ,hitMaxZ;
    double mainLow,mainHigh;
    float mainLandingF,radiusF,rootF,spanF;
    double leftGlass,rightGlass,glassZ;
    float windowRows[5];
    double centerLo,centerHi,headLimit,footLimit,searchTop;
    double cabinFront,aisleFront,aisleAft;
    float cabinBack;
    double monitorAft,monitorFront,monitorBottom,monitorTop;
    double dock[3],dockCeiling;
    double pan[3],mainFloor,upperFloor;
    void (*passengerSurface)() = PassengerSurface;
};
namespace space27472029 {
using byte=unsigned char;
struct Anchor { int coordinate,stock; std::size_t member; };
constexpr Anchor anchors[]={
    // Toilet overflow and splash sound only. The original pan vector
    // is also used by the stock mesh builder and must remain untouched.
    {0x4a997d9,0x98d9468,offsetof(CabinBounds,pan)},
    {0x4a997ec,0x98d9478,offsetof(CabinBounds,pan)+16},
    {0x4a99802,0x98d9470,offsetof(CabinBounds,pan)+8},
    {0x4a99845,0x98d9468,offsetof(CabinBounds,pan)},
    // The feed refreshes only while the local viewer is inside the cockpit.
    // Translate just this test. Leave power, quality and cadence to TJPlane.
    {0x4a9e124,0x85fd758,offsetof(CabinBounds,monitorAft)},
    {0x4a9e17f,0x85fd790,offsetof(CabinBounds,monitorFront)},
    {0x4a9e1a1,0x85cb1f0,offsetof(CabinBounds,monitorBottom)},
    {0x4a9e1ab,0x802ff68,offsetof(CabinBounds,monitorTop)},
    // Repark only in the original 40 cm band above the relocated dock.
    {0x4a6b2c8,0x79e6d88,offsetof(CabinBounds,dockCeiling)},
    // Broken-window effect and hazard. Same row numbers as the hammer.
    {0x4a8e4be,0x85fd960,offsetof(CabinBounds,leftGlass)},
    {0x4a8e4c8,0x85fd658,offsetof(CabinBounds,rightGlass)},
    {0x4a8e4d0,0x8282598,offsetof(CabinBounds,glassZ)},
    {0x4a8e4d7,0x85faa50,offsetof(CabinBounds,windowRows)},
    {0x4aa9dea,0x85fd960,offsetof(CabinBounds,leftGlass)},
    {0x4aa9df4,0x85fd658,offsetof(CabinBounds,rightGlass)},
    {0x4aa9dfd,0x85faa50,offsetof(CabinBounds,windowRows)},
    // Footprint, enclosed decks and wing span
    {0x4a97148,0x85fd9c0,offsetof(CabinBounds,aft)},
    {0x4a97152,0x85fd788,offsetof(CabinBounds,fore)},
    {0x4a9715c,0x85d7380,offsetof(CabinBounds,taper)},
    {0x4a9716e,0x8219570,offsetof(CabinBounds,radius)},
    {0x4a97176,0x85fd4c8,offsetof(CabinBounds,slope)},
    {0x4a97188,0x8282608,offsetof(CabinBounds,radiusF)},
    {0x4a971b8,0x85fd9c0,offsetof(CabinBounds,aft)},
    {0x4a971de,0x98d9498,offsetof(CabinBounds,sill)},
    {0x4a971e6,0x85d71f0,offsetof(CabinBounds,tailSlope)},
    {0x4a9721e,0x85cb1c8,offsetof(CabinBounds,lower)},
    {0x4a97234,0x85fd788,offsetof(CabinBounds,fore)},
    {0x4a97243,0x85cb1c8,offsetof(CabinBounds,lower)},
    {0x4a9724d,0x85e5300,offsetof(CabinBounds,upper)},
    {0x4a97257,0x85d7380,offsetof(CabinBounds,taper)},
    {0x4a97263,0x8282608,offsetof(CabinBounds,radiusF)},
    {0x4a97271,0x8219570,offsetof(CabinBounds,radius)},
    {0x4a97279,0x85fd4c8,offsetof(CabinBounds,slope)},
    {0x4a972b0,0x85f0bc0,offsetof(CabinBounds,wingStart)},
    {0x4a972ba,0x85fd748,offsetof(CabinBounds,outer)},
    {0x4a972c8,0x85fd968,offsetof(CabinBounds,trailing)},
    {0x4a972d2,0x85f5288,offsetof(CabinBounds,leading)},
    {0x4a972e1,0x85db680,offsetof(CabinBounds,wingMin)},
    {0x4a972eb,0x85d9e00,offsetof(CabinBounds,wingMax)},
    // Crew contact on the wing and roof
    {0x4a97746,0x85db680,offsetof(CabinBounds,wingMin)},
    {0x4a9774f,0x85d9e00,offsetof(CabinBounds,wingMax)},
    {0x4a97758,0x85d7380,offsetof(CabinBounds,taper)},
    {0x4a97792,0x85e5300,offsetof(CabinBounds,upper)},
    {0x4a97851,0x85f0bc0,offsetof(CabinBounds,wingStart)},
    {0x4a9785f,0x85fd748,offsetof(CabinBounds,outer)},
    {0x4a9786d,0x85fd968,offsetof(CabinBounds,trailing)},
    {0x4a9787b,0x85f5288,offsetof(CabinBounds,leading)},
    {0x4a978b5,0x85f0c70,offsetof(CabinBounds,wideTrail)},
    {0x4a978bf,0x85fd6d0,offsetof(CabinBounds,wideLead)},
    {0x4a978cf,0x85fd750,offsetof(CabinBounds,wideTip)},
    {0x4a978e7,0x85fd9c0,offsetof(CabinBounds,aft)},
    {0x4a978f1,0x85fd788,offsetof(CabinBounds,fore)},
    {0x4a97902,0x8219570,offsetof(CabinBounds,radius)},
    {0x4a9790f,0x85fd4c8,offsetof(CabinBounds,slope)},
    {0x4a97921,0x8282608,offsetof(CabinBounds,radiusF)},
    {0x4a9793c,0x85d7348,offsetof(CabinBounds,roofLimit)},
    // Crew and loose bodies
    {0x4a9934e,0x85f0c70,offsetof(CabinBounds,wideTrail)},
    {0x4a99360,0x85fd6d0,offsetof(CabinBounds,wideLead)},
    {0x4a99372,0x85fd750,offsetof(CabinBounds,wideTip)},
    {0x4a99381,0x85db680,offsetof(CabinBounds,wingMin)},
    {0x4a9938b,0x85d9e00,offsetof(CabinBounds,wingMax)},
    {0x4a99395,0x8282608,offsetof(CabinBounds,radiusF)},
    {0x4a993b8,0x85e5300,offsetof(CabinBounds,upper)},
    {0x4a993c2,0x85d7348,offsetof(CabinBounds,roofLimit)},
    {0x4a993d4,0x85fd9c0,offsetof(CabinBounds,aft)},
    {0x4a993de,0x85fd788,offsetof(CabinBounds,fore)},
    {0x4a993e8,0x85d7380,offsetof(CabinBounds,taper)},
    {0x4a993fa,0x8219570,offsetof(CabinBounds,radius)},
    {0x4a99402,0x85fd4c8,offsetof(CabinBounds,slope)},
    // Roof weather
    {0x4aa7b29,0x85fd9c0,offsetof(CabinBounds,aft)},
    {0x4aa7b37,0x85fd788,offsetof(CabinBounds,fore)},
    {0x4aa7b45,0x85d7380,offsetof(CabinBounds,taper)},
    {0x4aa7b57,0x8219570,offsetof(CabinBounds,radius)},
    {0x4aa7b5f,0x85fd4c8,offsetof(CabinBounds,slope)},
    {0x4aa7b86,0x8282608,offsetof(CabinBounds,radiusF)},
    {0x4aa7bb0,0x79d7f20,offsetof(CabinBounds,roofEdge)},
    {0x4aa7bbe,0x85d7348,offsetof(CabinBounds,roofLimit)},
    // Wind distribution along the span
    {0x4aa997e,0x85fd83c,offsetof(CabinBounds,rootF)},
    {0x4aa9986,0x85f8338,offsetof(CabinBounds,spanF)},
    // Tools carried on the roof
    {0x4a600d7,0x79d7f20,offsetof(CabinBounds,roofEdge)},
    {0x4a600fb,0x85d7348,offsetof(CabinBounds,roofLimit)},
    // Aim through the face of the tool closet
    {0x4a620a8,0x85d30b8,offsetof(CabinBounds,direction)},
    {0x4a620bc,0x85f5310,offsetof(CabinBounds,minY)},
    {0x4a620ca,0x79e6d90,offsetof(CabinBounds,maxY)},
    {0x4a620de,0x85f5338,offsetof(CabinBounds,minX)},
    {0x4a620ec,0x85f5318,offsetof(CabinBounds,maxX)},
    {0x4a620f6,0x85f5308,offsetof(CabinBounds,aimY)},
    {0x4a62146,0x85f5330,offsetof(CabinBounds,hitMinX)},
    {0x4a62151,0x85f5320,offsetof(CabinBounds,hitMaxX)},
    {0x4a6215c,0x78b6560,offsetof(CabinBounds,hitMinZ)},
    {0x4a62167,0x85f5280,offsetof(CabinBounds,hitMaxZ)},
    // Keep the recovery sweep and its original margin around the
    // complete interior. The stock 246 cm head test cuts through the
    // middle of the new freight stair. The overlap timer stays native.
    {0x4a2106e,0x79ad758,offsetof(CabinBounds,centerLo)},
    {0x4a2107c,0x85dfc20,offsetof(CabinBounds,centerHi)},
    {0x4a21094,0x85e52f8,offsetof(CabinBounds,headLimit)},
    {0x4a210a9,0x80e0ca8,offsetof(CabinBounds,footLimit)},
    {0x4a211ce,0x78de428,offsetof(CabinBounds,searchTop)},
    // Main deck fit after a drop or recovery
    {0x4a9a256,0x85fd768,offsetof(CabinBounds,cabinFront)},
    {0x4a9a2ab,0x85fd878,offsetof(CabinBounds,cabinBack)},
    {0x4a9a406,0x85d7370,offsetof(CabinBounds,aisleFront)},
    {0x4a9a41b,0x85fd9a8,offsetof(CabinBounds,aisleAft)},
    {0x4a9a116,0x85fd9c0,offsetof(CabinBounds,aft)},
    {0x4a9a135,0x85fd788,offsetof(CabinBounds,fore)},
    {0x4a9a143,0x85d7380,offsetof(CabinBounds,taper)},
    {0x4a9a152,0x8282608,offsetof(CabinBounds,radiusF)},
    {0x4a9a15f,0x85fd4c8,offsetof(CabinBounds,slope)},
    {0x4a9a167,0x8219570,offsetof(CabinBounds,radius)},
    {0x4a9a1ad,0x79ad758,offsetof(CabinBounds,mainLow)},
    {0x4a9a1bb,0x85dfc20,offsetof(CabinBounds,mainHigh)},
    {0x4a9a1f9,0x78c351c,offsetof(CabinBounds,mainLandingF)},
    // Other crew checks use the same pair of main deck limits.
    {0x4a17c4b,0x79ad758,offsetof(CabinBounds,mainLow)},
    {0x4a17c55,0x85dfc20,offsetof(CabinBounds,mainHigh)},
    {0x4a78f1b,0x79ad758,offsetof(CabinBounds,mainLow)},
    {0x4a78f25,0x85dfc20,offsetof(CabinBounds,mainHigh)},
};
// Separate writable vectors used by the game mode, the trolley's parking
// and interpolation routines, and the plane's dock mesh, respectively.
constexpr int dockOrigins[]={0x98d8a48,0x98d8e00,0x98d94e0};
constexpr int tools=0x98d8fd0;
constexpr int glassHeight=0x4aa9e0b;
constexpr int face=0x4a620ad;
constexpr byte ids[]={1,1,2,3,53,4,45,11,46,11,11,51,52,49};
constexpr int vomitHeight=0x4a89633, spreadRead=0x495b0d5, spreadWrite=0x495b110;
inline bool matches(const byte *base) {
    // Check the saved passenger Z, the load/store of floor+1, and the
    // contiguous (Y,Z) pair saved by the toilet water propagation branch.
    if(memcmp(base+0x4a895fb,"\xf2\x0f\x11\x45\x1f",5) ||
       memcmp(base+vomitHeight,"\xf2\x0f\x10\x05\x6d\x14\xe1\x02\xf2\x0f\x11\x45\x07",13) ||
       memcmp(base+0x495b0a3,"\xf2\x0f\x11\x45\x90",5) ||
       memcmp(base+spreadRead,"\xf2\x0f\x10\x4d\x88",5) ||
       memcmp(base+spreadWrite,"\xf2\x0f\x11\x4c\x24\x68",6)) return false;
    constexpr double stockDock[]={968,-148,0};
    static_assert(sizeof stockDock == sizeof(CabinBounds::dock));
    for(auto origin:dockOrigins)
        if(memcmp(base+origin,stockDock,sizeof stockDock)) return false;
    for(auto v:anchors) {
        int delta;
        memcpy(&delta,base+v.coordinate,4);
        if (delta!=v.stock-v.coordinate-4 || v.member>=sizeof(CabinBounds)) return false;
    }
    for(int i=0; i<14; ++i)
        if(base[tools+i*40]!=ids[i]) return false;
    constexpr double stockHeight=118;
    return base[face]==0x83 && !memcmp(base+glassHeight,"\x48\xb8",2)
        && !memcmp(base+glassHeight+2,&stockHeight,8);
}
inline void fit(byte *base,const CabinBounds *layout) {
    const int shape=int(uintptr_t(layout)-uintptr_t(base));
    for(auto v:anchors) {
        int delta=shape+int(v.member)-v.coordinate-4;
        memcpy(base+v.coordinate,&delta,4);
    }
    // Replace only the constant Z load with an indirect call through
    // the read-only layout. Leave the native passenger action and XY alone.
    const int surface=shape+int(offsetof(CabinBounds,passengerSurface))-vomitHeight-6;
    memcpy(base+vomitHeight,"\xff\x15\0\0\0\0\x66\x90",8);
    memcpy(base+vomitHeight+2,&surface,4);
    // MOVSD -> MOVUPD on both ends. The low lane still gets the original
    // Y clamp. The high lane carries source Z to the new puddle unchanged.
    base[spreadRead]=base[spreadWrite]=0x66;
    const int height=shape+int(offsetof(CabinBounds,glassZ))-glassHeight-7;
    memcpy(base+glassHeight,"\x48\x8b\x05",3);
    memcpy(base+glassHeight+3,&height,4);
    memcpy(base+glassHeight+7,"\x0f\x1f\x00",3);
    if(layout->sign>0) base[face]=0x86; // mirrored approach, same angle
    for(auto origin:dockOrigins)
        memcpy(base+origin,layout->dock,sizeof layout->dock);
    // Read each stock slot in place. Preserve its kind, suspension flag,
    // collision, seed, replacement behaviour and vertical item offset.
    for(int i=0; i<14; ++i) {
        auto item=base+tools+i*40;
        double v[3];
        memcpy(v,item+8,sizeof v);
        v[0]=layout->closetX+(v[0]+557)*layout->scale;
        v[1]=layout->closetY-(v[1]+150)*layout->sign;
        v[2]+=layout->closetZ;
        memcpy(item+8,v,sizeof v);
        if(layout->sign>0) {
            float yaw;
            memcpy(&yaw,item+32,4);
            yaw=-yaw;
            memcpy(item+32,&yaw,4);
        }
    }
}
}

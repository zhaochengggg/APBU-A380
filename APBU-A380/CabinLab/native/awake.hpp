// Optional 27809580 flight, compiled only into the separate Awake kit.
// No Lua-supplied pointers, byte offsets, solver outputs or network commands.
#pragma once
#include "alien_ground.hpp"
#include "relief_worker.hpp"
namespace awake {
using byte=unsigned char;
constexpr int terrain=0x4b3c130, traffic=0x4a99170, crash=0x4a89da0, shake=0x4a8c010;
constexpr int pigment=0x4b3b530;
using Sample=alien::Surface* (*)(alien::Surface*,const alien::Scene*,float,float,void*);
using Colour=alien::Pigment* (*)(alien::Pigment*,void*,const void*,float,float,float,const void*,float);
using Tick=void (*)(byte*);
using Crash=void (*)(byte*,const wchar_t*);
using Shake=void (*)(byte*,const double*,float);
inline Sample original=nullptr;
inline Colour stockColour=nullptr;
inline Tick stockTraffic=nullptr;
inline Crash stockCrash=nullptr;
inline Shake stockShake=nullptr;
enum Event {None, Lift, Roar, Stone, Swallowed, Snare, Claw, Tendril};
inline Event next=None;

inline alien::Surface* sample(alien::Surface* out,const alien::Scene* scene,float x,float y,void* table) {
    auto p=original(out,scene,x,y,table);
    alien::shape(*p,*scene,x,y);
    return p;
}
// In this build a worker samples the grid, colours its vertices, then
// interpolates triangle centres in one synchronous job. Retain a value copy
// solely for its two colour callbacks; never share a game's Scene pointer.
inline thread_local alien::Scene tile{};
inline alien::Surface* grid(alien::Surface* out,const alien::Scene* scene,float x,float y,void* table) {
    if(memcmp(&tile,scene,sizeof(tile))!=0) {
        tile=*scene;
        lithic::service::remember(tile);
    }
    auto p=sample(out,scene,x,y,table);
    lithic::service::rememberEdge(tile,x,y,p->visible);
    return p;
}
inline alien::Pigment* colour(alien::Pigment* out,void* table,const void* palette,
                              float x,float y,float z,const void* normal,float w) {
    auto p=stockColour(out,table,palette,x,y,z,normal,w);
    alien::tint(*p,tile,x,y,z);
    return p;
}
inline void tick(byte* p) {
    stockTraffic(p);
    const Event e=next;
    next=None;
    if(e==None || p[0x168]!=3 || !(p[0x330]&1) || (p[0x331]&3)) return;
    if(e>=Stone) {
        const wchar_t* reason=e==Snare ? L"飞机被裂隙巨手抓住了" :
            e==Claw ? L"飞机撞上了巨手的指爪" :
            e==Tendril ? L"飞机撞上了吞星兽" :
            e==Swallowed ? L"飞机被苏醒的星球吞噬了" : L"The rock did not move";
        stockCrash(p,reason);
        return;
    }
    // The same seated/standing, belt, passenger and item reactions as a gust.
    const double lift[]={-94,68,198}, roar[]={-157,-92,258};
    stockShake(p,e==Lift ? lift : roar,e==Lift ? .19f : .31f);
}

// All nine uses of the final terrain sample, including worker grids,
// local collision/GPWS, biome scatter and the runway height query.
constexpr int sites[]={0x4b35c37,0x4b37e83,0x4b37ec6,0x4b37f0a,0x4b37f43,
                       0x4b38228,0x4b38292,0x4b385c5,0x4b38728};
constexpr int airborne=0x4a91b99;
constexpr int colours[]={0x4b36088,0x4b33a4c};
inline bool matches(const byte* base) {
    if(memcmp(base+terrain,"\x48\x8b\xc4\x53\x57\x48\x81\xec\x08\x01\x00\x00",12) ||
       memcmp(base+airborne-3,"\x48\x8b\xcf\xe8\xd2\x75\x00\x00\x41\x0f\x28\xca",12) ||
       memcmp(base+shake,"\x48\x8b\xc4\x55\x41\x55\x41\x57\x48\x8d\x68\xb8",12) ||
       memcmp(base+pigment,"\x48\x8b\xc4\x48\x89\x68\x08\x48\x89\x70\x10",11) ||
       memcmp(base+crash,"\x4c\x8b\xdc\x53\x55\x48\x81\xec\xe8\x00\x00\x00\x80\xb9\x68\x01\x00\x00\x03",19))return false;
    for(const auto at:sites) {
        int delta;
        memcpy(&delta,base+at+1,sizeof delta);
        if(base[at]!=0xe8 || delta!=terrain-(at+5))return false;
    }
    for(const auto at:colours) {
        int delta;
        memcpy(&delta,base+at+1,sizeof delta);
        if(base[at]!=0xe8 || delta!=pigment-(at+5))return false;
    }
    return true;
}
inline void prepare(byte* base,byte* slots) {
    original=reinterpret_cast<Sample>(base+terrain);
    stockColour=reinterpret_cast<Colour>(base+pigment);
    stockTraffic=reinterpret_cast<Tick>(base+traffic);
    stockCrash=reinterpret_cast<Crash>(base+crash);
    stockShake=reinterpret_cast<Shake>(base+shake);
    const uintptr_t funcs[]={uintptr_t(sample),uintptr_t(tick),uintptr_t(grid),uintptr_t(colour)};
    for(int i=0;i<4;++i) {
        memcpy(slots+16*i,"\xff\x25\0\0\0\0",6);
        memcpy(slots+16*i+6,&funcs[i],8);
    }
}
inline void fit(byte* base,const byte* slots) {
    auto redirect=[=](int at,int index){
        const int delta=int(uintptr_t(slots+16*index)-uintptr_t(base+at+5));
        memcpy(base+at+1,&delta,sizeof delta);
    };
    for(const auto at:sites)redirect(at,at==sites[0] ? 2 : 0);
    for(const auto at:colours)redirect(at,3);
    redirect(airborne,1);
}
}
// Game-thread notification, consumed once at TJPlane's next authority step.
extern "C" __declspec(dllexport) int AwakeLift(void*) {awake::next=awake::Lift;return 0;}
extern "C" __declspec(dllexport) int AwakeRoar(void*) {awake::next=awake::Roar;return 0;}
extern "C" __declspec(dllexport) int AwakeStone(void*) {awake::next=awake::Stone;return 0;}
extern "C" __declspec(dllexport) int AwakeSwallow(void*) {awake::next=awake::Swallowed;return 0;}
extern "C" __declspec(dllexport) int AwakeClear(void*) {awake::next=awake::None;return 0;}
extern "C" __declspec(dllexport) int AwakeSnare(void*) {awake::next=awake::Snare;return 0;}
extern "C" __declspec(dllexport) int AwakeClaw(void*) {awake::next=awake::Claw;return 0;}
extern "C" __declspec(dllexport) int AwakeTendril(void*) {awake::next=awake::Tendril;return 0;}

// Fixed addressing for the 27472029 cargo components. The unmodified Fit
// routine still selects a footprint, tries rotation, and does clearance.
// All transformations are local to one call. No crew/actor is retained.
#pragma once
#include <array>
#include <intrin.h>
namespace fixedCargo {
using byte=unsigned char;
struct Tie { uint16_t code; byte turned,reserved; };
struct Attempt { Tie local; int target; };
static_assert(sizeof(Tie)==4 && offsetof(Attempt,target)==4);
static_assert(cargoCount<=64 && cargoCount==cargoCols*2+cargoRacks);
static_assert(sizeof(queries)/sizeof(CellQuery)==cargoCount);
constexpr std::array<uint64_t,65536> membership() {
    std::array<uint64_t,65536> set{};
    for (const auto& shape:shapes) set[shape.tag]=shape.cells;
    return set;
}
extern "C" {
extern const std::array<uint64_t,65536> CargoMembership=membership();
void FitOccupancy(),FitBounds(),UnderCursor(),AtCell(),CanRemove(),LookupCell();
}
using FitFn=int(*)(void*,int,Tie*);
using RayFn=int(*)(const CellPoint*,const CellPoint*,float*);
inline FitFn stockFit;
inline RayFn stockRay;

inline uint64_t expand(const CellQuery& query, uint16_t local) {
    uint64_t mask=0;
    for(int bit=0;bit<14;++bit) if (local&(1u<<bit)) {
        const int cell=query.slots[bit];
        if(cell<0) return 0;
        mask|=1ULL<<cell;
    }
    return mask;
}
inline CellBox* merge(CellBox* out,uint64_t bits) {
    *out={};
    while(bits) {
        unsigned long id=0;
        _BitScanForward64(&id,bits);
        bits&=bits-1;
        const auto& b=cargoBoxes[id];
        if (!out->valid) { *out=b;continue; }
        if(b.lo.x<out->lo.x) out->lo.x=b.lo.x;
        if(b.lo.y<out->lo.y) out->lo.y=b.lo.y;
        if(b.lo.z<out->lo.z) out->lo.z=b.lo.z;
        if(b.hi.x>out->hi.x) out->hi.x=b.hi.x;
        if(b.hi.y>out->hi.y) out->hi.y=b.hi.y;
        if(b.hi.z>out->hi.z) out->hi.z=b.hi.z;
    }
    return out;
}
// Only called at the two intermediate reads inside the stock placement
// solver. The game passes its own weak refs and drives the iteration.
extern "C" unsigned CargoProject(const byte* item,const Attempt* request) {
    if (!item || unsigned(request->target)>=cargoCount) return 0;
    uint16_t tag;
    memcpy(&tag,item+0x2fc,sizeof tag);
    if(!tag) return 0;
    const auto occupied=CargoMembership[tag];
    const auto& view=queries[request->target];
    unsigned mask=0;
    for(int i=0;i<14;++i) {
        const int slot=view.slots[i];
        if(slot>=0 && ((occupied>>slot)&1)) mask|=1u<<i;
    }
    return mask;
}
extern "C" CellBox* CargoCandidate(CellBox* out,const Tie* tie,const Attempt* request) {
    return merge(out,expand(queries[request->target],tie->code));
}
inline int fitItem(void* item,int code,Tie* result) {
    *result={};
    if (unsigned(code)>=cargoCount) return 1;
    const auto& view=queries[code];
    Attempt request{{},code};
    const int verdict=stockFit(item,view.bit,&request.local);
    if (verdict!=0) return verdict;
    const auto bits=expand(view,request.local.code);
    for (const auto& shape:shapes) if (shape.cells==bits) {
        *result={shape.tag,request.local.turned,0};
        return 0;
    }
    return 1;
}
inline CellBox* bounds(CellBox* out,int code) {
    *out=unsigned(code)<cargoCount?cargoBoxes[code]:CellBox{};
    return out;
}
inline CellBox* footprint(CellBox* out,const Tie* tie) {
    return merge(out,CargoMembership[tie->code]);
}
// Each rack has the same face and height. Transform the incoming ray
// origin only. The game owns distances, sight lines and reach tests.
inline int aim(const CellPoint* eye,const CellPoint* ray,float* distance) {
    const int first=stockRay(eye,ray,distance);
    if(first>=8) return cargoRacks+first-8;
    if(first>=0 && rackFaces[0].slots[first]>=0) return rackFaces[0].slots[first];
    if(ray->y>=-.025) return -1;
    for(const auto& rack:rackFaces) {
        if(rack.offset==0) continue;
        CellPoint local=*eye;
        local.x+=rack.offset;
        float d=0;
        const int id=stockRay(&local,ray,&d);
        if(unsigned(id)<8 && rack.slots[id]>=0) {
            *distance=d;
            return rack.slots[id];
        }
    }
    return -1;
}

// This build calls the solver directly. The adapter owns the three
// data conversions, never the action or the acceptance path.
enum Entry { Aim,Bounds,Shape,Fit,Project,Candidate,Hit,Occupied,Remove,Find,Entries };
struct Call { int at,stock; Entry entry; };
constexpr Call calls[]={
    {0x49411fe,0x4917f20,Aim},{0x49417a4,0x4917f20,Aim},
    {0x491e99f,0x49205b0,Bounds},{0x4940ea9,0x49205b0,Bounds},
    {0x494125a,0x49205b0,Bounds},{0x49417e5,0x49205b0,Bounds},
    {0x4b55dad,0x49205b0,Bounds},
    // The solver's first single-box read uses only the original height.
    {0x4925e3d,0x491da20,Candidate},
    {0x49260b7,0x491da20,Shape},{0x492c438,0x491da20,Shape},
    {0x49e7425,0x491da20,Shape},{0x49e74cb,0x491da20,Shape},
    {0x493de47,0x49259e0,Fit},{0x494139e,0x49259e0,Fit},
    {0x49414a6,0x49259e0,Fit},{0x49e740f,0x49259e0,Fit},
    {0x4ae7bcd,0x49259e0,Fit},{0x4b55bf5,0x49259e0,Fit}
};
struct Limit { int at; byte oldValue,value; };
constexpr Limit limits[]={
    {0x49180e5,2,cargoCols-1},{0x49181b7,2,cargoCols-1},
    {0x49180ee,11,8+cargoCols}, // far floor row
    {0x491e8d8,13,cargoCount-1},{0x491ea19,8,cargoRacks},
    {0x49296e3,13,cargoCount-1},{0x4940ee7,14,cargoCount},
    {0x49412e9,14,cargoCount},{0x494130e,13,cargoCount-1},
    {0x49419ff,8,cargoRacks},{0x4b55c02,14,cargoCount}
};
struct Read { int at,size; Entry entry; const char* stock; };
constexpr Read readers[]={
    {0x4925b84,8,Project,"\x66\x44\x0b\xb0\xfc\x02\x00\x00"},
    {0x4941240,10,Hit,"\x41\x0f\xb7\x85\xfc\x02\x00\x00\x85\xc7"},
    {0x4941345,11,Occupied,"\x0f\xb7\x80\xfc\x02\x00\x00\x44\x0f\xa3\xf8"},
    {0x493e108,11,Remove,"\x0f\xb7\x8b\xfc\x02\x00\x00\x44\x0f\xa3\xf1"},
    {0x4929714,10,Find,"\x0f\xb7\x88\xfc\x02\x00\x00\x0f\xa3\xf1"}
};
inline bool matches(const byte* base) {
    for(const auto& v:calls) {
        int delta;
        memcpy(&delta,base+v.at+1,4);
        if(base[v.at]!=0xe8 || delta!=v.stock-v.at-5) return false;
    }
    for(const auto& v:limits) if(base[v.at]!=v.oldValue) return false;
    for(const auto& v:readers) if(memcmp(base+v.at,v.stock,v.size)) return false;
    return !memcmp(base+0x4925a22,"\x4c\x89\x44\x24\x68",5) &&
           !memcmp(base+0x4925b7f,"\xe8\x9c\xc6\xd3\xfc",5) &&
           !memcmp(base+0x494124a,"\x0f\x84\x91\x00\x00\x00",6);
}
// Use a separate, immutable, process-local page for the fixed set of
// near calls to this DLL. It is never writable while executable.
inline bool prepare(byte* base,byte* page) {
    stockFit=reinterpret_cast<FitFn>(base+0x49259e0);
    stockRay=reinterpret_cast<RayFn>(base+0x4917f20);
    const uintptr_t destinations[]={
        uintptr_t(aim),uintptr_t(bounds),uintptr_t(footprint),uintptr_t(fitItem),
        uintptr_t(FitOccupancy),uintptr_t(FitBounds),uintptr_t(UnderCursor),
        uintptr_t(AtCell),uintptr_t(CanRemove),uintptr_t(LookupCell)
    };
    static_assert(sizeof(destinations)/sizeof(uintptr_t)==Entries);
    for(int i=0;i<Entries;++i) {
        memcpy(page+16*i,"\xff\x25\0\0\0\0",6);
        memcpy(page+16*i+6,&destinations[i],8);
    }
    DWORD prev;
    return VirtualProtect(page,4096,PAGE_EXECUTE_READ,&prev) &&
        FlushInstructionCache(GetCurrentProcess(),page,4096);
}
inline void install(byte* base,const byte* page) {
    auto bind=[=](int at,Entry entry) {
        const int delta=int(uintptr_t(page+16*entry)-uintptr_t(base+at+5));
        base[at]=0xe8;
        memcpy(base+at+1,&delta,4);
    };
    for(const auto& v:limits) base[v.at]=v.value;
    for(const auto& v:calls) bind(v.at,v.entry);
    for(const auto& v:readers) {
        memset(base+v.at,0x90,v.size);
        bind(v.at,v.entry);
    }
    memcpy(base+0x4925b89,"\x44\x0b\xf0",3); // OR r14d, eax
    base[0x494124b]=0x83; // consume membership's CF instead of the old ZF
}
}

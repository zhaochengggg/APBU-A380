// Fixed addressing for the 27809580 cargo components. The unmodified Fit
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
#ifdef CABINLAB_DUAL_FLOOR
static_assert(cargoCount<=127 && cargoCount==4*cargoCols+cargoRacks);
#else
static_assert(cargoCount<=64 && cargoCount==cargoCols*2+cargoRacks);
#endif
static_assert(sizeof(queries)/sizeof(CellQuery)==cargoCount);
constexpr std::array<CargoBits,65536> membership() {
    std::array<CargoBits,65536> set{};
    for (const auto& shape:shapes) set[shape.tag]=shape.cells;
    return set;
}
extern "C" {
extern const std::array<CargoBits,65536> CargoMembership=membership();
void FitOccupancy(),FitBounds(),UnderCursor(),AtCell(),CanRemove(),LookupCell();
void CaseE(),CaseCart(),CaseDrop();
}
using FitFn=int(*)(void*,int,Tie*);
using RayFn=int(*)(const CellPoint*,const CellPoint*,float*);
inline FitFn stockFit;
inline RayFn stockRay;

inline CargoBits expand(const CellQuery& query, uint16_t local) {
    CargoBits mask{};
    for(int bit=0;bit<14;++bit) if (local&(1u<<bit)) {
        const int cell=query.slots[bit];
        if(cell<0) return {};
#ifdef CABINLAB_DUAL_FLOOR
        (cell<64?mask.lo:mask.hi)|=1ULL<<(cell&63);
#else
        mask|=1ULL<<cell;
#endif
    }
    return mask;
}
inline void append(CellBox* out,uint64_t bits,unsigned start) {
    while(bits) {
        unsigned long id=0;
        _BitScanForward64(&id,bits);
        bits&=bits-1;
        const auto& b=cargoBoxes[start+id];
        if (!out->valid) { *out=b;continue; }
        if(b.lo.x<out->lo.x) out->lo.x=b.lo.x;
        if(b.lo.y<out->lo.y) out->lo.y=b.lo.y;
        if(b.lo.z<out->lo.z) out->lo.z=b.lo.z;
        if(b.hi.x>out->hi.x) out->hi.x=b.hi.x;
        if(b.hi.y>out->hi.y) out->hi.y=b.hi.y;
        if(b.hi.z>out->hi.z) out->hi.z=b.hi.z;
    }
}
inline CellBox* merge(CellBox* out,CargoBits bits) {
    *out={};
#ifdef CABINLAB_DUAL_FLOOR
    append(out,bits.lo,0);
    append(out,bits.hi,64);
#else
    append(out,bits,0);
#endif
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
#ifdef CABINLAB_DUAL_FLOOR
        if(slot>=0 && occupied.has(slot)) mask|=1u<<i;
#else
        if(slot>=0 && ((occupied>>slot)&1)) mask|=1u<<i;
#endif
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
// The original ray uses 0..7 for a rack face and 8+ for the floor.
// Keep those two spaces separate, including on a short rack with holes.
inline int primary(const CellPoint* eye,const CellPoint* ray,float* distance) {
    const int first=stockRay(eye,ray,distance);
    if(first>=8 && first<8+2*cargoCols) return cargoRacks+first-8;
    if(unsigned(first)<8 && rackFaces[0].slots[first]>=0) return rackFaces[0].slots[first];
    if(!cargoRacks || ray->y>=-.025) return -1;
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
inline int aim(const CellPoint* eye,const CellPoint* ray,float* distance) {
    float d=0;
    int best=primary(eye,ray,&d);
#ifdef CABINLAB_DUAL_FLOOR
    // Mirror only the port floor, never a duplicate of the rack face.
    constexpr int start=cargoRacks+2*cargoCols;
    const CellPoint local{eye->x+cargoBoxes[cargoRacks].lo.x-cargoBoxes[start].lo.x,
        cargoBoxes[cargoRacks].lo.y+cargoBoxes[start+cargoCols].hi.y-eye->y,eye->z};
    const CellPoint direction{ray->x,-ray->y,ray->z};
    float other=0;
    const int hit=stockRay(&local,&direction,&other)-8;
    if(unsigned(hit)<2*cargoCols && (best<0 || other<d)){
        best=start+(1-hit/cargoCols)*cargoCols+hit%cargoCols;
        d=other;
    }
#endif
    if(best>=0) *distance=d;
    return best;
}
// This build calls the solver directly. The adapter owns the three
// data conversions, never the action or the acceptance path.
enum Entry { Aim,Bounds,Shape,Fit,Project,Candidate,Hit,Occupied,Remove,Find,Unpack,Cart,Drop,Entries };
struct Call { int at,stock; Entry entry; };
constexpr Call calls[]={
    {0x493bf0e,0x4919180,Aim},{0x493c4b4,0x4919180,Aim},
    {0x491fc4f,0x491ff30,Bounds},{0x493bca9,0x491ff30,Bounds},
    {0x493bf6a,0x491ff30,Bounds},{0x493c4f5,0x491ff30,Bounds},
    {0x4b5dd2d,0x491ff30,Bounds},
    // The solver's first single-box read uses only the original height.
    {0x492436d,0x491ec80,Candidate},
    {0x49245e7,0x491ec80,Shape},{0x49286e8,0x491ec80,Shape},
    {0x49c1bc5,0x491ec80,Shape},{0x49c1c6b,0x491ec80,Shape},
    {0x493a057,0x4923f10,Fit},{0x493c0ae,0x4923f10,Fit},
    {0x493c1b6,0x4923f10,Fit},{0x49c1baf,0x4923f10,Fit},
    {0x4adfdbd,0x4923f10,Fit},{0x4b5db75,0x4923f10,Fit}
};
struct Limit { int at; byte oldValue,value; };
constexpr Limit limits[]={
    {0x4919345,2,cargoCols-1},{0x4919417,2,cargoCols-1},
    {0x491934e,11,8+cargoCols}, // far floor row
    {0x491fb88,13,cargoCount-1},{0x491fcc9,8,cargoRacks},
    {0x4926aa3,13,cargoCount-1},{0x493bce7,14,cargoCount},
    {0x493bff9,14,cargoCount},{0x493c01e,13,cargoCount-1},
    {0x493c70f,8,cargoRacks},{0x4b5db82,14,cargoCount}
};
struct Read { int at,size; Entry entry; const char* stock; };
constexpr Read readers[]={
    // Only change the item tests before local input is sent. The stock
    // server still validates the actual grab/release and carries it out.
    {0x49ed69a,7,Unpack,"\x80\xbf\xc8\x02\x00\x00\x23"}, // E, empty hands
    {0x49ed5dd,7,Cart,"\x80\xbf\x00\x03\x00\x00\x20"},   // E, front trailer
    {0x49ee2c4,7,Cart,"\x80\xbf\x00\x03\x00\x00\x20"},   // LMB, front trailer
    {0x49ed248,8,Drop,"\x48\x83\xbe\x68\x03\x00\x00\x00"}, // Q, front trailer
    {0x49240b4,8,Project,"\x66\x44\x0b\xb0\xfc\x02\x00\x00"},
    {0x493bf50,10,Hit,"\x41\x0f\xb7\x85\xfc\x02\x00\x00\x85\xc7"},
    {0x493c055,11,Occupied,"\x0f\xb7\x80\xfc\x02\x00\x00\x44\x0f\xa3\xf8"},
    {0x493a318,11,Remove,"\x0f\xb7\x8b\xfc\x02\x00\x00\x44\x0f\xa3\xf1"},
    {0x4926ad4,10,Find,"\x0f\xb7\x88\xfc\x02\x00\x00\x0f\xa3\xf1"}
};
inline bool matches(const byte* base) {
    for(const auto& v:calls) {
        int delta;
        memcpy(&delta,base+v.at+1,4);
        if(base[v.at]!=0xe8 || delta!=v.stock-v.at-5) return false;
    }
    for(const auto& v:limits) if(base[v.at]!=v.oldValue) return false;
    for(const auto& v:readers) if(memcmp(base+v.at,v.stock,v.size)) return false;
    return !memcmp(base+0x49ed6a1,"\x74\x17\x48\x8b\xcb",5) &&
           !memcmp(base+0x49ed5e4,"\x0f\x85\xd0\x00\x00\x00",6) &&
           !memcmp(base+0x49ee2cb,"\x75\x60\x48\x83\xbf",5) &&
           !memcmp(base+0x49ed250,"\x74\x59\x83\xbf\xf0",5) &&
           !memcmp(base+0x4923f52,"\x4c\x89\x44\x24\x68",5) &&
           !memcmp(base+0x49240af,"\xe8\x7c\xe6\xd3\xfc",5) &&
           !memcmp(base+0x493bf5a,"\x0f\x84\x91\x00\x00\x00",6);
}
// Use a separate, immutable, process-local page for the fixed set of
// near calls to this DLL. It is never writable while executable.
inline bool prepare(byte* base,byte* page) {
    stockFit=reinterpret_cast<FitFn>(base+0x4923f10);
    stockRay=reinterpret_cast<RayFn>(base+0x4919180);
    const uintptr_t destinations[]={
        uintptr_t(aim),uintptr_t(bounds),uintptr_t(footprint),uintptr_t(fitItem),
        uintptr_t(FitOccupancy),uintptr_t(FitBounds),uintptr_t(UnderCursor),
        uintptr_t(AtCell),uintptr_t(CanRemove),uintptr_t(LookupCell),
        uintptr_t(CaseE),uintptr_t(CaseCart),uintptr_t(CaseDrop)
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
    memcpy(base+0x49240b9,"\x44\x0b\xf0",3); // OR r14d, eax
    base[0x493bf5b]=0x83; // consume membership's CF instead of the old ZF
}
}

// TrashJet demo 27472029. Expand the station list in the stock plane
// seal test. Keep its own FindStation, state tests and cargo-ramp check.
// No change to the general station resolver, gate, audio or door events.
#pragma once
namespace cabinDoors {
using byte = unsigned char;
constexpr int start=0x4a95e0d, next=0x4a95e42, ramp=0x4a95e54;
constexpr byte original[]={
    0x66,0xc7,0x44,0x24,0x20,7,9,0xc6,0x44,0x24,0x22,10, // [MainDoor,ExitL,ExitR]
    0x48,0x8d,0x5c,0x24,0x20,0xb2,7,0x41,0xb8,0xff,0xff,0xff,0xff,
    0x48,0x8b,0xcf,0xe8,0x52,0xa9,0x08,0x00, // FindStation
    0x48,0x85,0xc0,0x74,0x0f,0x0f,0xb6,0x80,0x08,0x03,0x00,0x00,
    0x3c,1,0x74,0x43,0x3c,2,0x74,0x3f, // open or torn off
    0x48,0xff,0xc3,0x48,0x8d,0x44,0x24,0x23,0x48,0x3b,0xd8,
    0x74,0x05,0x0f,0xb6,0x13,0xeb,0xcc
};
static_assert(sizeof original==ramp-start);
inline bool matches(const byte* base) {
    return !memcmp(base+start,original,sizeof original);
}
inline void fit(byte* base,const byte* stations) {
    // Each layout record carries the kind and signed station index.
    // Preserve the original call and checks verbatim for every record.
    constexpr int args=0x4a95e1e, lookup=0x4a95e26;
    constexpr byte getRecord[]={
        0x0f,0xb6,0x13,             // edx = kind
        0x44,0x0f,0xbe,0x43,0x01  // r8d = index (-1 keeps the wing wildcard)
    };
    constexpr byte advance[]={
        0x48,0x83,0xc3,2,           // advance to next record
        0x80,0x3b,0,              // terminator -> stock ramp check
        0x74,byte(ramp-(next+9)),
        0xeb,byte(args-(next+11))
    };
    static_assert(sizeof getRecord==lookup-args && sizeof advance<=ramp-next);
    const int delta=int(uintptr_t(stations)-uintptr_t(base+start+7));
    memset(base+start,0x90,args-start);
    memcpy(base+start,"\x48\x8d\x1d",3); // rbx = layout station table
    memcpy(base+start+3,&delta,4);
    memcpy(base+args,getRecord,sizeof getRecord);
    memset(base+next,0x90,ramp-next);
    memcpy(base+next,advance,sizeof advance);
}
}

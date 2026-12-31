// TJPlane 27472029, normal airborne flight only. Never change a global
// float in the game's shared constant pool or override the resulting pose.
#pragma once
namespace flight {
using byte = unsigned char;
constexpr float turn = 1.75f;
constexpr float rollK = 4.0f, pitchK = 4.6f;
constexpr float rollScale = .62f, pitchScale = .90f;
static_assert(rollK>0 && pitchK>0 && turn>0 && rollScale>0 && pitchScale>0);

extern "C" {
    void CabinRollTarget();
    extern const float CabinRollScale = rollScale;
    extern const float CabinRollExponent = -rollK;
}
struct Settings {
    void (*scaleRoll)();
    float pitchTarget, pitchExponent, turnDegrees;
};
inline const Settings settings{CabinRollTarget, 14.f*pitchScale, -pitchK,
                               turn*57.29577951308232f};

// The roll target is complete here, including the stock centering term.
// Both branches still use the game's own exponential / interpolation code.
constexpr int manual = 0x4aa091e;
constexpr int pitch = 0x4aa094a, pitchLag = 0x4aa0ae9;
constexpr int hand = 0x4aa0eb5, automatic = 0x4aa0ebf;
inline bool matches(const byte* base) {
    return !memcmp(base+manual-9,
        "\xf3\x0f\x5c\xf0\x45\x84\xff\x74\x4d"
        "\x41\x0f\x28\xc4\xf3\x0f\x59\x05\xbe\xd0\xb5\x03"
        "\xe8\x8a\xc0\xc8\x02",26) &&
        !memcmp(base+pitch,"\xf3\x0f\x10\x35\xe6\x3b\xee\x02",8) &&
        !memcmp(base+pitchLag-9,
        "\x45\x84\xff\x74\x27\x41\x0f\x28\xc4\xf3\x0f\x59\x05\x9f\x02\xed\x02",17) &&
        !memcmp(base+hand-5,
        "\x45\x84\xff\x74\x0a\xf3\x0f\x10\x35\x5b\xc9\xb5\x03"
        "\xeb\x08\xf3\x0f\x10\x35\x45\xc9\xb5\x03",23);
}
inline void fit(byte* base, const Settings* table) {
    const auto reference=[=](int end,const void* value) {
        const int rel=int(uintptr_t(value)-uintptr_t(base+end));
        memcpy(base+end-4,&rel,sizeof rel);
    };
    // The checked lab allocation is within signed 32-bit displacement.
    // Replace just the manual exponent setup. Return to the native expf.
    base[manual]=0xff;
    base[manual+1]=0x15;
    reference(manual+6,&table->scaleRoll);
    memset(base+manual+6,0x90,6);
    reference(pitch+8,&table->pitchTarget);
    reference(pitchLag+8,&table->pitchExponent);
    reference(hand+8,&table->turnDegrees);
    reference(automatic+8,&table->turnDegrees);
}
}

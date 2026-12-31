// TJPlane 27472029, normal airborne flight only. Never change a global
// float in the game's shared constant pool or override the resulting pose.
#pragma once
namespace flight {
using byte = unsigned char;
constexpr float turn = 1.75f;
constexpr float rollK = 4.0f, pitchK = 4.6f;
constexpr float rollScale = .62f, pitchScale = .90f;
static_assert(rollK>0 && pitchK>0 && turn>0 && rollScale>0 && pitchScale>0);

constexpr float gustRoll=.45f, gustPitch=.65f, vertical=.70f, camera=.70f, cabin=.75f;
// Stock AUTO compares (DestX-X)^2 + Y^2. Keep the same radial test.
constexpr int apKm=1;
constexpr float apRadius2=float(apKm*apKm)*1000000.f;
constexpr int apEngage=0x4aa85ed, apTrip=0x4a9f258;
constexpr int autoHint=0x85fbeea, lessonHint=0x8610298;
static_assert(apKm>0 && apKm<10);
// Only the multipliers at the weather sites change. Keep the stock random
// draws, time windows, autopilot attenuation and minimum altitude.
struct Operand { int at, size; const char* bytes; float value; };
constexpr Operand weather[] = {
    // Heavy gust: random roll rate, including its negative offset.
    {0x4aa73dc,8,"\xf3\x0f\x59\x05\xf8\x8a\xb2\x03",40.f/32767.f*gustRoll},
    {0x4aa73e4,8,"\xf3\x0f\x5c\x05\x7c\x02\xe2\x02",20.f*gustRoll},
    // Air pocket: drop distance, vertical speed impulse and transient load.
    {0x4a8d6a0,8,"\xf3\x0f\x59\x05\x9c\x5e\xe3\x02",70.f*vertical},
    {0x4a8d6a8,8,"\xf3\x0f\x59\x1d\x40\xd4\xe0\x02",12.f*vertical},
    {0x4a8d66c,8,"\xf3\x0f\x59\x0d\xb8\xa3\xef\x02",.6f*vertical},
    {0x4a8d67e,8,"\xf3\x0f\x58\x0d\x52\x09\x16\x03",1.25f*vertical},
    // Cabin impulse vectors: heavy/light, pocket entry and recovery.
    {0x4aa723b,9,"\xf3\x44\x0f\x10\x1d\x04\x62\xb5\x03",690.f/32767.f*cabin},
    {0x4aa7244,9,"\xf3\x44\x0f\x10\x15\x4f\x8e\xb2\x03",450.f*cabin},
    {0x4aa724f,9,"\xf3\x44\x0f\x10\x1d\xf8\x8c\xb2\x03",460.f/32767.f*cabin},
    {0x4aa7258,9,"\xf3\x44\x0f\x10\x15\xe7\xc3\x0e\x03",300.f*cabin},
    {0x4a8d71a,8,"\xf3\x0f\x59\x0d\x32\x5e\xe3\x02",240.f*cabin},
    {0x4a8d735,8,"\xf3\x0f\x58\x0d\xd3\xd8\xb3\x03",260.f*cabin},
    {0x4aa1e28,8,"\xf3\x0f\x59\x0d\x6c\xe2\xb2\x03",450.f*cabin},
    {0x4aa1e47,8,"\xf3\x0f\x10\x05\xc1\xbb\xb5\x03",-350.f*cabin},
};
constexpr auto count = sizeof weather / sizeof weather[0];
extern "C" {
    void CabinRollTarget();
    void CabinGustAxes();
    void CabinWeatherShake();
    void CabinAPRange();
    extern const float CabinAPRadius2=apRadius2;
    extern const float CabinGustRoll = gustRoll;
    extern const float CabinGustPitch = gustPitch;
    extern const float CabinGustCamera = camera;
    extern const float CabinRollScale = rollScale;
    extern const float CabinRollExponent = -rollK;
}
struct Settings {
    void (*scaleRoll)();
    void (*gustAxes)();
    void (*weatherShake)();
    void (*apRange)();
    float autoRadius2;
    float pitchTarget, pitchExponent, turnDegrees;
    float operands[count];
};
inline constexpr Settings settings=[] {
    Settings values{CabinRollTarget, CabinGustAxes, CabinWeatherShake, CabinAPRange, apRadius2,
                    14.f*pitchScale, -pitchK, turn*57.29577951308232f, {}};
    for (std::size_t i=0;i<count;++i) values.operands[i]=weather[i].value;
    return values;
}();

// The roll target is complete here, including the stock centering term.
// Both branches still use the game's own exponential / interpolation code.
constexpr int manual = 0x4aa091e;
constexpr int pitch = 0x4aa094a, pitchLag = 0x4aa0ae9;
constexpr int hand = 0x4aa0eb5, automatic = 0x4aa0ebf;
constexpr int axes = 0x4aa0d42, shake = 0x4a9739e;
inline bool matches(const byte* base) {
    if (memcmp(base+apEngage-4,"\xf3\x0f\x58\xc1\x0f\x2f\x05\xa4\x52\xb5\x03\x73\x0c",13) ||
        memcmp(base+apTrip-8,"\xf3\x0f\x59\xc0\xf3\x0f\x59\xc9\xf3\x0f\x58\xc1"
                            "\x41\x0f\x2f\xc2\x73\x14\x48\x8d\x15\x4f\xdb\xb5\x03",25) ||
        memcmp(base+autoHint-14,L"within 9 km of",28) ||
        memcmp(base+lessonHint-18,L"landing (9 km).",30)) return false;
    for (const auto& op : weather)
        if (memcmp(base+op.at,op.bytes,op.size)) return false;
    // Check the stack frame, plane register, jolt callers and MultiShake.
    if (memcmp(base+axes-20,"\xf3\x0f\x59\xbf\x00\x03\x00\x00\x41\x0f\x28\xc3"
                            "\xf3\x0f\x59\x05\x56\xb9\x55\x03\xf3\x0f\x11\x7c\x24\x54",26) ||
        memcmp(base+0x4a97300,"\x48\x8b\xc4\x55\x41\x55\x41\x57\x48\x8d\x68\xb8"
                              "\x48\x81\xec\x30\x01\x00\x00",19) ||
        memcmp(base+0x4a97321,"\x4c\x8b\xf9\x0f\x28\xf2",6) ||
        memcmp(base+0x4aa1915,"\xe8\xe6\x59\xff\xff",5) ||
        memcmp(base+0x4aa73c0,"\xe8\x3b\xff\xfe\xff",5) ||
        memcmp(base+0x4a8d746,"\xe8\xb5\x9b\x00\x00",5) ||
        memcmp(base+0x4aa1e60,"\xe8\x9b\x54\xff\xff",5) ||
        memcmp(base+shake,"\x0f\x28\xce\x48\x89\xbc\x24\x20\x01\x00\x00\x48\x8b\xcb",14) ||
        memcmp(base+0x4a973bd,"\xe8\x1e\x3c\xfc\xff",5)) return false;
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
    const auto invoke=[&](int at,const void* slot) {
        base[at]=0xff;
        base[at+1]=0x15;
        reference(at+6,slot);
    };
    // Restrict the change to AUTO's request and trip sites. The shared
    // 9 km constant and xmm10 also serve weather and passive leveling.
    reference(apEngage+7,&table->autoRadius2);
    invoke(apTrip,&table->apRange);
    memset(base+apTrip+6,0x90,2);
    base[autoHint]=base[lessonHint]='0'+apKm;
    invoke(manual,&table->scaleRoll);
    memset(base+manual+6,0x90,6);
    reference(pitch+8,&table->pitchTarget);
    reference(pitchLag+8,&table->pitchExponent);
    reference(hand+8,&table->turnDegrees);
    reference(automatic+8,&table->turnDegrees);
    invoke(axes,&table->gustAxes);
    for (std::size_t i=0;i<count;++i)
        reference(weather[i].at+weather[i].size,&table->operands[i]);
    // Retain the RDI save, then set up the native shake arguments.
    memmove(base+shake,base+shake+3,8);
    invoke(shake+8,&table->weatherShake);
}
}

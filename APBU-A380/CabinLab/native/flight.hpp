// TJPlane 27809580, normal airborne flight only. Never change a global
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
constexpr int apEngage=0x4a9d78d, apTrip=0x4a94107;
constexpr int autoHint=0x861215a, lessonHint=0x8626a08;
static_assert(apKm>0 && apKm<10);
// Only the multipliers at the weather sites change. Keep the stock random
// draws, time windows, autopilot attenuation and minimum altitude.
struct Operand { int at, size; const char* bytes; float value; };
constexpr Operand weather[] = {
    // Heavy gust: random roll rate, including its negative offset.
    {0x4a9c57c,8,"\xf3\x0f\x59\x05\xd0\x7a\xb4\x03",40.f/32767.f*gustRoll},
    {0x4a9c584,8,"\xf3\x0f\x5c\x05\xdc\x01\xe4\x02",20.f*gustRoll},
    // Air pocket: drop distance, vertical speed impulse and transient load.
    {0x4a82230,8,"\xf3\x0f\x59\x05\x0c\x64\xe5\x02",70.f*vertical},
    {0x4a82238,8,"\xf3\x0f\x59\x1d\xa8\xd9\xe2\x02",12.f*vertical},
    {0x4a821fc,8,"\xf3\x0f\x59\x0d\xa8\xa9\xf1\x02",.6f*vertical},
    {0x4a8220e,8,"\xf3\x0f\x58\x0d\x02\x10\x18\x03",1.25f*vertical},
    // Cabin impulse vectors: heavy/light, pocket entry and recovery.
    {0x4a9c3db,9,"\xf3\x44\x0f\x10\x1d\x98\x73\xb7\x03",690.f/32767.f*cabin},
    {0x4a9c3e4,9,"\xf3\x44\x0f\x10\x15\xcf\x7d\xb4\x03",450.f*cabin},
    {0x4a9c3ef,9,"\xf3\x44\x0f\x10\x1d\xc8\x7c\xb4\x03",460.f/32767.f*cabin},
    {0x4a9c3f8,9,"\xf3\x44\x0f\x10\x15\x87\xc4\x10\x03",300.f*cabin},
    {0x4a822aa,8,"\xf3\x0f\x59\x0d\xa2\x63\xe5\x02",240.f*cabin},
    {0x4a822c5,8,"\xf3\x0f\x58\x0d\xb3\xf5\xb5\x03",260.f*cabin},
    {0x4a97058,8,"\xf3\x0f\x59\x0d\x5c\xd1\xb4\x03",450.f*cabin},
    {0x4a97077,8,"\xf3\x0f\x10\x05\xbd\xcc\xb7\x03",-350.f*cabin},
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
constexpr int manual = 0x4a95a4e;
constexpr int pitch = 0x4a95a8f, pitchLag = 0x4a95c22;
constexpr int hand = 0x4a96005, automatic = 0x4a9600f;
constexpr int axes = 0x4a95e97, shake = 0x4a8c0ae;
inline bool matches(const byte* base) {
    if (memcmp(base+apEngage-4,"\xf3\x0f\x58\xc1\x0f\x2f\x05\x3c\x64\xb7\x03\x73\x0c",13) ||
        memcmp(base+apTrip-8,"\xf3\x0f\x59\xc0\xf3\x0f\x59\xc9\xf3\x0f\x58\xc8\x41\x0f\x2f\xca\x73\x14\x48\x8d\x15\xd0\xef\xb7\x03",25) ||
        memcmp(base+autoHint-14,L"within 9 km of",28) ||
        memcmp(base+lessonHint-18,L"landing (9 km).",30)) return false;
    for (const auto& op : weather)
        if (memcmp(base+op.at,op.bytes,op.size)) return false;
    // Check the stack frame, plane register, jolt callers and MultiShake.
    if (memcmp(base+axes-20,"\xf3\x0f\x59\xbf\x00\x03\x00\x00\x41\x0f\x28\xc3\xf3\x0f\x59\x05\x41\xba\x57\x03\xf3\x0f\x11\x7c\x24\x50",26) ||
        memcmp(base+0x4a8c010,"\x48\x8b\xc4\x55\x41\x55\x41\x57\x48\x8d\x68\xb8"
                              "\x48\x81\xec\x30\x01\x00\x00",19) ||
        memcmp(base+0x4a8c031,"\x4c\x8b\xf9\x0f\x28\xf2",6) ||
        memcmp(base+0x4a96a73,"\xe8\x98\x55\xff\xff",5) ||
        memcmp(base+0x4a9c560,"\xe8\xab\xfa\xfe\xff",5) ||
        memcmp(base+0x4a822d6,"\xe8\x35\x9d\x00\x00",5) ||
        memcmp(base+0x4a97093,"\xe8\x78\x4f\xff\xff",5) ||
        memcmp(base+shake,"\x0f\x28\xce\x48\x89\xbc\x24\x20\x01\x00\x00\x48\x8b\xcb",14) ||
        memcmp(base+0x4a8c0cd,"\xe8\x9e\xcf\xfb\xff",5)) return false;
    return !memcmp(base+manual-9,
        "\xf3\x0f\x5c\xf0\x45\x84\xff\x74\x55\x41\x0f\x28\xc4\xf3\x0f\x59\x05\xb6\xe2\xb7\x03\xe8\x5a\xb7\xca\x02",26) &&
        !memcmp(base+pitch,"\xf3\x44\x0f\x10\x15\x20\x3c\xf0\x02",9) &&
        !memcmp(base+pitchLag-9,
        "\x45\x84\xff\x74\x27\x41\x0f\x28\xc4\xf3\x0f\x59\x05\xe6\x02\xef\x02",17) &&
        !memcmp(base+hand-5,
        "\x45\x84\xff\x74\x0a\xf3\x0f\x10\x35\x33\xdb\xb7\x03\xeb\x08\xf3\x0f\x10\x35\x1d\xdb\xb7\x03",23);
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
    reference(pitch+9,&table->pitchTarget);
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

// 27809580, isolated CabinLab only. Loaded once before ATJGameMode
// builds the offers. Only the current process is touched. No new actor factory,
// alternate desk, ticket, fare, or change to the simulated day.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstring>
#include <cwchar>
#include "ladder.hpp"
#include "space.hpp"
#include "doors.hpp"
#include "cargo.hpp"
#include "events.hpp"
#include "birds.hpp"
#include "layers.hpp"
#include "cabin.hpp"
#include "layer_fit.hpp"
#include "fixed_cargo.hpp"
#include "flight.hpp"
#ifdef CABINLAB_AWAKE
#include "awake.hpp"
#endif

// Read-only operands for the passenger surface lookup in surfaces.asm.
extern "C" {
    void CabinGateTick();
    unsigned char CabinGateRequest = 0;
    const void* CabinGateDecision = nullptr;
    extern const double MainDeckZ = geometry.mainFloor;
    extern const double WingRootZ = (faults[2]+faults[17])*.5;
    extern const double UnitZ = 1.0;
    extern const float MainBagZ = eventData.bagZ;
    extern const float UpperBagZ = eventData.upperBagZ;
    extern const double MainShelfMin = eventData.bagZ;
    extern const double UpperShelfMin = eventData.upperBagZ;
    extern const double CargoSurfaceZ = eventData.hold + 1.0;
    extern const double MainFireZ = geometry.mainFloor + 2.0;
    extern const double UpperFireZ = geometry.upperFloor + 2.0;
    extern const double CargoFireZ = eventData.hold + 2.0;
    extern const double UpperDeckZ = geometry.upperFloor;
    extern const double MainSurfaceZ = geometry.mainFloor + 1.0;
    extern const double UpperSurfaceZ = geometry.upperFloor + 1.0;
}

namespace {
using byte = unsigned char;
constexpr int capacity = sizeof(seatOrder) / sizeof(int);
static_assert(capacity >= 10 && capacity <= 36 && multiplier >= 1 && multiplier <= 3);
constexpr int offers = 12 * multiplier < capacity ? 12 * multiplier : capacity;

bool configure() {
    const auto cmd = GetCommandLineW();
    wchar_t path[MAX_PATH]{};
    if (!GetModuleFileNameW(nullptr, path, MAX_PATH) ||
        !wcsstr(path,L"\\lab\\TrashJet\\Binaries\\Win64\\TrashJet-Win64-Shipping.exe") ||
        !wcsstr(cmd,L"-UserDir=")) return false;
    const bool offline = wcsstr(cmd,L"-nosteam") && wcsstr(cmd,L"-NoEOS") &&
        wcsstr(cmd,L"-NoOnlineSubsystem") && wcsstr(cmd,L"DefaultPlatformService=Null");
#ifdef CABINLAB_CREW
    // The separate co-op package checks the room and protocol before
    // calling the adapter. Never opt a standalone build into a Steam session.
    const bool steam = wcsstr(cmd,L"-CabinLabCrew=Friends") && !wcsstr(cmd,L"-nosteam");
    if (!steam && !(offline && wcsstr(cmd,L"-CabinLabCrew=LAN"))) return false;
#else
    if (!offline) return false;
#endif

    // Launcher already checks the executable SHA-256. Also require matching
    // image size and exact local operands. Never search for a near match.
    auto base = reinterpret_cast<byte*>(GetModuleHandleW(nullptr));
    const auto pe = reinterpret_cast<const IMAGE_NT_HEADERS64*>(
        base + reinterpret_cast<IMAGE_DOS_HEADER*>(base)->e_lfanew);
    if (pe->OptionalHeader.SizeOfImage != 0xa6e2000 || !ladder::matches(base) ||
        !cabinDoors::matches(base) || !space27809580::matches(base) || !cargo27809580::matches(base) ||
        !events::matches(base) || !birds::matches(base) || !fixedCargo::matches(base) ||
        !flight::matches(base)) return false;
#ifdef CABINLAB_AWAKE
    if (!awake::matches(base)) return false;
#endif

    // Two plane-local tables in the writable gameplay data section.
    // The same ten indices are used by icing, leaks and repairs.
    // Sound, smoke, and fire use the two engine mounting positions.
    constexpr std::size_t ice = 0x98f45f0, engines = 0x98f4450;
    constexpr double originalFaults[] = {
        70,-300,-10, 62,-410,-10, 48,-640,-8.2f, 40,-770,-1.4f, 32,-900,5.4f,
        70, 300,-10, 62, 410,-10, 48, 640,-8.2f, 40, 770,-1.4f, 32, 900,5.4f
    };
    constexpr double originalMounts[] = {120,-520,95,120,520,95};
    static_assert(sizeof faults == sizeof originalFaults && sizeof mounts == sizeof originalMounts);
    if (memcmp(base+ice,originalFaults,sizeof originalFaults) ||
        memcmp(base+engines,originalMounts,sizeof originalMounts)) return false;

    // Gate selection iterates a pointer range of signed seat indices. Supply
    // read-only data for this layout, in range of both RIP-relative loads.
    constexpr std::size_t first = 0x4a3ad5c, last = 0x4a3add6;
    constexpr std::size_t daily = 0x4a415f4;
    // GatePax validation, queue reload and stock passport accept entry.
    constexpr std::size_t gateTick = 0x4a468b7, decide = 0x4a3ac80;
    if (memcmp(base+0x4a46883,"\x49\x8b\x86\xe8\x03\x00\x00\x80\xb8\x42\x09\x00\x00\x02\x74\x0d",16) ||
        memcmp(base+gateTick,"\x49\x8b\x9d\xb0\x03\x00\x00\x45\x33\xff",10) ||
        memcmp(base+decide,"\x44\x88\x4c\x24\x20\x53\x55\x56\x57\x48\x83\xec\x78",13)) return false;
    constexpr std::size_t routeRows = 0x4a62327;
    constexpr std::size_t check[] = {0x4a3ad20, 0x4a46ab8, 0x4a46af5};
    constexpr byte stockOffers[] = {0xb9,12,0,0,0,0x8d,4,0x45,1,0,0,0};
    if (memcmp(base+daily,stockOffers,sizeof stockOffers) ||
        memcmp(base+routeRows,"\x48\x8d\x05\xea\xa4\xba\x03",7) ||
        memcmp(base+first,"\x4c\x8d\x3d\x55\xa1\xbc\x03",7) ||
        memcmp(base+last,"\x48\x8d\x05\x03\xa1\xbc\x03",7)) return false;
    for (auto at: check)
        if (memcmp(base+at-4,"\xe0\x03\x00\x00\x0a",5)) return false;

    MEM_ADDRESS_REQUIREMENTS range{};
    range.LowestStartingAddress = base + 0xa6f0000;
    range.HighestEndingAddress = base + 0x6fffffff;
    MEM_EXTENDED_PARAMETER param{};
    param.Type = MemExtendedParameterAddressRequirements;
    param.Pointer = &range;
    auto seats = static_cast<int*>(VirtualAlloc2(GetCurrentProcess(),nullptr,12288,
        MEM_COMMIT|MEM_RESERVE,PAGE_READWRITE,&param,1));
    if (!seats) return false;
    memcpy(seats,seatOrder,sizeof seatOrder);
    // The stock path builder looks up X by seat pair before following
    // the dynamic route. Extend that five-row lookup along with the gate.
    static_assert(sizeof(rowX) / sizeof(float) == (capacity+1)/2);
    memcpy(seats+capacity,rowX,sizeof rowX);
    constexpr auto doorOffset=sizeof seatOrder+sizeof rowX;
    constexpr auto flightOffset=512-sizeof(flight::Settings);
    constexpr auto gateOffset=flightOffset-sizeof(&CabinGateTick);
    static_assert(doorOffset+sizeof doorStations<=gateOffset && 512+sizeof geometry<=1536);
    auto gateSlot=reinterpret_cast<byte*>(seats)+gateOffset;
    const auto gateEntry=&CabinGateTick;
    memcpy(gateSlot,&gateEntry,sizeof gateEntry);
    static_assert(flightOffset%alignof(flight::Settings)==0);
    const auto controls=reinterpret_cast<flight::Settings*>(reinterpret_cast<byte*>(seats)+flightOffset);
    memcpy(controls,&flight::settings,sizeof flight::settings);
    auto stations=reinterpret_cast<byte*>(seats)+doorOffset;
    memcpy(stations,doorStations,sizeof doorStations);
    const auto cabinSpace=reinterpret_cast<CabinBounds*>(seats+128);
    memcpy(cabinSpace,&geometry,sizeof geometry);
    static_assert(1536+sizeof eventData<=3072);
    const auto eventsTable=reinterpret_cast<EventLayout*>(seats+384);
    memcpy(eventsTable,&eventData,sizeof eventData);
    static_assert(3072+sizeof birdLayout<=4096);
    const auto birdTable=reinterpret_cast<BirdLayout*>(seats+768);
    memcpy(birdTable,&birdLayout,sizeof birdLayout);
#ifdef CABINLAB_AWAKE
    static_assert(fixedCargo::Entries*16<=256);
    auto awakeSlots=reinterpret_cast<byte*>(seats)+8192+256;
    awake::prepare(base,awakeSlots);
#endif
    DWORD prev;
    if (!VirtualProtect(seats,4096,PAGE_READONLY,&prev) ||
        !fixedCargo::prepare(base,reinterpret_cast<byte*>(seats)+8192)) {
        VirtualFree(seats,0,MEM_RELEASE);
        return false;
    }
    // Keep the game's own iteration, types, RNG, passport checks and seat
    // search. Only rescale 2*day+1 and its ceiling. The non-passport fallback
    // and unrelated NPCs have separate ten-entry arrays which stay untouched.
    constexpr byte dailyOffers[] = {
        0xb9, offers,0,0,0,             // ceiling
        0x8d,0x44,0x00,0x01,          // day*2 + 1
        0x6b,0xc0,multiplier          // x requested multiplier
    };
    static_assert(sizeof dailyOffers == sizeof stockOffers);
    int beginOffset = int(reinterpret_cast<uintptr_t>(seats) - uintptr_t(base+first+7));
    int endOffset = int(reinterpret_cast<uintptr_t>(seats+capacity) - uintptr_t(base+last+7));
    int rowOffset = int(reinterpret_cast<uintptr_t>(seats+capacity) - uintptr_t(base+routeRows+7));
    constexpr auto hintPage=flight::autoHint & ~0xfff, lessonPage=flight::lessonHint & ~0xfff;
    constexpr std::size_t pages[] = {hintPage,lessonPage,
#ifdef CABINLAB_AWAKE
        0x4b33000,0x4b35000,0x4b36000,0x4b37000,0x4b38000,0x4a91000,
#endif
        0x4919000,0x491e000,0x491f000,0x4920000,0x4923000,0x4924000,0x4926000,0x4927000,
        0x4928000,0x493a000,0x493b000,0x493c000,0x494a000,0x494b000,0x49c1000,0x49d3000,0x49e4000,0x49ed000,0x49ee000,
        0x49f2000,0x49f4000,0x49fa000,0x4a02000,0x4a04000,0x4a0d000,0x4a10000,0x4a3a000,0x4a41000,
        0x4a46000,0x4a4d000,0x4a4e000,0x4a4f000,0x4a50000,0x4a59000,0x4a5c000,0x4a5d000,
        0x4a62000,0x4a64000,0x4a67000,0x4a78000,0x4a82000,0x4a83000,0x4a89000,0x4a8a000,
        0x4a8b000,0x4a8c000,0x4a8d000,0x4a8e000,0x4a8f000,0x4a90000,0x4a92000,0x4a93000,
        0x4a94000,0x4a95000,0x4a96000,0x4a97000,0x4a9c000,0x4a9d000,0x4a9e000,0x4adf000,
        0x4b16000,0x4b17000,0x4b18000,0x4b1e000,0x4b23000,0x4b5d000,0x4bd9000,0x4bda000};
    constexpr int pageCount = sizeof(pages)/sizeof(pages[0]);
    DWORD original[pageCount]{};
    int count=0;
    for (auto page: pages) {
        const bool hint=page==hintPage || page==lessonPage;
        if (!VirtualProtect(base+page,4096,hint ? PAGE_WRITECOPY : PAGE_EXECUTE_WRITECOPY,&original[count])) break;
        ++count;
    }
    const bool ready = count == pageCount;
    if (ready) {
        static_assert(sizeof(Rail)<=1024 && sizeof(CargoSpace)<=3072);
        cargo27809580::fit(base,reinterpret_cast<CargoSpace*>(seats+1280),initialCargo);
        fixedCargo::install(base,reinterpret_cast<byte*>(seats)+8192);
        flight::fit(base,controls);
#ifdef CABINLAB_AWAKE
        awake::fit(base,awakeSlots);
#endif
        CabinGateDecision=base+decide;
        const int relative=int(uintptr_t(gateSlot)-uintptr_t(base+gateTick+6));
        base[gateTick]=0xff; base[gateTick+1]=0x15;
        memcpy(base+gateTick+2,&relative,sizeof relative);
        base[gateTick+6]=0x90;
        events::fit(base,eventsTable);
        birds::fit(base,birdTable);
        space27809580::fit(base,cabinSpace);
        cabinDoors::fit(base,stations);
        ladder::fit(base,reinterpret_cast<Rail*>(seats+1024),exterior);
        memcpy(base+ice,faults,sizeof faults);
        memcpy(base+engines,mounts,sizeof mounts);
        memcpy(base+routeRows+3,&rowOffset,sizeof rowOffset);
        memcpy(base+first+3,&beginOffset,sizeof beginOffset);
        memcpy(base+last+3,&endOffset,sizeof endOffset);
        for (auto at:check) base[at]=capacity;
        memcpy(base+daily,dailyOffers,sizeof dailyOffers);
    } else {
        VirtualFree(seats,0,MEM_RELEASE);
    }
    bool restored = true;
    while (count) {
        --count;
        if (!VirtualProtect(base+pages[count],4096,original[count],&prev)) restored=false;
        if (!FlushInstructionCache(GetCurrentProcess(),base+pages[count],4096)) restored=false;
    }
    return ready && restored;
}
}

// UE4SS Lua package.loadlib. Keep the caller's success sentinel at stack top
// on success. No Lua ABI dependency or address inputs.
extern "C" __declspec(dllexport) int CabinLabPassengers(void*) {
    static const bool active = configure();
    return active ? 1 : 0;
}

// Lua requests one decision on the game thread, never a persistent mode.
extern "C" __declspec(dllexport) int CabinLabAcceptNext(void*) {
    if (CabinGateDecision) CabinGateRequest=1;
    return 0;
}

// One local player in the standalone lab. Only a complete, previously
// compiled rail can be selected. There is no path or actor input.
extern "C" __declspec(dllexport) int CabinLabWing(void*) {
    if (!ladder::mounted) return 0;
    *ladder::mounted=exterior;
    return 1;
}
extern "C" __declspec(dllexport) int CabinLabHatch(void*) {
    if (!ladder::mounted) return 0;
    *ladder::mounted=cabin;
    return 1;
}

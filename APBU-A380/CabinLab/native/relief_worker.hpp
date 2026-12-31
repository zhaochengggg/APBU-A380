// Only the isolated Awake lab uses this renderer. Publish by value from the
// existing grid sampler. The thread pool has no UE, Lua or object pointers.
#pragma once
#include "relief_stream.hpp"
#include <atomic>
namespace lithic {
namespace service {
inline SRWLOCK guard=SRWLOCK_INIT;
inline Scene current{};

// At take-off and on final the original geometry blends the airport into
// the flight surface. Keep those components intact. Remember only the
// original heights on their two short, 80 m transition strips.
struct Edge {
    int column=0;
    float z=0;
};
constexpr int columns=40;
inline Edge strips[2][columns][161]{};
inline void rememberEdge(const Scene& s,float x,float y,float h) {
    if(y < -4960 || y>4960 || x<2950 || x>s.dest || !(s.dest>=21500&&s.dest<=500000)) return;
    const float k=blend(s,x);
    if(k<=0||k>=1||!std::isfinite(h)||!std::isfinite(y))return;
    const int u=int(x/80+.5f),v=int((y+6400)/80+.5f);
    if(std::fabs(x-float(u*80))>.01f||std::fabs(y-float(v*80-6400))>.01f)return;
    AcquireSRWLockExclusive(&guard);
    if(!std::memcmp(&current,&s,sizeof s))
        strips[x<5700?0:1][u%columns][v]={u,h};
    ReleaseSRWLockExclusive(&guard);
}
inline void remember(const Scene& scene) {
    AcquireSRWLockExclusive(&guard);
    if(std::memcmp(&current,&scene,sizeof scene)) {
        current=scene;
        for(auto& region:strips)for(auto& line:region)for(auto& pt:line)pt={};
    }
    ReleaseSRWLockExclusive(&guard);
}

enum State {idle,pending,complete,failed};
inline std::atomic<int> state{idle};
struct Request {int seed; float dest; int left,right,tag,first,last,previous,following;};
static_assert(sizeof(Request)==36);
struct Task {
    Scene scene;
    int left,right,first,last,previous,following;
    wchar_t bmp[64],mesh[64];
    HMODULE module;
};
inline Task task{};

inline bool write(const wchar_t* name,const Bytes& file) {
    const HANDLE f=CreateFileW(name,GENERIC_WRITE,0,nullptr,CREATE_NEW,
                                FILE_ATTRIBUTE_TEMPORARY,nullptr);
    if(f==INVALID_HANDLE_VALUE)return false;
    DWORD n=0;
    const bool ok=WriteFile(f,file.data.data(),DWORD(file.data.size()),&n,nullptr)
        && n==file.data.size();
    CloseHandle(f);
    if(!ok)DeleteFileW(name);
    return ok;
}
// Match the two adjoining 80 m grids. Both sides of the
// painted boundary therefore have the same UV and underlying contour. Fade
// into the stock material over up to two kilometres, never across a runway.
inline bool shoulder(Atlas& target,const Task& job,int a,int b) {
    if(a==b)return true;
    const int n=(b-a)/80;
    const bool departure=a<job.first;
    const auto& s=job.scene;
    // The engine morphs the outer plateau onto the 400 m grid. End the
    // transparent strip before that morph rather than duplicating a far LOD.
    const int cols=n+1,low=18,high=142;
    std::vector<Point> sheet;
    sheet.reserve(cols*(high-low+1));
    for(int y=low;y<=high;y++)for(int x=0;x<=n;x++) {
        const int rx=a+x*80,ry=y*80-6400;
        const float u=float(rx),v=float(ry);
        float height;
        if(blend(s,u)==1) {
            height=relief(s,u,v);
        }else {
            const int col=rx/80;
            AcquireSRWLockShared(&guard);
            const Edge pt=strips[departure?0:1][col%columns][y];
            const bool live=!std::memcmp(&current,&s,sizeof s);
            ReleaseSRWLockShared(&guard);
            if(!live||pt.column!=col)return false;
            height=pt.z;
        }
        sheet.push_back({u,v,height-.15f});
    }
    // The translucent pass can be displaced by a subpixel relative to the
    // solid pass. Scale the vertical depth bias by the steepest adjacent
    // gradient. It is only applied to the paint, never to the flight model.
    for(int j=low;j<high;j+=31) {
        auto& batch=target.pieces.emplace_back();
        batch.translucent=true;
        for(int y=j;y<=j+31;y++)for(int x=0;x<=n;x++) {
            const int idx=(y-low)*cols+x;
            const Point& p=sheet[idx];
            float delta=0;
            for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){
                if(x+dx<0||x+dx>n||y+dy<low||y+dy>high)continue;
                const float rise=std::fabs(sheet[idx+dy*cols+dx].z-p.z);
                delta=std::max(delta,dx&&dy?.7071f*rise:rise);
            }
            const float bias=std::min(12.f,.75f+.035f*delta);
            const auto k=std::uint32_t(batch.vertices.size());
            batch.vertices.push_back({p.x,p.y,p.z+bias});
            const int rx=int(p.x);
            if(x&&y>j) {
                const auto w=std::uint32_t(n+1);
                // The original grid restarts its alternating diagonals
                // at the left of each component, including odd-width tiles.
                const int origin=departure?(rx<=job.previous?3200:job.previous)
                                          :(rx<=job.following?job.last:job.following);
                if(((rx-origin)/80+y)&1) {
                    for(auto id:{k-w-1,k-1,k-w,k-1,k,k-w})batch.indices.push_back(id);
                }else {
                    for(auto id:{k-w-1,k-1,k,k-w-1,k,k-w})batch.indices.push_back(id);
                }
            }
        }
    }
    return true;
}
inline Atlas makeSurface(const Task& job) {
    const auto& s=job.scene;
    const int a=job.left==job.first?3360:job.left;
    const int end=(int(s.dest)-(s.to==6?8200:5400)-160)/80*80;
    const int b=job.right==job.last?std::min(end,job.right+5360):job.right;
    if(a==job.left&&b==job.right)return bake(s,a,b,job.first,job.last);
    Atlas surface{a,b,{},{}};
    if(!shoulder(surface,job,a,job.left)||!shoulder(surface,job,job.right,b))
        return bake(s,job.left,job.right,job.first,job.last);
    const Survey inner(s,job.left,job.right);
    // Build the core separately so translucent and opaque never share a section.
    Atlas centre{job.left,job.right,{},{}};
    Mesh build(inner,centre);
    for(auto& part:centre.pieces)surface.pieces.push_back(std::move(part));
    const Survey whole(s,a,b);
    paint(whole,surface,job.first,job.last);
    return surface;
}
// Keep the single pending result in memory. Only publish the two temporary
// files for the duration of the game-thread import. An abandoned job never
// writes a bitmap after the flight has ended.
struct Output {Bytes image,mesh;bool opened=false;};
inline Output output{};
inline void CALLBACK work(PTP_CALLBACK_INSTANCE instance,void*) {
    FreeLibraryWhenCallbackReturns(instance,task.module);
    try {
        const auto surface=makeSurface(task);
        output.image=bitmap(surface);
        output.mesh=geometry(surface);
        state.store(complete);
    }catch(...) {
        state.store(failed);
    }
}
inline bool publish() {
    if(state.load()!=complete||output.opened)return false;
    if(!write(task.bmp,output.image))return false;
    if(!write(task.mesh,output.mesh)) {
        DeleteFileW(task.bmp);
        return false;
    }
    output.opened=true;
    return true;
}
inline bool begin() {
    if(state.load()!=idle)return false;
    // The request contains just route identity and a numeric tile interval.
    // No path, code or output bytes are accepted from Lua or a peer.
    const HANDLE f=CreateFileW(L"CabinLabRelief.job",GENERIC_READ,0,nullptr,OPEN_EXISTING,
                                FILE_FLAG_OPEN_REPARSE_POINT,nullptr);
    if(f==INVALID_HANDLE_VALUE)return false;
    DWORD n=0;
    Request r{};
    const bool ok=ReadFile(f,&r,sizeof r,&n,nullptr)&&n==sizeof r;
    CloseHandle(f);
    if(!ok||r.tag<1||r.tag>1000000000||r.left<5700||r.right>500000||r.right<=r.left||
       r.first<5700||r.first>r.left||r.last<r.right||r.last>500000||
       r.previous<3200||r.previous>=r.first||r.previous%80||r.first>8800||
       r.following<=r.last||r.following>500000||r.following%80||
       r.right-r.left>3200||r.left%80||r.right%80)return false;
    AcquireSRWLockShared(&guard);
    const Scene scene=current;
    ReleaseSRWLockShared(&guard);
    if(r.seed!=scene.seed||!(std::fabs(r.dest-scene.dest)<1.f)||
       blend(scene,float(r.left))<1||blend(scene,float(r.right))<1)return false;
    task.scene=scene;task.left=r.left;task.right=r.right;
    task.first=r.first;task.last=r.last;task.previous=r.previous;task.following=r.following;
    swprintf_s(task.bmp,L"CabinLabRelief-%d.bmp",r.tag);
    swprintf_s(task.mesh,L"CabinLabRelief-%d.bin",r.tag);
    if(!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,
                          reinterpret_cast<LPCWSTR>(&task),&task.module))return false;
    state.store(pending);
    if(TrySubmitThreadpoolCallback(work,nullptr,nullptr))return true;
    state.store(idle);
    FreeLibrary(task.module);
    return false;
}
inline void release() {
    const int phase=state.load();
    if(phase==pending)return;
    if(output.opened) {
        DeleteFileW(task.bmp);
        DeleteFileW(task.mesh);
    }
    output=Output{};
    state.store(idle);
}
}
}
// Like CabinLabPassengers, conditionals return the caller's true sentinel
// or zero results. The game thread alone starts and releases tasks.
extern "C" __declspec(dllexport) int AwakeSurvey(void*) {return lithic::service::begin()?1:0;}
extern "C" __declspec(dllexport) int AwakeSurveyBusy(void*) {
    return lithic::service::state.load()==lithic::service::pending?1:0;
}
extern "C" __declspec(dllexport) int AwakeSurveyReady(void*) {
    return lithic::service::publish()?1:0;
}
extern "C" __declspec(dllexport) int AwakeSurveyRelease(void*) {lithic::service::release();return 0;}

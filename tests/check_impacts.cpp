// Independent gameplay and synthetic sections through the real generator.
// Build in C++17 with assertions enabled, no UE files or Windows SDK needed.
#define CABINLAB_COUNT_IMPACTS
#include "../APBU-A380/CabinLab/native/alien_ground.hpp"
#include <cassert>
#include <cstdio>
#include <thread>

namespace {
using namespace alien;
constexpr float pi=3.14159265359f;
constexpr float r=400;

template<class Bedrock>
auto strike(Bedrock before,float x=0,float y=0,unsigned key=351){
    impact::Profile p{};
    p.build({x,y,r,key,impact::Young,.87f},before);
    auto after=[=](float u,float v){
        Land a={before(u,v),0,0,0};
        p.apply(a,u,v);
        return a;
    };
    // Integrate off the survey grid at higher resolution. Include the
    // redistributed debris, taper and mass clipping in the final result.
    double dug=0,raised=0;
    for(int i=-699;i<700;i+=9)for(int j=-697;j<700;j+=9) {
        const float u=x+i,v=y+j,h=before(u,v);
        const auto a=after(u,v);
        assert(std::isfinite(a.z)&&a.z>0);
        if(a.z>h)raised+=a.z-h;else dug+=h-a.z;
        if(i*i+j*j>=700*700)assert(a.z==h&&a.chalk==0&&a.ray==0);
    }
    assert(dug>0&&raised<dug*.83);
    return after;
}
void sections() {
    auto flat=[](float,float){return 800.f;};
    auto bowl=strike(flat);
    int rim=0;
    for(int j=0;j<64;j++){
        const float a=2*pi*j/64;
        const Land b=bowl(r*std::cos(a),r*std::sin(a));
        if(b.z>815&&b.chalk>.2f)++rim;
    }
    assert(rim>=56&&bowl(0,0).z<665);
    // Rotate the same slope through the grid. A sun-facing image is not
    // sufficient evidence of a missing lip. Test the actual terrain.
    for(int i=0;i<8;i++){
        const float u=std::cos(i*pi/4),v=std::sin(i*pi/4);
        auto slope=[=](float x,float y){return 800+.46f*(x*u+y*v);};
        auto impact=strike(slope);
        float bottom=2000,lowX=0;
        for(int j=-300;j<=300;j+=5) {
            const float h=impact(j*u,j*v).z;
            if(h<bottom){bottom=h;lowX=float(j);}
        }
        assert(lowX<-60&&lowX>-250);
        for(int j=-30;j<=30;j+=5) {
            const float t=i*pi/4+j*pi/180,x=r*std::cos(t),y=r*std::sin(t);
            const auto upper=impact(x,y),lower=impact(-x,-y);
            assert(upper.z<slope(x,y)-33&&upper.ray==0);
            assert(lower.z>slope(-x,-y)+16);
        }
    }
    for(float origin:{0.f,80.f,416.f}) {
        auto spike=[=](float x,float y){
            return 800+560*sat(1-std::hypot(x-origin,y)/190);
        };
        auto cut=strike(spike);
        assert(cut(origin,0).z<(origin>r?956:773));
        assert(cut(origin,0).ray==0);
    }
    // A high standing wall, two opposite scarps and a low opening.
    auto valley=[](float x,float y){
        return 800+530*smooth(130,488,std::fabs(x)+y*.08f);
    };
    auto hollow=strike(valley);
    for(float x:{-r,r})assert(hollow(x,0).z<valley(x,0)-255);
    assert(hollow(0,r).z>800);
    // The old lip is inside a new bowl. Its opposite side must survive.
    auto older=[&](float x,float y){return bowl(x,y).z;};
    auto later=strike(older,r,0,419);
    assert(later(r,0).z<older(r,0)-100);
    assert(later(-r,0).z==older(-r,0));
    assert(later(r,0).chalk<.1f);
    std::printf("Flat exposed crest %d/64, tilted shoulders 8 x 13, spires, valley and second hit OK\n",rim);
}
void stacked() {
    // Day 1, 45 km contract, first complex crater. Fixed coordinates
    // deliberately fail if the problem crater is removed or translated.
    const Scene s={3,3,3,3,131,82373,45000,0,0,0};
    constexpr float x=22110.8f,y=1312.8f,radius=475.5f;
    const float dir=std::atan2(1467.f-y,22817.6f-x);
    auto check=[&](float px,float py){
        const float old=detail(s,px,py,Fines).z;
        auto now=landform(s,px,py);
        Surface p={77,0,1,3,3,0,0,77};
        shape(p,s,px,py);
        assert(std::fabs(p.visible-now.z)<.001f&&std::fabs(p.ground-now.z-77)<.001f);
        return now.z-old;
    };
    assert(check(x,y)<-75);
    float mean=0;
    for(int i=-20;i<=20;++i){
        const float t=dir+i*pi/180;
        const float px=x+radius*std::cos(t),py=y+radius*std::sin(t);
        const float delta=check(px,py);
        assert(delta<-35);
        mean+=delta;
    }
    const float px=x+radius*std::cos(dir),py=y+radius*std::sin(dir);
    assert(std::fabs(check(22817.6f,1467.f))<5);
    assert(landform(s,22817.6f,1467.f).z-landform(s,px,py).z>320);
    std::printf("Central slope %.1f -> %.1f m, mean change across 41 bearings %.1f m\n",
                detail(s,px,py,Fines).z,relief(s,px,py),mean/41);
    // Covered sections must lose the previous deposits. Flight-critical
    // structures are not terrain stamps and must keep their dimensions.
    Scene ridge=s;ridge.ridge=px;ridge.ridgeZ=2400;
    const auto high=landform(ridge,px,py);
    assert(high.z>1550&&high.chalk==0&&high.floor==0&&high.ray==0);
    Land cliff={2380,0,0,0},plain={180,0,0,0};
    for(auto p:{&cliff,&plain})alien::socket(*p,1750,0,1750,535,68,436,1,.5f);
    assert(cliff.chalk<.01f&&cliff.ray==0&&plain.chalk>.40f);
}
void departure() {
    // A long flight used to rebuild the same impacts while switching
    // between the outer mesh, the flight corridor and the colour pass.
    // Count solver calls instead of relying on this machine's frame time.
    const Scene route={3,3,3,3,131,41378,83360,0,0,0};
    auto sweep=[&](bool backwards){
        const auto before=history.builds;
        for(int x=3200;x<=77600;x+=400) {
            const float u=float(backwards?80800-x:x);
            for(int y=-44000;y<=44000;y+=400)
                (void)landform(route,u,float(y));
        }
        return history.builds-before;
    };
    const auto first=sweep(false);
    unsigned repeat=0;
    std::thread painter([&]{repeat=sweep(true);});
    painter.join();
    std::printf("83.36 km ground and reverse worker pass: %u + %u profiles\n",first,repeat);
    assert(first>1000&&first<3500&&repeat==0);
}
void replay() {
    // Force cache collisions, a change of route, and requests in reverse
    // order from a different worker. Check all height and pigment fields.
    Scene route={3,3,3,3,131,82373,45000,0,0,0};
    constexpr int n=407;
    auto sample=[&](int i){
        const float x=17840.f+float((i*967)%13900),y=float((i*2377)%9600)-4800;
        return landform(route,x,y);
    };
    std::array<Land,n> a;
    for(int i=0;i<n;++i)a[i]=sample(i);
    auto run=[&](){
        for(int i=n-1;i>=0;--i) {
            if(i%48==0){
                auto alt=route;
                alt.dayCode+=i;alt.seed-=i;alt.dest=81840;
                (void)relief(alt,31640,1230);
            }
            const auto b=sample(i);
            assert(a[i].z==b.z&&a[i].chalk==b.chalk&&a[i].floor==b.floor&&a[i].ray==b.ray);
        }
    };
    std::thread t(run);run();t.join();
    std::puts("History independent of cache, route, thread and sampling order");
}
}
int main(){
    sections();stacked();replay();departure();
}

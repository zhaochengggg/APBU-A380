// Portable C++17 checks for the display surface, independent of Unreal.
#include "../APBU-A380/CabinLab/native/relief_stream.hpp"
#include <cassert>
#include <cstdio>
#include <map>

namespace {
using namespace lithic;
using Key=std::pair<int,int>;
void verify(const Scene& s,const Atlas& tile) {
    std::map<Key,int> edges;
    std::map<int,float> heights;
    std::vector<float> errors,reference,low;
    std::int64_t area=0;
    auto id=[&](Point p) {
        const int i=int(p.x-tile.left),j=int(p.y+radius);
        assert(i>=0 && i<=tile.right-tile.left && j>=0 && j<=2*radius);
        assert(i%grid==0 && j%grid==0 && std::isfinite(p.z));
        const int n=i*20000+j;
        assert(heights.emplace(n,p.z).first->second==p.z);
        return n;
    };
    auto edge=[&](Point p,Point q) {
        int i=id(p),j=id(q);
        if(i>j)std::swap(i,j);
        ++edges[{i,j}];
    };
    for(const auto& part:tile.pieces) {
        const auto& idx=part.indices;
        const auto& verts=part.vertices;
        assert(verts.size()<16384&&idx.size()%3==0&&idx.size()<=verts.size()*6);
        for(size_t i=0;i<idx.size();i+=3) {
            auto a=verts.at(idx[i]),b=verts.at(idx[i+1]),c=verts.at(idx[i+2]);
            const float cross=(b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x);
            assert(cross<0);
            area-=int(cross);
            edge(a,b);edge(b,c);edge(c,a);
            const float x=(a.x+b.x+c.x)/3,y=(a.y+b.y+c.y)/3;
            if(std::fabs(y)<3000&&x>float(tile.left+80)&&x<float(tile.right-80)){
                const float z=(a.z+b.z+c.z)/3+.15f;
                const float target=relief(s,x,y);
                errors.push_back(std::fabs(z-target));
                if(target<400)low.push_back(errors.back());
                const float x0=std::floor(x/80)*80,y0=std::floor(y/80)*80;
                const bool reverse=(((int(x0)-tile.left)/80+(int(y0)+radius)/80)&1)!=0;
                const float u=reverse?1-(x-x0)/80:(x-x0)/80,v=(y-y0)/80;
                const float lo=reverse?x0+80:x0,hi=reverse?x0:x0+80;
                const float first=relief(s,lo,y0),last=relief(s,hi,y0+80);
                const float side=u>v ? relief(s,hi,y0):relief(s,lo,y0+80);
                const float coarse=(1-std::max(u,v))*first+std::min(u,v)*last+std::fabs(u-v)*side;
                reference.push_back(std::fabs(coarse-target));
            }
        }
    }
    assert(area==(tile.right-tile.left)*radius*4);
    for(const auto& it:edges){
        const auto a=it.first.first,b=it.first.second;
        const bool outer=(a/20000==b/20000&&(a/20000==0||a/20000==tile.right-tile.left))||
            (a%20000==b%20000&&(a%20000==0||a%20000==radius*2));
        assert(it.second==(outer?1:2));
    }
    std::sort(errors.begin(),errors.end());
    std::printf("tile %d, %zu sections, %zu faces sampled, midpoint error med %.2f p95 %.2f max %.2f m\n",
           tile.left,tile.pieces.size(),errors.size(),errors[errors.size()/2],
           errors[errors.size()*95/100],errors.back());
    std::sort(low.begin(),low.end());std::sort(reference.begin(),reference.end());
    assert(!low.empty());
    auto p95=[](const std::vector<float>& v){return v[v.size()*95/100];};
    std::printf("  Same locations at 80 m spacing, p95 %.2f. Below 400 m, new p95 %.2f, worst %.2f.\n",
         p95(reference),p95(low),low.back());
    assert(p95(errors)<p95(reference)*.5f);
    const auto bmp=bitmap(tile),mesh=geometry(tile);
    assert(bmp.data.size()==54+4ull*tile.width()*tile.height()&&bmp.data[0]=='B'&&bmp.data[1]=='M');
    assert(!std::memcmp(mesh.data.data(),"RLF2",4));
}
// Cast a vertical line through the same triangles uploaded to the game.
// A good survey value alone cannot rule out a mesh spanning the cut.
float heightAt(const Atlas& tile,float x,float y) {
    for(const auto& part:tile.pieces) {
        const auto& v=part.vertices;
        const auto& t=part.indices;
        for(size_t i=0;i<t.size();i+=3) {
            auto a=v[t[i]],b=v[t[i+1]],c=v[t[i+2]];
            const float d=(b.y-c.y)*(a.x-c.x)+(c.x-b.x)*(a.y-c.y);
            const float u=((b.y-c.y)*(x-c.x)+(c.x-b.x)*(y-c.y))/d;
            const float w=((c.y-a.y)*(x-c.x)+(a.x-c.x)*(y-c.y))/d;
            if(u>=0&&w>=0&&u+w<=1)return u*a.z+w*b.z+(1-u-w)*c.z;
        }
    }
    assert(false);
    return -1;
}
void verifyCut(const Scene& s,const Atlas& tile) {
    const float x=22575.3f,y=1414.1f;
    const auto mesh=heightAt(tile,x,y);
    const auto surface=relief(s,x,y);
    const auto original=detail(s,x,y,Fines).z;
    assert(std::fabs(mesh-surface)<10&&original-mesh>100);
    const float pit=heightAt(tile,22110.8f,1312.8f);
    const float peak=heightAt(tile,22817.6f,1467.0f);
    assert(pit+70<mesh&&mesh+320<peak);
    std::printf("Impact contact: mesh %.2f, survey %.2f, pre-impact %.2f m, pit %.2f, summit %.2f m\n",
        mesh,surface,original,pit,peak);
}
}
int main() {
    const Scene s{3,3,3,3,131,82373,45000,0,0,0};
    const auto a=bake(s,18800,21920),b=bake(s,21920,25040);
    verify(s,a);verify(s,b);verifyCut(s,b);
    for(int j=0;j<a.height();j++) {
        auto last=&a.pixels[4*((j+1)*a.width()-1)],first=&b.pixels[4*j*b.width()];
        assert(!std::memcmp(last,first,4));
    }
    std::puts("Surface topology, area, UV borders and stream headers OK");
}

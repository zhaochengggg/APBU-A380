"""Exercise the production segment and flight path code without launching the game."""
import shutil
import subprocess
from tempfile import TemporaryDirectory
from pathlib import Path

import layers
import passengers


def check_layers(plan):
    # Compiled tests use the exact generated solids, including partial strips.
    # The input seat index is independent of the old two-seats-per-row table.
    floors = [row[2] for row in plan["hull"]]
    cases = [(0, -55, 152, 251, True), (0, -55, 542, 252, True),
             (0, -55, 318, 252, False), (0, -55, 542, 476, False),
             (0, -55, 152, 85, False), (0, -900, 300, 200, False)]
    for stair in plan["stairs"]:
        q = floors[1 if stair["deck"] == 0 else 0]
        cases.append((stair["x"], stair["y"], q-60, q+60, False))
    code = """
#include <cstdio>
#include <cstdlib>
#define CHECK(test) do { if(!(test)) { std::puts(#test); std::exit(1); } } while(0)
#include <cstring>
#include <cstddef>
#include <cmath>
#include <initializer_list>
#include "layers.hpp"
struct Floors { double mainFloor,upperFloor; };
""" + f"constexpr Floors geometry={{{floors[0]},{floors[1]}}};\n" + layers.layer_header(plan)
    code += """
#include "layer_fit.hpp"
using namespace layers;
void ray(Point a,Point b,int expected) {
    CHECK(CrossesFloor(&a,&b)==expected);
    CHECK(CrossesFloor(&b,&a)==expected);
}
int main() {
    ray({-70,-55,590},{22,-55,282},true);
    ray({-245,-55,365},{22,-55,282},false);
"""
    for x, y, z0, z1, blocked in cases:
        code += f"    ray({{{x},{y},{z0}}},{{{x},{y},{z1}}},{int(blocked)});\n"
    code += """
    // Upper sidewall and lower ceiling repros from the same closed-door
    // roll. Original trace hit the shell or the floor of the next cabin.
    for(double sign:{-1.,1.}) {
        Point body{-371.73,242.28*sign,548.51}, hit{body.x,body.y,647.34};
        FitStand(&body,&hit,66,22.5);
        CHECK(hit.x==body.x && hit.y*sign>190 && hit.y*sign<240);
        CHECK(hit.z==geometry.upperFloor+68.5);
        for(const auto& panel:standingFaces) {
            if(panel.floor!=geometry.upperFloor || body.x<panel.left || body.x>panel.right) continue;
            CHECK(panel.ny*hit.y+panel.nz*hit.z+22.5+43.5*std::abs(panel.nz)<panel.offset);
        }
        body={-77,sign*255.70,445.38};hit={body.x,body.y,543.0};
        FitStand(&body,&hit,66,22.5);
        CHECK(hit.z==geometry.mainFloor+68.5 && std::abs(hit.y-sign*252.43)<.05);
    }
    // Do not move valid stock targets, a fall outside the shell, a
    // body over the stair cut, in the hold, or above the roof.
    for(const auto& hip:{Point{0,25,319},Point{0,310,544},Point{910,-5,542},
                         Point{-372,244,652},Point{0,0,150},Point{0,0,760}}) {
        Point dest{hip.x,hip.y,hip.z==319?318.15:805};
        Point copy=dest;
        FitStand(&hip,&dest,66,22.5);
        CHECK(!memcmp(&dest,&copy,sizeof dest));
    }
    unsigned char actor[0xc00]{}, root[0x240]{};
    const auto component=root;
    memcpy(actor+0x1b8,&component,sizeof component);
    int seat=0;
    for(auto goal:approaches) {
        const auto& lane=lanes[goal.z==geometry.upperFloor];
        Point here{goal.x,lane.center,goal.z+68};
        memcpy(root+0x210,&here,sizeof here);
        memcpy(actor+0x990,&seat,sizeof seat);
        Point path[2]={{here.x,30,0},{-1000,-50,0}};
        Route route{path,2,2,0};
        memcpy(actor+0xb68,&route,sizeof route);
        for(auto state:{2,3,6,7}) {
            actor[0x940]=static_cast<byte>(state);
            FitFlightPath(actor);
            CHECK(path[0].z==0 && path[1].z==0);
        }
        actor[0x940]=4;
        FitFlightPath(actor);
        CHECK(path[0].z==goal.z && path[1].z==goal.z);
        CHECK(std::abs(path[1].y-lane.center)<=lane.jitter+.001);
        CHECK(path[1].x==lane.rear);
        Point old=path[1];
        FitFlightPath(actor);
        CHECK(!memcmp(path+1,&old,sizeof old));
        actor[0x940]=5;
        for(int n:{1,2}) {
            route.count=n;
            memcpy(actor+0xb68,&route,sizeof route);
            path[0]={here.x,50,0};path[1]={-100,-40,0};
            FitFlightPath(actor);
            CHECK(!memcmp(path+n-1,&goal,sizeof goal));
            CHECK(path[0].z==goal.z);
        }
        ++seat;
    }
}
"""
    with TemporaryDirectory() as tmp:
        directory = Path(tmp)
        env = passengers.msvc()
        source = directory / "layers_test.cpp"
        source.write_text(code, encoding="ascii")
        native = Path(passengers.__file__).resolve().parents[1] / "native"
        subprocess.run([shutil.which("cl.exe", path=env["PATH"]), "/nologo", "/std:c++17",
                        "/W4", "/WX", "/O2", "/I" + str(native), source], check=True, cwd=directory, env=env)
        subprocess.run([directory / "layers_test.exe"], cwd=directory, check=True)

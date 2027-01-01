// Demo 27809580. Only adapt spatial inputs. The crew, passenger and
// hazard still own the actions, timers, speed, success and replication.
#pragma once
namespace layers {
struct Point { double x,y,z; };
struct StandingFace { double left,right,ny,nz,offset,floor; };
struct Lane { double rear,front,center,jitter,floor; };
struct Solid {
    double left,right,nearY,farY,bottom,top;
    static bool clip(double a,double b,double lo,double hi,double& start,double& end) {
        if(a==b) return a>=lo && a<=hi;
        const double u=((a<b?lo:hi)-a)/(b-a), v=((a<b?hi:lo)-a)/(b-a);
        if(u>start) start=u;
        if(v<end) end=v;
        return start<=end;
    }
    bool crosses(Point a,Point b) const {
        if((a.z>=top && b.z>=top)||(a.z<=bottom && b.z<=bottom)) return false;
        double l=0,r=1;
        return clip(a.z,b.z,bottom,top,l,r) && clip(a.x,b.x,left,right,l,r)
            && clip(a.y,b.y,nearY,farY,l,r);
    }
};
}

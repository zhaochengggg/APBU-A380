// Six cylindrical charts share one material. The seam wraps in angle,
// with separate end padding in the atlas so filtering cannot bleed across.
#pragma once
namespace visitors {
struct RGB {
    double r,g,b;
    RGB operator*(double f) const {return {r*f,g*f,b*f};}
    RGB operator+(RGB c) const {return {r+c.r,g+c.g,b+c.b};}
};
inline RGB fade(RGB a,RGB b,double m){return a*(1.-m)+b*m;}
inline double stripe(double x,double width){return 1.-ramp(0.,width,std::abs(x));}
inline double seam(double t){return std::abs(t-std::round(t));}

inline RGB texel(int tile,double u,double v) {
    const double a=2*pi*u,x=cos(a),y=sin(a);
    const double stretch=tile==3?5.0:tile==1?3.6:1.55;
    const double w=v*stretch;
    const double b=noise(3*x,3*y,6*w,133);
    const double c=noise(14*x,14*y,24*w+3*b,721);
    const double grit=noise(55*x+2*c,55*y,95*w,433);
    const double dust=noise(95*x,95*y,187*w,907);
    const double mottled=.54*(c-.5)+.36*(grit-.5)+.38*(dust-.5);
    const double sun=.5+.5*cos(a-.58);
    const double light=.105+.102*sun+.79*sq(sun);
    const double rim=.18*stripe(sun-.29,.175);
    const double crack=std::abs(b+.31*c+.154*grit-.733);
    const RGB night{4,7,17},mint{67,247,221},gold{255,148,51};
    if(tile<=1) {
        // A basalt gauntlet with staggered, nacreous knuckle plates. A
        // hot interior is exposed through branching cracks at the joints.
        const double cuts=seam(v*(tile==1?6.:4.)+.09*sin(4*a)+.08*b+.03*c);
        const double joint=stripe(cuts,.085);
        const double trim=stripe(cuts-.107,.043);
        const double dull=.73+.52*b+mottled-.6*stripe(crack,.037);
        const double k=(.19+light*.87+rim)*dull*(1.-.76*joint);
        const double horn=tile==1 ? ramp(.78,.898,v+.023*c) : 0.;
        const double exposed=stripe(crack,.019)*ramp(.32,.69,c)+.74*joint*sq(b);
        const RGB rock=fade({86,88,129},{166,181,211},ramp(.23,.78,b));
        const RGB plate=fade(rock,{233,180,115},.64*trim+.33*stripe(crack-.046,.025));
        return night+fade(plate,{243,191,110},horn)*k+gold*(exposed*(.33+light)+.37*horn*sq(sun));
    }
    if(tile==2) {
        const double spiral=9*v+u*4+.16*sin(6*a+7*v)+.13*c;
        const double ridge=seam(spiral);
        const double split=seam(12*u-2*v+.08*b);
        const double tone=(.66+.33*b+.17*cos(spiral*2*pi)+mottled)*(1-.73*stripe(split,.066));
        const RGB blade=fade({23,75,99},{119,193,163},.34+.64*stripe(ridge,.28));
        const double beacon=stripe(split,.036)*ramp(.27,.76,c)+stripe(ridge,.045)*sq(b);
        return night+blade*((.22+light+.65*rim)*tone)+mint*beacon+gold*(.72*stripe(v-.12,.026));
    }
    if(tile==3) {
        const double line=seam(4*u+.10*sin(27*v)+.038*b);
        const double bead=seam(23*v+.12*sin(4*a));
        const double node=std::hypot(line*2.,bead*.84);
        const double tuft=stripe(node-.176,.058)+.23*stripe(node,.24);
        const double keel=stripe(line,.037);
        const double rib=.84+.135*sin(46*pi*v+sin(4*a))+.22*b+mottled;
        const RGB colour=fade({39,101,114},{124,204,184},.39+.52*stripe(line,.37));
        return night+colour*((.105+light+rim)*rib)+mint*(.58*keel+.33*stripe(line-.22,.021))
                    +gold*(tuft*.91+.78*ramp(.88,.99,v));
    }
    if(tile==4) {
        const double rings=seam(5*v+.1*sin(7*a+10*v)+.175*b);
        const double rays=seam(u*29+.82*v+.14*c);
        const double fire=.31+.51*stripe(rings,.16)+.35*stripe(rays,.215)+mottled;
        const double k=1.-ramp(.06,.83,v);
        return RGB{3,2,9}+fade({158,26,37},{255,162,58},1.-ramp(.03,.39,v))*(k*fire)
            +RGB{255,228,150}*(stripe(v-.095,.051)*(.53+b));
    }
    // Polar accretion sheet. Light follows the tidal filaments, leaving
    // the throat dark enough to silhouette the fingers as they emerge.
    const double warp=a-6.9*v+1.9*v*v;
    const double p=noise(4*cos(warp),4*sin(warp),v*9,843);
    const double m=noise(12*cos(warp),12*sin(warp),v*24+.9*p,839);
    const double strands=seam(24*v+3*u+1.62*p+.47*m+.18*grit);
    const double edge=v-.77+.029*(m-.44)+.055*(p-.5);
    const double lens=stripe(edge,.28)*(.30+.7*p);
    const double upwell=std::pow(sat(1.-std::abs(edge)*3.1),3.);
    const double filament=(.21+.88*stripe(strands,.136))*(.35+m);
    const RGB vapour=fade({102,38,196},{237,72,90},.5+.5*sin(3*a+8*v+2*p));
    return RGB{2,2,8}+vapour*(lens*.88+upwell*(.93+filament))+
        RGB{255,204,127}*(stripe(edge,.065)*(.61+filament)+.69*stripe(edge-.102,.019))+
        RGB{89,137,255}*(stripe(edge+.155,.055)*filament+.19*sq(p)*ramp(.21,.76,v));
}
inline int bake(const char* file) {
    constexpr int N=512,W=N*2,H=N*3;
    std::vector<unsigned char> data(W*H*3);
    for(int j=0;j<H;++j)for(int i=0;i<W;++i) {
        const double u=sat((i%N-2.)/(N-5.)),v=sat((j%N-2.)/(N-5.));
        const RGB p=texel(j/N*2+i/N,u,v);
        int k=(j*W+i)*3;
        for(double f:{p.r,p.g,p.b})data[k++]=static_cast<unsigned char>(std::clamp(f+.5,0.,255.));
    }
    const auto f=std::fopen(file,"wb");
    if(!f)return 3;
    const bool ok=std::fwrite(data.data(),1,data.size(),f)==data.size();
    return std::fclose(f)==0&&ok ? 0 : 4;
}
}

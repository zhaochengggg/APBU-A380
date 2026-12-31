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
    const double stretch=tile==3?3.3:tile==1?3.6:1.55;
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
    const RGB night{4,7,17},gold{255,148,51};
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
    if(tile==3) {
        // The inner surface faces the catch. Paired, staggered pads get
        // progressively closer and shallower along the taper.
        const double edge=std::abs(u-.5)+.027*(b-.5)+.014*(c-.5);
        const double ventral=1-ramp(.136,.202,edge);
        const double streak=stripe(edge-.197,.031)*(.29+.71*b);
        const double sheen=std::pow(.5+.5*cos(a-1.12+.25*b),10);
        const double spot=stripe(crack,.056)*ramp(.55,.82,grit);
        const RGB back=fade({44,28,75},{57,157,170},ramp(.21,.87,b+.31*mottled));
        const RGB underside=fade({104,36,76},{213,112,111},.20+.54*c+.19*y);
        RGB arm=night+fade(back,underside,ventral)*
            ((.31+.54*light+.21*ventral+rim)*(.90+.29*b+.72*mottled));
        arm=arm+RGB{120,181,216}*(sheen*(.23+.48*c)+spot*.50+streak*.31);
        const double row=v*11.+v*v*8.+(u<.5?.22:-.22);
        const double px=(std::abs(u-.5)-.071)/.055;
        const double py=(row-std::round(row)) / (.38-.20*v);
        const double d=std::hypot(px,py);
        const double cup=stripe(d-.73,.39);
        const double exposed=ramp(.055,.17,v)*(1.-ramp(.81,.99,v));
        const double relief=(.84-.23*px-.35*py)*cup+.26*stripe(d,.7);
        arm=arm*(1.-exposed*.63*stripe(d-1.,.50));
        return arm+RGB{181,139,87}*(relief*exposed);
    }
    if(tile==2||tile==4) {
        // Both charts start at the same meridian of the rolled edge.
        // Broad folds follow the eight lobes. Light dies away rapidly
        // down a single funnel so its centre reads even at a distance.
        const double fold=.5-.5*cos(8*a+.21*sin(3*a)+.42*v);
        const double stria=.5+.5*cos(47*a+.84*sin(11*a)+1.7*b+.5*c+3*v);
        const double glint=.24+.31*fold+.33*stria+.19*b+.42*mottled;
        const RGB coral=fade({127,46,69},{247,163,98},.53*fold+.37*stria);
        const RGB lip=coral*glint+RGB{76,34,19}*(.48+.45*sun);
        if(tile==4) {
            const double depth=v+.045*(b-.5)+.021*(c-.5);
            const double roll=1.-ramp(.014,.26,depth);
            const double throat=1.-ramp(.13,.78,depth);
            const double flute=.5+.5*cos(23*a+2.9*v+.94*b+.76*stria);
            const double crease=.49+.32*fold+.27*flute+.56*mottled;
            const RGB recess=RGB{2,1,6}+RGB{96,21,38}*(sq(throat)*crease);
            const double ridge=stripe(v-.06-.012*sin(8*a)-.019*(c-.5),.047);
            return fade(recess,lip,roll)+RGB{238,148,78}*(.47*ridge*glint);
        }
        const double lobe=.48+.49*fold+.18*b;
        const double spec=stripe(crack,.064)*ramp(.41,.82,grit);
        const double silk=.5+.5*cos(a-.53);
        const RGB pigment=fade({42,25,70},{73,162,175},ramp(.19,.86,b+.3*mottled));
        RGB skin=night+pigment*((.32+.84*sq(silk))*(lobe+.74*mottled));
        skin=skin+RGB{128,202,218}*(spec*.69+sq(stripe(fold-.71,.26))*.12*b);
        skin=fade(skin,RGB{13,13,31},ramp(.74,1.,v));
        return fade(lip,skin,ramp(0.,.18+.041*fold,v));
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

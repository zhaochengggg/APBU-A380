// Six atlas tiles share one material. The seam wraps in angle,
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

// A weathered carbonate crust over dark, split basalt. Bake both the
// albedo and raking light from the same height field. Wrapping it around
// a cylinder keeps the texture continuous at the arm and mantle seams.
struct Stone {double h, chalk, fault, band;};
inline Stone strata(double a,double v,bool arm) {
    const double x=cos(a), y=sin(a);
    const double w=v*(arm?5.1:1.32);
    const double warp=noise(x*2.7,y*2.7,w*3.7,486);
    const double block=noise(x*5.+.87*warp,y*5.,w*7.,611);
    const double rubble=noise(x*14.,y*14.+block,w*17.+1.2*warp,425);
    const double grain=noise(x*32.+rubble,y*32.,w*41.+block,651);
    const double chip=noise(x*69.,y*69.+.5*grain,w*91.,620);
    const double fault=stripe(block+.18*rubble+.047*grain-.58,.054);
    const double bed=3.85*w+.37*sin(2*a-1.7*w)+.83*warp+.18*rubble;
    const double vein=stripe(seam(bed),.11);
    const double chalk=sat(.16+.68*warp+.52*(rubble-.45)+.26*(block-.5)-.23*fault);
    const double h=.43*block+.205*rubble+.14*grain+.09*chip
                  -.057*fault-.047*vein+.071*std::abs(grain-.52);
    return {h,chalk,fault,vein};
}
inline RGB crust(double a,double v,int tile) {
    const bool arm=tile==3,throat=tile==4;
    const double w=throat?-.95*v:v;
    const Stone s=strata(a,w,arm);
    const double dx=strata(a+.013,w,arm).h-s.h;
    const double dy=strata(a,w+.0023,arm).h-s.h;
    const double block=sat(.98+1.18*(s.h-.48)-.39*s.fault-.31*s.band);
    const double flecks=noise(147*cos(a),147*sin(a),781*w,771)-.5;
    const double facets=std::clamp(.81+3.55*dx-4.7*dy+.47*flecks,.17,1.39);
    const double side=cos(a-.54+.19*(s.chalk-.5));
    const double key=ramp(-.63,.96,side);
    const double horizon=stripe(side+.29,.31);
    const double frost=ramp(.49,.86,s.chalk+.41*(s.h-.46)+.29*flecks);
    const RGB stone=fade({99,85,70},{222,216,196},.71*s.chalk+.29*frost);
    const RGB shade{31,39,51};
    const double ao=.53+.47*block;
    const double rim=arm?(1.14-.245*v):1.;
    const double sun=arm?(.118+.91*key):(.27+.73*key);
    const double soft=arm?.245:.21;
    RGB skin=(stone*((soft+1.03*sun)*facets)+shade*(.42+.6*horizon+.35*(1-sun)))*ao;
    skin=skin+RGB{80,98,114}*(.53*horizon*facets+.24*frost*key);
    if(arm) {
        return RGB{7,10,12}+skin*rim;
    }
    // The leading edges of the two charts meet at w=0. Keep the opening
    // in shadow, with a broad broken face around it instead of a light ring.
    const double cavity=ramp(-.245,.076,w+.047*(s.chalk-.54)+.028*(s.h-.51));
    const double back=1.-.82*ramp(.46,1.,w);
    const double terrace=1.-.29*stripe(w-.57-.054*cos(3*a)-.038*s.chalk,.08);
    return fade({2,3,5},skin*(back*terrace),cavity);
}

// Continue each sector of the front and rear charts onto the arm.
// The angular perimeter and shoulder rows correspond to socket() in Lua.
inline RGB branch(int x,int y) {
    const int id=x/128+4*(y/256);
    const double u=sat((x%128-2.)/123.),chart=sat((y%256-2.)/251.);
    // Invert the shoulder-biased V coordinate used by the mesh.
    const double v=1.5-sqrt(2.25-2.*chart);
    const double a=2*pi*u, mid=pi*(id+.5)/4., k=16*u;
    const double column=k<=3 ? k+3 : k<5 ? 6 : k<=11 ? 11-k : k<13 ? 0 : k-13;
    const double row=k<=3 ? 11 : k<4 ? 11-3*(k-3) : k<5 ? 8-4*(k-4) :
                     k<=11 ? 4 : k<12 ? 4+4*(k-11) : k<13 ? 8+3*(k-12) : 11;
    const double shoulder=pi*(id+column/6)/4;
    // The first ring meets the boundary cut from the mantle chart.
    const double blend=ramp(0.,.098,v);
    const RGB joint=crust(mix(mid,shoulder,.34),mix(.375,row/20.,.18),2);
    const RGB arm=crust(a+mid,v,3);
    return fade(joint,arm,blend);
}
inline RGB texel(int tile,double u,double v) {
    const double a=2*pi*u,x=cos(a),y=sin(a);
    if(tile==2||tile==4)return crust(a,v,tile);
    const double stretch=tile==1?3.6:1.55;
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
        const int tile=j/N*2+i/N;
        const RGB p=tile==3?branch(i%N,j%N):texel(tile,u,v);
        int k=(j*W+i)*3;
        for(double f:{p.r,p.g,p.b})data[k++]=static_cast<unsigned char>(std::clamp(f+.5,0.,255.));
    }
    const auto f=std::fopen(file,"wb");
    if(!f)return 3;
    const bool ok=std::fwrite(data.data(),1,data.size(),f)==data.size();
    return std::fclose(f)==0&&ok ? 0 : 4;
}
}

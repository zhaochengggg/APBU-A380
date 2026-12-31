// Transient between the route baker and the engine's texture importer.
// Fixed little-endian stream for the Windows demo. No extracted resources.
#pragma once
#include "relief_bake.hpp"

namespace lithic {
struct Bytes {
    std::vector<Byte> data;
    void append(const void* p,size_t n) {
        const auto* v=static_cast<const Byte*>(p);
        data.insert(data.end(),v,v+n);
    }
    void word(std::int32_t n){append(&n,sizeof n);}
};
inline Bytes bitmap(const Atlas& t) {
    Bytes f;
    f.data.reserve(t.pixels.size()+54);
    f.append("BM",2);
    const int bytes=int(t.pixels.size());
    for(const int n:{54+bytes,0,54,40,t.width(),t.height(),0x200001,0,bytes,0,0,0,0})f.word(n);
    f.append(t.pixels.data(),t.pixels.size());
    return f;
}
inline Bytes geometry(const Atlas& t) {
    Bytes g;
    static_assert(sizeof(Point)==12);
    g.append("RLF2",4);
    for(int n:{t.left,t.right,t.width(),t.height(),int(t.pieces.size())})g.word(n);
    for(const auto& p:t.pieces) {
        g.word(p.translucent?1:0);
        g.word(int(p.vertices.size()));
        g.word(int(p.indices.size()));
        g.append(p.vertices.data(),p.vertices.size()*sizeof(Point));
        g.append(p.indices.data(),p.indices.size()*sizeof(std::uint32_t));
    }
    return g;
}
}

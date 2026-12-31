; Demo 27809580, TJPassenger vomiting branch. The original instruction
; returns a height in XMM0. Read the actor Z saved by the caller, keeping
; all other registers intact. The next comparison sets its own flags.
OPTION CASEMAP:NONE
EXTERN UpperDeckZ:QWORD
EXTERN MainSurfaceZ:QWORD
EXTERN UpperSurfaceZ:QWORD
.CODE
; The updated event reuses a loose item. Each shelf is above the
; original release height. Exclude loose items lying on either floor.
EXTERN MainShelfMin:QWORD
EXTERN UpperShelfMin:QWORD
EXTERN MainBagZ:REAL4
EXTERN UpperBagZ:REAL4
PUBLIC CheckBinHeight, DropBinBag
CheckBinHeight PROC
    movups xmm1,xmmword ptr [rcx+110h]
    comisd xmm0,UpperDeckZ
    jb checkMain
    comisd xmm0,UpperShelfMin
    ret
checkMain:
    comisd xmm0,MainShelfMin
    ret
CheckBinHeight ENDP
DropBinBag PROC
    ; Keep the native per-item separation in XMM0. RBP-70h still
    ; contains this item's old Z before the next native store.
    movups [rsp+8],xmm1
    movsd xmm1,qword ptr [rbp-70h]
    comisd xmm1,UpperDeckZ
    jb dropMain
    addss xmm0,UpperBagZ
    jmp dropDone
dropMain:
    addss xmm0,MainBagZ
dropDone:
    movups xmm1,[rsp+8]
    ret
DropBinBag ENDP

PUBLIC PassengerSurface
PassengerSurface PROC
    movsd xmm0, qword ptr [rbp+1fh]
    comisd xmm0, UpperDeckZ
    jb lowerDeck
    movsd xmm0, UpperSurfaceZ
    ret
lowerDeck:
    movsd xmm0, MainSurfaceZ
    ret
PassengerSurface ENDP

; All calls are within the original plane-interior branches. A CALL adds
; eight bytes to the caller's RSP-based offsets. Leave actor and item
; coordinates alone, projecting only the newly created hazard.
EXTERN MainDeckZ:QWORD
EXTERN CargoSurfaceZ:QWORD
EXTERN MainFireZ:QWORD
EXTERN UpperFireZ:QWORD
EXTERN CargoFireZ:QWORD
EXTERN UnitZ:QWORD

selectDeck MACRO reg, top, main, cargo
    LOCAL lower, bottom, done
    comisd reg, UpperDeckZ
    jb lower
    movsd reg, top
    jmp done
lower:
    comisd reg, MainDeckZ
    jb bottom
    movsd reg, main
    jmp done
bottom:
    movsd reg, cargo
done:
ENDM

PUBLIC ImpactWater, TrailWater, ItemFire, PassengerFire, RandomFire, SpreadFire, FloodNormal
ImpactWater PROC
    movsd xmm0, qword ptr [rsp+88h]   ; coffee / leaking container at impact
    selectDeck xmm0, UpperSurfaceZ, MainSurfaceZ, CargoSurfaceZ
    ret
ImpactWater ENDP

TrailWater PROC
    ; First trail uses the actor location at rbp-30h. The second
    ; obtains it in the rsp+60h output buffer before reading X and Y.
    movups [rsp+8], xmm10
    movsd xmm10, qword ptr [rbp-20h]
    selectDeck xmm10, UpperSurfaceZ, MainSurfaceZ, CargoSurfaceZ
    movsd qword ptr [rbp-50h], xmm10
    movups xmm10, [rsp+8]
    ret
TrailWater ENDP
PUBLIC TrailWaterLate
TrailWaterLate PROC
    movups [rsp+8], xmm11
    movsd xmm11, qword ptr [rsp+78h]
    selectDeck xmm11, UpperSurfaceZ, MainSurfaceZ, CargoSurfaceZ
    movsd qword ptr [rbp-50h], xmm11
    movups xmm11, [rsp+8]
    ret
TrailWaterLate ENDP

ItemFire PROC
    movsd xmm0, qword ptr [rsp+58h]
    selectDeck xmm0, UpperFireZ, MainFireZ, CargoFireZ
    ret
ItemFire ENDP
PassengerFire PROC
    movsd xmm0, qword ptr [rbp-31h]
    selectDeck xmm0, UpperFireZ, MainFireZ, CargoFireZ
    ret
PassengerFire ENDP
RandomFire PROC
    ; DIL is the original cargo selection, also used by the announcement.
    test dil, dil
    jnz freight
    movsd xmm1, MainFireZ
    ret
freight:
    movsd xmm1, CargoFireZ
    ret
RandomFire ENDP
SpreadFire PROC
    movsd xmm0, qword ptr [rsp+58h]   ; source fire, not the test point 40 cm above
    selectDeck xmm0, UpperFireZ, MainFireZ, CargoFireZ
    ret
SpreadFire ENDP
FloodNormal PROC
    ; After the puddles the original code reuses XMM8 as a unit normal.
    movsd xmm8, UnitZ
    movsd qword ptr [rsp+78h], xmm8
    ret
FloodNormal ENDP

; The native flap sound starts centered on the wing root. Keep X,Y zero.
EXTERN WingRootZ:QWORD
PUBLIC FlapSound
FlapSound PROC
    movsd xmm0, WingRootZ
    movsd qword ptr [rsp+48h], xmm0
    xorps xmm0, xmm0
    ret
FlapSound ENDP
END

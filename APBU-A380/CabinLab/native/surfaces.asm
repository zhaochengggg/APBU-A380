; Demo 27472029, TJPassenger vomiting branch. The original instruction
; returns a height in XMM0. Read the actor Z saved by the caller, keeping
; all other registers intact. The next comparison sets its own flags.
OPTION CASEMAP:NONE
EXTERN UpperDeckZ:QWORD
EXTERN MainSurfaceZ:QWORD
EXTERN UpperSurfaceZ:QWORD
.CODE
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
    ; The two original stores use XMM10 for 1.0 in other branches too.
    ; Preserve it and the live XY pair in XMM0.
    movups [rsp+8], xmm10
    movsd xmm10, qword ptr [rsp+58h]
    selectDeck xmm10, UpperSurfaceZ, MainSurfaceZ, CargoSurfaceZ
    movsd qword ptr [rbp-30h], xmm10
    movups xmm10, [rsp+8]
    ret
TrailWater ENDP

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

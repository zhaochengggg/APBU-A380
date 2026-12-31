; TJPlane's manual flight branch has already combined pilot input, speed
; authority and self-leveling in xmm6. Preserve all other live registers.
OPTION CASEMAP:NONE
EXTERN CabinRollScale:REAL4
EXTERN CabinRollExponent:REAL4
.CODE
PUBLIC CabinRollTarget
CabinRollTarget PROC
    mulss xmm6, DWORD PTR [CabinRollScale]
    movaps xmm0, xmm12
    mulss xmm0, DWORD PTR [CabinRollExponent]
    ret
CabinRollTarget ENDP
END

; TJPlane's manual flight branch has already combined pilot input, speed
; authority and self-leveling in xmm6. Preserve all other live registers.
OPTION CASEMAP:NONE
EXTERN CabinRollScale:REAL4
EXTERN CabinRollExponent:REAL4
EXTERN CabinGustRoll:REAL4
EXTERN CabinGustPitch:REAL4
EXTERN CabinGustCamera:REAL4
EXTERN CabinAPRadius2:REAL4
.CODE
; Preserve the original addition and comparison flags for the native
; conditional jump. Keep xmm10 intact for the separate leveling check.
PUBLIC CabinAPRange
CabinAPRange PROC
    addss xmm0, xmm1
    comiss xmm0, DWORD PTR [CabinAPRadius2]
    ret
CabinAPRange ENDP

PUBLIC CabinRollTarget
CabinRollTarget PROC
    mulss xmm6, DWORD PTR [CabinRollScale]
    movaps xmm0, xmm12
    mulss xmm0, DWORD PTR [CabinRollExponent]
    ret
CabinRollTarget ENDP

; The original shared gust factor feeds roll in xmm7 and pitch on the
; caller's stack at +54h. The helper return address adds eight bytes.
PUBLIC CabinGustAxes
CabinGustAxes PROC
    movaps xmm1, xmm7
    mulss xmm1, DWORD PTR [CabinGustPitch]
    movss DWORD PTR [rsp+05Ch], xmm1
    mulss xmm7, DWORD PTR [CabinGustRoll]
    ret
CabinGustAxes ENDP

; The native jolt already recorded its severity. Adjust only the outgoing
; MultiShake amount for weather sources. The difference
; of the two return addresses is independent of the module's load address.
PUBLIC CabinWeatherShake
CabinWeatherShake PROC
    mov rcx, rbx
    movaps xmm1, xmm6
    mov rax, QWORD PTR [rsp+150h]  ; three pushes, 130h frame, helper return
    sub rax, QWORD PTR [rsp]
    cmp rax, 04AA73C5h-04A973ACh  ; light / heavy gust
    je weather
    cmp rax, 04A8D74Bh-04A973ACh  ; air pocket entry
    je weather
    cmp rax, 04AA1E65h-04A973ACh  ; air pocket recovery
    je weather
    ; A drop can also trip the native acceleration threshold. Its
    ; independent shake caps at 0.5 even after the load is reduced.
    cmp rax, 04AA191Ah-04A973ACh
    jne finished
    cmp DWORD PTR [r15+07ECh], 0 ; only while a pocket drop is active
    jle finished
weather:
    mulss xmm1, DWORD PTR [CabinGustCamera]
finished:
    ret
CabinWeatherShake ENDP
END

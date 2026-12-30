; 27472029 only. Each site is checked in events.hpp. Caller RSP before
; the indirect call is aligned. Nested calls include 32 bytes home space.
OPTION CASEMAP:NONE
EXTERN FitFlightPath:PROC
EXTERN CrossesFloor:PROC
EXTERN MainDeckZ:QWORD
EXTERN UpperDeckZ:QWORD
.CONST
OutsideRange DWORD 7f7fffffh
.CODE
PUBLIC WalkPath, FireRange, SlipHeight, FloodPassengers, BinPassengers

WalkPath PROC FRAME
    sub rsp,28h
    .allocstack 28h
    .endprolog
    ; Native movement has saved both speeds on the stack and the plane
    ; pointer in R14. No volatile argument registers are live here.
    mov rcx,rbx
    call FitFlightPath
    movsxd rdx,dword ptr [rbx+0b78h]
    add rsp,28h
    ret
WalkPath ENDP

FireRange PROC FRAME
    sub rsp,68h
    .allocstack 68h
    .endprolog
    ; RAX = native aim origin. XMM6 = XY of the fire. Its native target
    ; is 30 cm above the base (XMM8). Keep the direction for the cone test.
    movups [rsp+38h],xmm2
    movups [rsp+48h],xmm3
    movups [rsp+58h],xmm4
    movups [rsp+20h],xmm6
    movsd xmm0,qword ptr [rsp+0e0h]
    addsd xmm0,xmm8
    movsd qword ptr [rsp+30h],xmm0
    mov rcx,rax
    lea rdx,[rsp+20h]
    call CrossesFloor
    movups xmm2,[rsp+38h]
    movups xmm3,[rsp+48h]
    movups xmm4,[rsp+58h]
    sqrtsd xmm0,xmm2
    cvtpd2ps xmm5,xmm0
    test eax,eax
    jz clearFire
    movaps xmm5,xmm9    ; existing >= range branch skips this target only
clearFire:
    add rsp,68h
    ret
FireRange ENDP

; The same spray has three additional cone tests for physical impulses.
; All use the same nozzle at [rbp-70h] and different native direction
; vectors. Preserve the live direction and the current item pointer.
PUBLIC ItemRange, CrewRange, PassengerRange
sprayRange MACRO symbol, rootOp, resultReg, dx, dy, dz
    LOCAL unblocked, finished
symbol PROC FRAME
    sub rsp,98h
    .allocstack 98h
    .endprolog
    rootOp xmm0,xmm2
    cvtpd2ps resultReg,xmm0
    ; Reject no targets here. Only avoid the segment test if origin and
    ; endpoint are at precisely the same elevation.
    xorpd xmm0,xmm0
    comisd xmm0,dz
    je finished
    mov [rsp+40h],rax
    movups [rsp+50h],xmm3
    movups [rsp+60h],xmm4
    movups [rsp+70h],xmm5
    movsd xmm0,qword ptr [rbp-70h]
    movsd xmm1,qword ptr [rbp-68h]
    movsd xmm2,qword ptr [rbp-60h]
    addsd xmm0,dx
    addsd xmm1,dy
    addsd xmm2,dz
    movsd qword ptr [rsp+20h],xmm0
    movsd qword ptr [rsp+28h],xmm1
    movsd qword ptr [rsp+30h],xmm2
    lea rcx,[rbp-70h]
    lea rdx,[rsp+20h]
    call CrossesFloor
    test eax,eax
    mov rax,[rsp+40h]
    movups xmm3,[rsp+50h]
    movups xmm4,[rsp+60h]
    movups xmm5,[rsp+70h]
    jz unblocked
    movss resultReg,OutsideRange
unblocked:
finished:
    add rsp,98h
    ret
symbol ENDP
ENDM
sprayRange ItemRange, sqrtsd, xmm6, xmm5, xmm3, xmm4
sprayRange CrewRange, sqrtpd, xmm5, xmm6, xmm4, xmm3
sprayRange PassengerRange, sqrtpd, xmm6, xmm7, xmm5, xmm4

SlipHeight PROC FRAME
    sub rsp,28h
    .allocstack 28h
    .endprolog
    ; Original XY and speed tests have passed. The actor root may be null.
    test rcx,rcx
    jz clearSlip
    add rcx,210h
    lea rdx,[rsp+70h]
    call CrossesFloor
    test eax,eax
    jz clearSlip
    movaps xmm0,xmm7    ; existing < height branch rejects the slip
    jmp endSlip
clearSlip:
    movsd xmm0,qword ptr [rbp-70h]
    subsd xmm0,qword ptr [rsp+80h]
    andps xmm0,xmm6
endSlip:
    add rsp,28h
    ret
SlipHeight ENDP

; These two events originate exclusively in the main cabin. Native XY
; comparisons use different squared radii, both strict less-than.
mainCabin MACRO radius
    LOCAL other,done
    movsd xmm2,qword ptr [rax+10h]
    comisd xmm2,MainDeckZ
    jb other
    comisd xmm2,UpperDeckZ
    jae other
    mulsd xmm0,xmm0
    mulsd xmm1,xmm1
    addsd xmm0,xmm1
    jmp done
other:
    movaps xmm0,radius
done:
    ret
ENDM
FloodPassengers PROC
    mainCabin xmm6
FloodPassengers ENDP
BinPassengers PROC
    mainCabin xmm7
BinPassengers ENDP
END

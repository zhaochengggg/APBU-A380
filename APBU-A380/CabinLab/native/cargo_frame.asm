; Demo 27809580 only. The original Fit call stores its result pointer at
; [rsp+68h]. Our result embeds the query immediately after the four stock
; bytes. Pass that pointer explicitly. No current rack, globals or TLS.
OPTION CASEMAP:NONE
EXTERN CargoProject:PROC
EXTERN CargoCandidate:PROC
EXTERN CargoMembership:QWORD
.CODE
PUBLIC FitOccupancy, FitBounds, UnderCursor, AtCell, CanRemove, LookupCell
FitOccupancy PROC
    mov rcx, rax
    mov rdx, [rsp+70h]
    jmp CargoProject
FitOccupancy ENDP

FitBounds PROC
    mov r8, [rsp+70h]
    jmp CargoCandidate
FitBounds ENDP

; Each consumer retains the stock item's 16-bit field in eax/ecx. Query
; a read-only 64- or 128-bit set by physical slot. Only CF is returned to the
; original branch. R11 is unused across these leaf sites in this build.
UnderCursor PROC
    movzx eax, word ptr [r13+2fch]
    lea r11, CargoMembership
IFDEF CABINLAB_DUAL_FLOOR
    lea r11, [r11+rax*8]
ENDIF
    bt qword ptr [r11+rax*8], r14
    ret
UnderCursor ENDP

AtCell PROC
    movzx eax, word ptr [rax+2fch]
    lea r11, CargoMembership
IFDEF CABINLAB_DUAL_FLOOR
    lea r11, [r11+rax*8]
ENDIF
    bt qword ptr [r11+rax*8], r15
    ret
AtCell ENDP

CanRemove PROC
    movzx ecx, word ptr [rbx+2fch]
    lea r11, CargoMembership
IFDEF CABINLAB_DUAL_FLOOR
    lea r11, [r11+rcx*8]
ENDIF
    bt qword ptr [r11+rcx*8], r14
    ret
CanRemove ENDP

LookupCell PROC
    movzx ecx, word ptr [rax+2fch]
    lea r11, CargoMembership
IFDEF CABINLAB_DUAL_FLOOR
    lea r11, [r11+rcx*8]
ENDIF
    bt qword ptr [r11+rcx*8], rsi
    ret
LookupCell ENDP
END

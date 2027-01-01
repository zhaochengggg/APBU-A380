; Demo 27809580 only. The original Fit call stores its result pointer at
; [rsp+68h]. Our result embeds the query immediately after the four stock
; bytes. Pass that pointer explicitly. No current rack, globals or TLS.
OPTION CASEMAP:NONE
EXTERN CargoProject:PROC
EXTERN CargoCandidate:PROC
EXTERN CargoMembership:QWORD
.CODE
; The only eligible proxy is an unassigned Kind 20 with the full-size
; LD3 collision body. Mesh.ComponentToWorld.Scale3D stays 1.18/1.52/1.23
; even when the first-person skin shrinks. Compare the upper 32 bits of
; each double, allowing for floating-point attachment noise. No ticket,
; tint, slot or actor ID is repurposed. R11 and flags only.
caseSize MACRO item, ordinary
    cmp byte ptr [item+2c8h],14h
    jne ordinary
    cmp dword ptr [item+2f0h],-1
    jne ordinary
    mov r11,[item+4c0h]
    test r11,r11
    jz ordinary
    cmp dword ptr [r11+234h],3ff2e147h
    jne ordinary
    cmp dword ptr [r11+23ch],3ff851ebh
    jne ordinary
    cmp dword ptr [r11+244h],3ff3ae14h
    jne ordinary
ENDM

PUBLIC CaseE, CaseCart, CaseDrop
CaseE PROC
    caseSize rdi, normalE
    ret                         ; ZF set: no E-to-grab fallback for this case
normalE:
    cmp byte ptr [rdi+2c8h],23h
    ret
CaseE ENDP

CaseCart PROC
    cmp byte ptr [rdi+300h],20h
    jne cartDone
    caseSize rsi, normalCart
    test rdi,rdi                ; ZF clear: use default release on LMB
    ret
normalCart:
    cmp byte ptr [rdi+300h],20h
cartDone:
    ret
CaseCart ENDP

CaseDrop PROC
    caseSize rdi, normalDrop
    ret                         ; ZF set: Q uses the native loose release
normalDrop:
    cmp qword ptr [rsi+368h],0
    ret
CaseDrop ENDP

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

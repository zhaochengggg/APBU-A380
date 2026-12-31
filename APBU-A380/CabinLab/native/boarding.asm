; The host gate tick has validated GatePax (or cleared it) and is about
; to iterate its queue. Consume at most one request at this point. No
; passenger, crew or world pointers survive the tick.
OPTION CASEMAP:NONE
EXTERN CabinGateRequest:BYTE
EXTERN CabinGateDecision:QWORD
.CODE
PUBLIC CabinGateTick
CabinGateTick PROC FRAME
    sub rsp,28h
    .allocstack 28h
    .endprolog
    cmp BYTE PTR [CabinGateRequest],0
    je resumeQueue
    mov BYTE PTR [CabinGateRequest],0
    cmp BYTE PTR [r14+3E5h],0       ; bCheckingPassports
    je resumeQueue
    mov rdx,QWORD PTR [r14+3E8h]    ; current passport only
    test rdx,rdx
    jz resumeQueue
    mov rcx,r13                     ; ATJGameMode
    xor r8d,r8d                     ; no crew action
    mov r9b,1                       ; same accept branch as TJPassenger
    call QWORD PTR [CabinGateDecision]
resumeQueue:
    mov rbx,QWORD PTR [r13+3B0h]    ; original queue load
    add rsp,28h
    ret
CabinGateTick ENDP
END

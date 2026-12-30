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
END

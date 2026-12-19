; Efficient Sort contract for the System V AMD64 ABI. The API list, calling
; convention and ownership rules live in the module README; this header keeps
; only what the sources share.
; A sequence is absent only when its descriptor pointer is 0. A present empty
; sequence has length 0 and may have a 0 data pointer. NIL is the null pointer
; and behaves as a black leaf: is_red(NIL) is false and no field of NIL is read.
;
; Register flow notation, used only inside comments of the sources:
;   <r13 = high>           what a register holds from this instruction on
;   <rdx <- r13 (high)>    a copy: destination <- source, value in parentheses
;   <rax <- p>             rax is named after the value it carries, because it
;                          is copied into another register right away
; NASM syntax is `mov dest, src`: `mov rdx, r13` copies r13 into rdx.
%define ABSENT 0
%define BLACK 0
%define RED 1

struc Sequence
    .data:   resq 1             ; pointer to signed 64-bit integers
    .length: resq 1
endstruc

struc RedBlackNode
    .key:   resq 1              ; signed 64-bit integer
    .count: resq 1
    .color: resq 1
    .left:  resq 1              ; RedBlackNode *, 0 for NIL
    .right: resq 1
endstruc

struc RedBlackTree
    .root: resq 1
endstruc

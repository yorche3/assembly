; Distributed Sort contract for the System V AMD64 ABI.
; A valid Sequence has a nonzero address, even when its length is zero.
; data points to length writable int64 values in the non-negative domain;
; data may be zero only when length is zero.
struc Sequence
    .data:   resq 1
    .length: resq 1
endstruc

; Register flow notation, used only inside comments of the sources:
;   <r13 = n>              what a register holds from this instruction on
;   <rdx <- r13 (n)>       a copy: destination <- source, value in parentheses
;   <rax <- x>             rax is named after the value it carries, because
;                          it is copied into another register right away
;   <cell <- rax (x)>      a store: the memory cell receives rax
; NASM syntax is `mov dest, src`: `mov rdx, r13` copies r13 into rdx.

; Each operation takes rdi = Sequence * and returns rax = the same Sequence *,
; sorted in place, or 0 for an absent input. The caller owns the sequence
; and its data before and after the call.
; counting_sort(Sequence *arr) -> Sequence *
; radix_sort(Sequence *arr) -> Sequence *
; bucket_sort(Sequence *arr) -> Sequence *
; shell_sort(Sequence *arr) -> Sequence *

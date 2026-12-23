; Distributed Sort contract for the System V AMD64 ABI.
; A valid Sequence has a nonzero address, even when its length is zero.
; data points to length writable int64 values in the non-negative domain;
; data may be zero only when length is zero.
struc Sequence
    .data:   resq 1
    .length: resq 1
endstruc

; Each operation takes rdi = Sequence * and returns rax = the same Sequence *,
; sorted in place, or 0 for an absent input. The caller owns the sequence
; and its data before and after the call.
; counting_sort(Sequence *arr) -> Sequence *
; radix_sort(Sequence *arr) -> Sequence *
; bucket_sort(Sequence *arr) -> Sequence *
; shell_sort(Sequence *arr) -> Sequence *

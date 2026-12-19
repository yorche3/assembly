%include "efficient_sort.inc"

    extern map_anon

section .text

; Top-down merge sort: halves [low..mid] and [mid+1..high] and merges both
; halves with one auxiliary buffer into a new result sequence, preserving input.

; Merge sort function
; Steps: 1) absent -> ABSENT  2) map the result (descriptor + n elements)
;        3) copy_sequence(arr) into it  4) size <= 1 -> the copy is the answer
;        5) map an O(n) merge buffer  6) merge_help(data, buffer, 0, n - 1)
;        7) release the buffer and return the new descriptor.
; Why: the input is never written, so a single copy up front covers the
; zero/one-element cases too; on a failed second mapping the partial result is
; released with munmap instead of being returned.
; Input: RDI - pointer to the Sequence descriptor, never written
; Output: RAX - new Sequence descriptor with the sorted copy.
;         RAX - 0 when the descriptor is absent or the mapping fails.
; The result is one mmap region: the descriptor followed by its data.
; clobbers: rax, rbx (saved/restored), r12 -> size, r13 -> result,
;           r14 -> buffer
global merge_sort
merge_sort:
    test    rdi, rdi        ; if arr is absent return absent
    jz      .absent

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     rbx, rdi        ; arr
    mov     r12, [rdi + Sequence.length]

    lea     rdi, [r12 * 8 + Sequence_size]  ; descriptor + data
    call    map_anon
    test    rax, rax
    js      .fail
    mov     r13, rax        ; result
    mov     [r13 + Sequence.length], r12
    lea     rcx, [r13 + Sequence_size]
    mov     [r13 + Sequence.data], rcx

    ; copy_sequence(arr): the source keeps its values
    mov     rdi, rcx
    mov     rsi, [rbx + Sequence.data]
    mov     rcx, r12
    rep     movsq

    cmp     r12, 2
    jb      .ready          ; size(arr) <= 1: the copy is the answer

    mov     rdi, r12        ; merge buffer, O(n)
    shl     rdi, 3
    call    map_anon
    test    rax, rax
    js      .fail_unmap
    mov     r14, rax

    mov     rdi, [r13 + Sequence.data]     ; merge_help(data, buffer, 0, n-1)
    mov     rsi, r14
    xor     edx, edx
    mov     rcx, r12
    dec     rcx
    call    merge_help

    mov     rdi, r14        ; release the buffer
    mov     rsi, r12
    shl     rsi, 3
    mov     eax, 11         ; syscall munmap
    syscall
.ready:
    mov     rax, r13        ; return the sorted copy
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.fail_unmap:
    mov     rdi, r13        ; nothing is returned: release the result
    lea     rsi, [r12 * 8 + Sequence_size]
    mov     eax, 11
    syscall
.fail:
    xor     eax, eax
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax        ; return 0 if the descriptor is absent
    ret

; Merge sort helper: merge_help(data, buffer, low, high), inclusive bounds
; Steps: 1) mid = low + div(high - low, 2)  2) sort [low, mid] and [mid + 1,
;        high]  3) merge both into the buffer  4) copy the merged run back.
; Why: `left[i] <= right[j]` takes from the left on ties, which is what makes
; the merge stable; the buffer is one allocation reused by every level, so
; auxiliary memory stays O(n) instead of O(n log n).
; Input: RDI - data, RSI - buffer, RDX - low, RCX - high
; clobbers: rax, rbx (saved/restored), r12 -> buffer, r13 -> low,
;           r14 -> high, r15 -> mid
merge_help:
    cmp     rdx, rcx        ; if low >= high return
    jge     .ret

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 40         ; locals: i, j, k; rsp % 16 == 0 before calls

    mov     rbx, rdi        ; data
    mov     r12, rsi        ; buffer
    mov     r13, rdx        ; low
    mov     r14, rcx        ; high
    mov     rax, r14        ; mid = low + div(high - low, 2)
    sub     rax, r13
    shr     rax, 1
    add     rax, r13
    mov     r15, rax

    mov     rdi, rbx        ; merge_help(data, buffer, low, mid)
    mov     rsi, r12
    mov     rdx, r13
    mov     rcx, r15
    call    merge_help
    mov     rdi, rbx        ; merge_help(data, buffer, mid + 1, high)
    mov     rsi, r12
    lea     rdx, [r15 + 1]
    mov     rcx, r14
    call    merge_help

    mov     [rsp], r13      ; i = low
    lea     rax, [r15 + 1]
    mov     [rsp + 8], rax  ; j = mid + 1
    mov     [rsp + 16], r13 ; k = low
.merge_loop:
    mov     rax, [rsp]      ; while i <= mid and j <= high
    cmp     rax, r15
    jg      .drain_right
    mov     rcx, [rsp + 8]
    cmp     rcx, r14
    jg      .drain_left
    mov     rdx, [rbx + rax * 8]    ; left[i]
    mov     r8, [rbx + rcx * 8]     ; right[j]
    cmp     rdx, r8         ; if left[i] <= right[j]
    jg      .take_right
    mov     r9, [rsp + 16]  ; buffer[k] = left[i]
    mov     [r12 + r9 * 8], rdx
    inc     rax
    mov     [rsp], rax      ; i = i + 1
    inc     r9
    mov     [rsp + 16], r9  ; k = k + 1
    jmp     .merge_loop
.take_right:
    mov     r9, [rsp + 16]  ; buffer[k] = right[j]
    mov     [r12 + r9 * 8], r8
    inc     rcx
    mov     [rsp + 8], rcx  ; j = j + 1
    inc     r9
    mov     [rsp + 16], r9  ; k = k + 1
    jmp     .merge_loop
.drain_left:
    mov     rax, [rsp]      ; while i <= mid
    cmp     rax, r15
    jg      .copy_back
    mov     rdx, [rbx + rax * 8]
    mov     r9, [rsp + 16]
    mov     [r12 + r9 * 8], rdx
    inc     rax
    mov     [rsp], rax
    inc     r9
    mov     [rsp + 16], r9
    jmp     .drain_left
.drain_right:
    mov     rcx, [rsp + 8]  ; while j <= high
    cmp     rcx, r14
    jg      .copy_back
    mov     rdx, [rbx + rcx * 8]
    mov     r9, [rsp + 16]
    mov     [r12 + r9 * 8], rdx
    inc     rcx
    mov     [rsp + 8], rcx
    inc     r9
    mov     [rsp + 16], r9
    jmp     .drain_right
.copy_back:
    lea     rdi, [rbx + r13 * 8]    ; data[low..high] = buffer[low..high]
    lea     rsi, [r12 + r13 * 8]
    mov     rcx, r14
    sub     rcx, r13
    inc     rcx
    rep     movsq

    add     rsp, 40
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
.ret:
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

%include "efficient_sort.inc"

section .text

; Hoare quick sort with middle-index pivot; recurses on the smaller partition
; and iterates on the larger one to keep stack depth O(log n).

; Quick sort function
; Input: RDI - pointer to the Sequence descriptor
; Output: RAX - same pointer as RDI, data sorted ascending in place.
;         RAX - 0 if the descriptor is absent (failure indicator).
; clobbers: rax, rbx (saved/restored), r12 -> data, r13 -> size(arr) - 1
global quick_sort
quick_sort:
    test    rdi, rdi        ; if arr is absent return absent
    jz      .absent
    cmp     qword [rdi + Sequence.length], 1
    jbe     .identity       ; if size(arr) <= 1 return arr

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     rbx, rdi        ; arr
    mov     r12, [rdi + Sequence.data]
    mov     r13, [rdi + Sequence.length]
    dec     r13             ; high = size(arr) - 1
    mov     rdi, r12        ; quick_sort_help(arr, 0, high)
    xor     esi, esi
    mov     rdx, r13
    call    quick_help

    mov     rax, rbx        ; return arr
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.identity:
    mov     rax, rdi        ; 0 or 1 element: already ordered
    ret
.absent:
    xor     eax, eax        ; return 0 if the descriptor is absent
    ret

; Quick sort helper: quick_sort_help(data, low, high), inclusive bounds
; Input: RDI - data, RSI - low, RDX - high
; The smaller side is recursed and the larger one is iterated, so the stack
; stays O(log n) as the pseudocode requires.
; clobbers: rax, rbx (saved/restored), r12 -> low, r13 -> high, r14 -> p
quick_help:
    cmp     rsi, rdx        ; while low < high
    jge     .ret

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     rbx, rdi        ; data
    mov     r12, rsi        ; low
    mov     r13, rdx        ; high
.loop:
    cmp     r12, r13
    jge     .finish         ; while low < high
    mov     rdi, rbx
    mov     rsi, r12
    mov     rdx, r13
    call    partition       ; p = partition(arr, low, high)
    mov     r14, rax

    mov     rax, r14        ; p - low
    sub     rax, r12
    mov     rcx, r13        ; high - p - 1
    sub     rcx, r14
    dec     rcx
    cmp     rax, rcx        ; if p - low < high - p - 1
    jge     .right_smaller
    mov     rdi, rbx        ; quick_sort_help(arr, low, p)
    mov     rsi, r12
    mov     rdx, r14
    call    quick_help
    lea     r12, [r14 + 1]  ; low = p + 1
    jmp     .loop
.right_smaller:
    mov     rdi, rbx        ; quick_sort_help(arr, p + 1, high)
    lea     rsi, [r14 + 1]
    mov     rdx, r13
    call    quick_help
    mov     r13, r14        ; high = p
    jmp     .loop
.finish:
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
.ret:
    ret

; Hoare partition around the middle value
; Input: RDI - data, RSI - low, RDX - high
; Output: RAX - boundary p with low <= p < high (not the pivot's final place)
; clobbers: rax, rbx (saved/restored), r12 -> i, r13 -> j, r14 -> pivot
partition:
    push    rbx
    push    r12
    push    r13
    push    r14
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     rbx, rdi        ; data
    mov     r12, rsi        ; i = low
    mov     r13, rdx        ; j = high
    mov     rax, rdx        ; pivot = arr[low + div(high - low, 2)]
    sub     rax, rsi
    sar     rax, 1
    add     rax, rsi
    mov     r14, [rbx + rax * 8]
.scan_i:
    cmp     r12, r13        ; while i < high and arr[i] < pivot: i = i + 1
    jge     .scan_i_done
    mov     rax, [rbx + r12 * 8]
    cmp     rax, r14
    jge     .scan_i_done
    inc     r12
    jmp     .scan_i
.scan_i_done:
.scan_j:
    cmp     r13, r12        ; while j > low and arr[j] > pivot: j = j - 1
    jle     .scan_j_done
    mov     rax, [rbx + r13 * 8]
    cmp     rax, r14
    jle     .scan_j_done
    dec     r13
    jmp     .scan_j
.scan_j_done:
    cmp     r12, r13        ; if i >= j return j
    jge     .split
    mov     rax, [rbx + r12 * 8]    ; swap(arr, i, j)
    mov     rcx, [rbx + r13 * 8]
    mov     [rbx + r12 * 8], rcx
    mov     [rbx + r13 * 8], rax
    inc     r12             ; i = i + 1
    dec     r13             ; j = j - 1
    jmp     .scan_i
.split:
    mov     rax, r13
    add     rsp, 8
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

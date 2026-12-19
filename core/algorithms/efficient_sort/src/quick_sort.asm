%include "efficient_sort.inc"

section .text

; Hoare quick sort with middle-index pivot; recurses on the smaller partition
; and iterates on the larger one to keep stack depth O(log n).

; Quick sort function
; Steps: 1) absent -> ABSENT  2) size <= 1 -> return arr as it is
;        3) save the callee-saved registers used below  4) quick_help(arr, 0,
;        size - 1)  5) return the same descriptor (in place).
; Why: `sub rsp, 8` after the four pushes keeps rsp 16-byte aligned, as the ABI
; requires at every call site.
; Input: RDI - pointer to the Sequence descriptor
; Output: RAX - same pointer as RDI, data sorted ascending in place.
;         RAX - 0 if the descriptor is absent (failure indicator).
global quick_sort
quick_sort:
    test    rdi, rdi        ; <rdi = arr> absent?
    jz      .absent
    cmp     qword [rdi + Sequence.length], 1
    jbe     .identity       ; <size(arr) <= 1>: already ordered

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     rbx, rdi                        ; <rbx <- rdi (arr)> kept across calls
    mov     r12, [rdi + Sequence.data]      ; <r12 <- arr.data (base of the cells)>
    mov     r13, [rdi + Sequence.length]    ; <r13 <- arr.length (size(arr))>
    dec     r13                             ; <r13 = high = size(arr) - 1>
    mov     rdi, r12                        ; <rdi <- r12 (data)>
    xor     esi, esi                        ; <esi <- 0 (low)>
    mov     rdx, r13                        ; <rdx <- r13 (high)>
    call    quick_help                      ; <rax <- unused>

    mov     rax, rbx                        ; <rax <- rbx (arr)> return value
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.identity:
    mov     rax, rdi        ; <rax <- rdi (arr)>, already ordered
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

; Quick sort helper: quick_sort_help(data, low, high), inclusive bounds
; Steps: while low < high -> 1) partition the range and get the boundary p
;        2) recurse on the smaller side  3) keep the larger side in the loop.
; Why: the smaller-partition rule bounds the stack to O(log n) even when the
; partition is unbalanced, because only the small side is pushed as a frame.
; Input: RDI - data, RSI - low, RDX - high
quick_help:
    cmp     rsi, rdx        ; <rsi = low, rdx = high> while low < high
    jge     .ret

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     rbx, rdi        ; <rbx <- rdi (data)>
    mov     r12, rsi        ; <r12 <- rsi (low)>
    mov     r13, rdx        ; <r13 <- rdx (high)>
.loop:
    cmp     r12, r13
    jge     .finish         ; while low < high
    mov     rdi, rbx        ; <rdi <- rbx (data)>
    mov     rsi, r12        ; <rsi <- r12 (low)>
    mov     rdx, r13        ; <rdx <- r13 (high)>
    call    partition       ; p = partition(arr, low, high)
    mov     r14, rax        ; <r14 <- rax (p)> boundary kept for the split

    mov     rax, r14        ; <rax <- r14 (p)> then p - low = left side size
    sub     rax, r12
    mov     rcx, r13        ; <rcx <- r13 (high)> then high - p - 1 = right size
    sub     rcx, r14
    dec     rcx
    cmp     rax, rcx        ; if p - low < high - p - 1 the left side is smaller
    jge     .right_smaller
    mov     rdi, rbx        ; <rdi <- rbx (data)>
    mov     rsi, r12        ; <rsi <- r12 (low)>
    mov     rdx, r14        ; <rdx <- r14 (p)> recurse on the left side
    call    quick_help
    lea     r12, [r14 + 1]  ; <r12 <- p + 1 (low)> the larger side loops
    jmp     .loop
.right_smaller:
    mov     rdi, rbx        ; <rdi <- rbx (data)>
    lea     rsi, [r14 + 1]  ; <rsi <- p + 1> recurse on the right side
    mov     rdx, r13        ; <rdx <- r13 (high)>
    call    quick_help
    mov     r13, r14        ; <r13 <- r14 (p) = high> the larger side loops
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
; Steps: 1) pivot = arr[low + div(high - low, 2)]  2) advance i while
;        arr[i] < pivot  3) retreat j while arr[j] > pivot  4) while i < j swap
;        and advance both  5) return j as the boundary.
; Why: the `i < high` and `j > low` guards stop each scan at the pivot's own
; slot, so neither scan can run past the range; `sar` divides by two keeping
; the sign of a possibly negative difference.
; Input: RDI - data, RSI - low, RDX - high
; Output: RAX - boundary p with low <= p < high (not the pivot's final place)
partition:
    push    rbx
    push    r12
    push    r13
    push    r14
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     rbx, rdi        ; <rbx <- rdi (data)>
    mov     r12, rsi        ; <r12 <- rsi (i = low)>
    mov     r13, rdx        ; <r13 <- rdx (j = high)>
    mov     rax, rdx        ; <rax <- rdx (high)>
    sub     rax, rsi        ; <rax = high - low>
    sar     rax, 1          ; <rax = div(high - low, 2)>, signed shift
    add     rax, rsi        ; <rax = low + div(high - low, 2)> middle index
    mov     r14, [rbx + rax * 8]    ; <r14 <- arr[rax] (pivot)> from the middle
.scan_i:
    cmp     r12, r13        ; <r12 = i, r13 = j> while i < high and arr[i] < pivot
    jge     .scan_i_done
    mov     rax, [rbx + r12 * 8]    ; <rax <- arr[i]>
    cmp     rax, r14        ; arr[i] against the pivot
    jge     .scan_i_done
    inc     r12             ; <r12 = i + 1>
    jmp     .scan_i
.scan_i_done:
.scan_j:
    cmp     r13, r12        ; while j > low and arr[j] > pivot
    jle     .scan_j_done
    mov     rax, [rbx + r13 * 8]    ; <rax <- arr[j]>
    cmp     rax, r14        ; arr[j] against the pivot
    jle     .scan_j_done
    dec     r13             ; <r13 = j - 1>
    jmp     .scan_j
.scan_j_done:
    cmp     r12, r13        ; if i >= j return j
    jge     .split
    mov     rax, [rbx + r12 * 8]    ; <rax <- arr[i]> swap temporary
    mov     rcx, [rbx + r13 * 8]    ; <rcx <- arr[j]>
    mov     [rbx + r12 * 8], rcx    ; <arr[i] <- rcx>
    mov     [rbx + r13 * 8], rax    ; <arr[j] <- rax>
    inc     r12             ; <r12 = i + 1>
    dec     r13             ; <r13 = j - 1>
    jmp     .scan_i
.split:
    mov     rax, r13        ; <rax <- r13 (j)> boundary = return value
    add     rsp, 8
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

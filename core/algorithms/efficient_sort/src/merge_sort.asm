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
global merge_sort
merge_sort:
    test    rdi, rdi        ; <rdi = arr> absent?
    jz      .absent

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     rbx, rdi        ; <rbx <- rdi (arr)>
    mov     r12, [rdi + Sequence.length]    ; <r12 <- arr.length (size)>

    lea     rdi, [r12 * 8 + Sequence_size]  ; <rdi <- descriptor + n * 8>
    call    map_anon        ; <rax <- mapped address, or -errno>
    test    rax, rax
    js      .fail           ; negative: the mapping failed
    mov     r13, rax        ; <r13 <- rax (result)>
    mov     [r13 + Sequence.length], r12    ; <result.length <- r12 (size)>
    lea     rcx, [r13 + Sequence_size]      ; <rcx <- result.data (cells)>
    mov     [r13 + Sequence.data], rcx      ; <result.data <- rcx>

    ; copy_sequence(arr): the source keeps its values
    mov     rdi, rcx                        ; <rdi <- rcx (result data)> dest
    mov     rsi, [rbx + Sequence.data]      ; <rsi <- arr.data>         source
    mov     rcx, r12                        ; <rcx <- r12 (size)>       count
    rep     movsq

    cmp     r12, 2
    jb      .ready          ; size(arr) <= 1: the copy is the answer

    mov     rdi, r12        ; <rdi <- r12 (size)>
    shl     rdi, 3          ; <rdi = size * 8> buffer bytes
    call    map_anon        ; <rax <- mapped address, or -errno>
    test    rax, rax
    js      .fail_unmap
    mov     r14, rax        ; <r14 <- rax (buffer)>

    mov     rdi, [r13 + Sequence.data]      ; <rdi <- result.data>
    mov     rsi, r14                        ; <rsi <- r14 (buffer)>
    xor     edx, edx                        ; <edx <- 0 (low)>
    mov     rcx, r12                        ; <rcx <- r12 (size)>
    dec     rcx                             ; <rcx = high = size - 1>
    call    merge_help

    mov     rdi, r14        ; <rdi <- r14 (buffer)> munmap address
    mov     rsi, r12        ; <rsi <- r12 (size)>
    shl     rsi, 3          ; <rsi = size * 8> munmap length
    mov     eax, 11         ; <eax <- 11> syscall munmap
    syscall
.ready:
    mov     rax, r13        ; <rax <- r13 (result)> return value
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.fail_unmap:
    mov     rdi, r13        ; <rdi <- r13 (result)> release the partial result
    lea     rsi, [r12 * 8 + Sequence_size]  ; <rsi <- descriptor + n * 8>
    mov     eax, 11
    syscall
.fail:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

; Merge sort helper: merge_help(data, buffer, low, high), inclusive bounds
; Steps: 1) mid = low + div(high - low, 2)  2) sort [low, mid] and [mid + 1,
;        high]  3) merge both into the buffer  4) copy the merged run back.
; Why: `left[i] <= right[j]` takes from the left on ties, which is what makes
; the merge stable; the buffer is one allocation reused by every level, so
; auxiliary memory stays O(n) instead of O(n log n).
; Input: RDI - data, RSI - buffer, RDX - low, RCX - high
merge_help:
    cmp     rdx, rcx        ; <rdx = low, rcx = high> if low >= high return
    jge     .ret

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 40         ; locals: i, j, k; rsp % 16 == 0 before calls

    mov     rbx, rdi        ; <rbx <- rdi (data)>
    mov     r12, rsi        ; <r12 <- rsi (buffer)>
    mov     r13, rdx        ; <r13 <- rdx (low)>
    mov     r14, rcx        ; <r14 <- rcx (high)>
    mov     rax, r14        ; <rax <- r14 (high)>
    sub     rax, r13        ; <rax = high - low>
    shr     rax, 1          ; <rax = div(high - low, 2)>
    add     rax, r13        ; <rax = low + div(...)> middle index
    mov     r15, rax        ; <r15 <- rax (mid)>

    mov     rdi, rbx        ; <rdi <- rbx (data)>
    mov     rsi, r12        ; <rsi <- r12 (buffer)>
    mov     rdx, r13        ; <rdx <- r13 (low)>
    mov     rcx, r15        ; <rcx <- r15 (mid)>
    call    merge_help
    mov     rdi, rbx        ; <rdi <- rbx (data)>
    mov     rsi, r12        ; <rsi <- r12 (buffer)>
    lea     rdx, [r15 + 1]  ; <rdx <- mid + 1>
    mov     rcx, r14        ; <rcx <- r14 (high)>
    call    merge_help

    mov     [rsp], r13      ; <[rsp] = i <- r13 (low)>
    lea     rax, [r15 + 1]  ; <rax <- mid + 1>
    mov     [rsp + 8], rax  ; <[rsp + 8] = j <- rax (mid + 1)>
    mov     [rsp + 16], r13 ; <[rsp + 16] = k <- r13 (low)>
.merge_loop:
    mov     rax, [rsp]      ; <rax <- i> while i <= mid and j <= high
    cmp     rax, r15
    jg      .drain_right
    mov     rcx, [rsp + 8]  ; <rcx <- j>
    cmp     rcx, r14
    jg      .drain_left
    mov     rdx, [rbx + rax * 8]    ; <rdx <- arr[i]> (left cell)
    mov     r8, [rbx + rcx * 8]     ; <r8 <- arr[j]> (right cell)
    cmp     rdx, r8         ; if left <= right take the left (stable)
    jg      .take_right
    mov     r9, [rsp + 16]  ; <r9 <- k>
    mov     [r12 + r9 * 8], rdx     ; <buffer[k] <- rdx (left)>
    inc     rax             ; <rax = i + 1>
    mov     [rsp], rax      ; <i <- rax>
    inc     r9              ; <r9 = k + 1>
    mov     [rsp + 16], r9  ; <k <- r9>
    jmp     .merge_loop
.take_right:
    mov     r9, [rsp + 16]  ; <r9 <- k>
    mov     [r12 + r9 * 8], r8      ; <buffer[k] <- r8 (right)>
    inc     rcx             ; <rcx = j + 1>
    mov     [rsp + 8], rcx  ; <j <- rcx>
    inc     r9              ; <r9 = k + 1>
    mov     [rsp + 16], r9  ; <k <- r9>
    jmp     .merge_loop
.drain_left:
    mov     rax, [rsp]      ; <rax <- i> while i <= mid
    cmp     rax, r15
    jg      .copy_back
    mov     rdx, [rbx + rax * 8]    ; <rdx <- arr[i]>
    mov     r9, [rsp + 16]  ; <r9 <- k>
    mov     [r12 + r9 * 8], rdx     ; <buffer[k] <- rdx>
    inc     rax             ; <rax = i + 1>
    mov     [rsp], rax      ; <i <- rax>
    inc     r9              ; <r9 = k + 1>
    mov     [rsp + 16], r9  ; <k <- r9>
    jmp     .drain_left
.drain_right:
    mov     rcx, [rsp + 8]  ; <rcx <- j> while j <= high
    cmp     rcx, r14
    jg      .copy_back
    mov     rdx, [rbx + rcx * 8]    ; <rdx <- arr[j]>
    mov     r9, [rsp + 16]  ; <r9 <- k>
    mov     [r12 + r9 * 8], rdx     ; <buffer[k] <- rdx>
    inc     rcx             ; <rcx = j + 1>
    mov     [rsp + 8], rcx  ; <j <- rcx>
    inc     r9              ; <r9 = k + 1>
    mov     [rsp + 16], r9  ; <k <- r9>
    jmp     .drain_right
.copy_back:
    lea     rdi, [rbx + r13 * 8]    ; <rdi <- data + low>   destination
    lea     rsi, [r12 + r13 * 8]    ; <rsi <- buffer + low> source
    mov     rcx, r14        ; <rcx <- r14 (high)>
    sub     rcx, r13        ; <rcx = high - low>
    inc     rcx             ; <rcx = high - low + 1> count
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

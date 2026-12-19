%include "efficient_sort.inc"

section .text

; Flat max-heap sort: nodes are sequence elements, so each access is O(1)
; with no linked-node allocation.

; Sift-down step of the flat max-heap
; Steps: 1) absent or invalid bounds -> ABSENT without touching anything
;        2) while root has children: pick the largest of root, left, right
;        3) if root is still the largest, stop  4) swap root with that child
;        and descend into it.
; Why: `shr r9, 1` is div(n, 2) and marks the first leaf index, so the loop
; stops before reading a child past the active range; the pushes come in an
; even count, which keeps rsp 16-byte aligned without a padding slot.
; Input: RDI - pointer to the Sequence descriptor
;        RSI - heap prefix length n
;        RDX - node to repair
; Output: RAX - same pointer as RDI, heap property restored on [0, n).
;         RAX - 0 for an absent descriptor or invalid bounds, without mutation.
global sift_down
sift_down:
    test    rdi, rdi        ; <rdi = descriptor> invalid public calls return absent
    jz      .absent
    cmp     rsi, [rdi + Sequence.length]
    ja      .absent         ; <rsi = n> n <= size(arr)?
    cmp     rdx, rsi
    jae     .absent         ; <rdx = root> root < n?

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    mov     r14, rdi        ; <r14 <- rdi (descriptor)> returned unchanged
    mov     rbx, [rdi + Sequence.data]      ; <rbx <- arr.data (cells)>
    mov     r12, rdx        ; <r12 <- rdx (root)>
    mov     r13, rsi        ; <r13 <- rsi (n)>
    mov     r9, r13         ; <r9 <- r13 (n)>
    shr     r9, 1           ; <r9 = div(n, 2)> first leaf index
.loop:
    cmp     r12, r9         ; <r12 = root, r9 = div(n, 2)> while root < div(n, 2)
    jae     .done
    mov     r8, r12         ; <r8 <- r12 (largest = root)>
    lea     rax, [r12 + r12 + 1]    ; <rax = 2 * root + 1> left child index
    mov     rcx, [rbx + rax * 8]    ; <rcx <- arr[left]>
    mov     rdx, [rbx + r8 * 8]     ; <rdx <- arr[largest]>
    cmp     rcx, rdx        ; if arr[left] > arr[largest] then largest = left
    jle     .right
    mov     r8, rax         ; <r8 <- rax (largest = left)>
.right:
    lea     rcx, [rax + 1]  ; <rcx = left + 1> right child index
    cmp     rcx, r13        ; <r13 = n> right child inside the active range?
    jae     .compare
    mov     rdx, [rbx + rcx * 8]    ; <rdx <- arr[left + 1]>
    mov     r10, [rbx + r8 * 8]     ; <r10 <- arr[largest]>
    cmp     rdx, r10        ; if arr[left + 1] > arr[largest] then largest = left + 1
    jle     .compare
    mov     r8, rcx         ; <r8 <- rcx (largest = left + 1)>
.compare:
    cmp     r8, r12         ; if largest == root, stop
    je      .done
    mov     rax, [rbx + r12 * 8]    ; <rax <- arr[root]> swap temporary
    mov     rcx, [rbx + r8 * 8]     ; <rcx <- arr[largest]>
    mov     [rbx + r12 * 8], rcx    ; <arr[root] <- rcx>
    mov     [rbx + r8 * 8], rax     ; <arr[largest] <- rax>
    mov     r12, r8         ; <r12 <- r8 (root = largest)> descend
    jmp     .loop
.done:
    mov     rax, r14        ; <rax <- r14 (descriptor)> return value
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

; Heap construction step: for i = div(n, 2) - 1 downto 0: sift_down(arr, n, i)
; Why: starting at the last parent and moving up means every subtree is
; already a heap when its root is sifted, so the whole build costs O(n).
; Input: RDI - pointer to the Sequence descriptor
; Output: RAX - same pointer as RDI, max-heap built in place.
;         RAX - 0 for an absent descriptor; length <= 1 is a no-op.
global heap_build
heap_build:
    test    rdi, rdi        ; <rdi = descriptor> absent?
    jz      .absent
    cmp     qword [rdi + Sequence.length], 1
    jbe     .identity       ; <size(arr) <= 1>: already a heap

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    mov     rbx, rdi        ; <rbx <- rdi (descriptor)>
    mov     r12, [rdi + Sequence.length]    ; <r12 <- arr.length (n)>
    shr     r12, 1          ; <r12 = div(n, 2)> first non-leaf, decremented below
.loop:
    dec     r12             ; <r12 = i - 1>
    mov     rdi, rbx        ; <rdi <- rbx (descriptor)>
    mov     rsi, [rbx + Sequence.length]    ; <rsi <- arr.length (n)>
    mov     rdx, r12        ; <rdx <- r12 (i)>
    call    sift_down       ; sift_down(arr, n, i)
    test    r12, r12        ; while i > 0
    jnz     .loop
    mov     rax, rbx        ; <rax <- rbx (descriptor)> return value
    pop     r12
    pop     rbx
    pop     rbp
    ret
.identity:
    mov     rax, rdi        ; <rax <- rdi (descriptor)>, already a heap
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

; Heap sort function
; Steps: 1) heap_build(arr)  2) for i = n - 1 downto 1: swap the root (the
;        maximum) with arr[i]  3) sift_down(arr, i, 0) over the shrunk heap
;        4) return the same descriptor.
; Why: after step 2 the suffix [i, n) is sorted and out of the heap, so each
; sift works on a shorter prefix and the whole sort stays in place.
; Input: RDI - pointer to the Sequence descriptor
; Output: RAX - same pointer as RDI, data sorted ascending in place.
;         RAX - 0 if the descriptor is absent (failure indicator).
global heap_sort
heap_sort:
    test    rdi, rdi        ; <rdi = descriptor> absent?
    jz      .absent
    cmp     qword [rdi + Sequence.length], 1
    jbe     .identity       ; <size(arr) <= 1>: already ordered

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    mov     rbx, rdi        ; <rbx <- rdi (descriptor)>
    call    heap_build      ; <rax <- descriptor> construction loop of the pseudocode
    mov     r12, [rbx + Sequence.length]    ; <r12 <- arr.length (n)>
    dec     r12             ; <r12 = i = n - 1>
.extract:
    test    r12, r12        ; while i > 0
    jz      .finish
    mov     rax, [rbx + Sequence.data]      ; <rax <- arr.data> pointer to the cells
    mov     rcx, [rax]                      ; <rcx <- arr[0]> root value
    mov     rdx, [rax + r12 * 8]            ; <rdx <- arr[i]>
    mov     [rax], rdx                      ; <arr[0] <- rdx>
    mov     [rax + r12 * 8], rcx            ; <arr[i] <- rcx>
    mov     rdi, rbx        ; <rdi <- rbx (descriptor)>
    mov     rsi, r12        ; <rsi <- r12 (i)>
    xor     edx, edx        ; <edx <- 0 (root)>
    call    sift_down       ; sift_down(arr, i, 0)
    dec     r12             ; <r12 = i - 1>
    jmp     .extract
.finish:
    mov     rax, rbx        ; <rax <- rbx (descriptor)> return value
    pop     r12
    pop     rbx
    pop     rbp
    ret
.identity:
    mov     rax, rdi        ; <rax <- rdi (descriptor)>, already ordered
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

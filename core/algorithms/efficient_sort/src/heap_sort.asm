%include "efficient_sort.inc"

section .text

; Flat max-heap sort: nodes are sequence elements, so each access is O(1)
; with no linked-node allocation.

; Sift-down step of the flat max-heap
; Input: RDI - pointer to the Sequence descriptor
;        RSI - heap prefix length n
;        RDX - node to repair
; Output: RAX - same pointer as RDI, heap property restored on [0, n).
;         RAX - 0 for an absent descriptor or invalid bounds, without mutation.
; clobbers: rax, rbx (saved/restored), r12 -> root, r13 -> n, r14 -> descriptor
global sift_down
sift_down:
    test    rdi, rdi        ; invalid public calls return absent
    jz      .absent
    cmp     rsi, [rdi + Sequence.length]
    ja      .absent         ; n <= size(arr)
    cmp     rdx, rsi
    jae     .absent         ; root < n

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    mov     r14, rdi        ; descriptor
    mov     rbx, [rdi + Sequence.data]
    mov     r12, rdx        ; root
    mov     r13, rsi        ; n
    mov     r9, r13
    shr     r9, 1           ; div(n, 2)
.loop:
    cmp     r12, r9         ; while root < div(n, 2)
    jae     .done
    mov     r8, r12         ; largest = root
    lea     rax, [r12 + r12 + 1]    ; left = 2 * root + 1
    mov     rcx, [rbx + rax * 8]
    mov     rdx, [rbx + r8 * 8]
    cmp     rcx, rdx        ; if arr[left] > arr[largest] largest = left
    jle     .right
    mov     r8, rax
.right:
    lea     rcx, [rax + 1]  ; left < n - 1 and arr[left + 1] > arr[largest]
    cmp     rcx, r13
    jae     .compare
    mov     rdx, [rbx + rcx * 8]
    mov     r10, [rbx + r8 * 8]
    cmp     rdx, r10
    jle     .compare
    mov     r8, rcx         ; largest = left + 1
.compare:
    cmp     r8, r12         ; if largest == root return
    je      .done
    mov     rax, [rbx + r12 * 8]    ; swap(arr, root, largest)
    mov     rcx, [rbx + r8 * 8]
    mov     [rbx + r12 * 8], rcx
    mov     [rbx + r8 * 8], rax
    mov     r12, r8         ; root = largest
    jmp     .loop
.done:
    mov     rax, r14
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax
    ret

; Heap construction step: for i = div(n, 2) - 1 downto 0: sift_down(arr, n, i)
; Input: RDI - pointer to the Sequence descriptor
; Output: RAX - same pointer as RDI, max-heap built in place.
;         RAX - 0 for an absent descriptor; length <= 1 is a no-op.
; clobbers: rax, rbx (saved/restored), r12 -> i
global heap_build
heap_build:
    test    rdi, rdi
    jz      .absent
    cmp     qword [rdi + Sequence.length], 1
    jbe     .identity       ; n <= 1: already a heap

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    mov     rbx, rdi
    mov     r12, [rdi + Sequence.length]
    shr     r12, 1          ; i = div(n, 2)
.loop:
    dec     r12             ; i = i - 1
    mov     rdi, rbx
    mov     rsi, [rbx + Sequence.length]
    mov     rdx, r12
    call    sift_down       ; sift_down(arr, n, i)
    test    r12, r12        ; while i > 0
    jnz     .loop
    mov     rax, rbx
    pop     r12
    pop     rbx
    pop     rbp
    ret
.identity:
    mov     rax, rdi
    ret
.absent:
    xor     eax, eax
    ret

; Heap sort function
; Input: RDI - pointer to the Sequence descriptor
; Output: RAX - same pointer as RDI, data sorted ascending in place.
;         RAX - 0 if the descriptor is absent (failure indicator).
; clobbers: rax, rbx (saved/restored), r12 -> i
global heap_sort
heap_sort:
    test    rdi, rdi
    jz      .absent
    cmp     qword [rdi + Sequence.length], 1
    jbe     .identity

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    mov     rbx, rdi
    call    heap_build      ; the construction loop of the pseudocode
    mov     r12, [rbx + Sequence.length]
    dec     r12             ; i = n - 1
.extract:
    test    r12, r12        ; while i > 0
    jz      .finish
    mov     rax, [rbx + Sequence.data]      ; swap(arr, 0, i)
    mov     rcx, [rax]
    mov     rdx, [rax + r12 * 8]
    mov     [rax], rdx
    mov     [rax + r12 * 8], rcx
    mov     rdi, rbx
    mov     rsi, r12
    xor     edx, edx
    call    sift_down       ; sift_down(arr, i, 0)
    dec     r12             ; i = i - 1
    jmp     .extract
.finish:
    mov     rax, rbx
    pop     r12
    pop     rbx
    pop     rbp
    ret
.identity:
    mov     rax, rdi
    ret
.absent:
    xor     eax, eax
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

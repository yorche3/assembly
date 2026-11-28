section .text

; Anonymous mapping used for the sequences and the tree nodes of the module.
; Input: RDI - bytes to map (the kernel rounds the length up to a page)
; Output: RAX - mapped address, or a negative errno
; clobbers: rax, rcx, rdx, rsi, rdi, r8, r9, r10, r11
global map_anon
map_anon:
    mov     rsi, rdi    ; length
    xor     edi, edi    ; addr = NIL
    mov     rdx, 3      ; PROT_READ | PROT_WRITE
    mov     r10, 0x22   ; MAP_PRIVATE | MAP_ANONYMOUS
    mov     r8, -1      ; fd = -1
    xor     r9d, r9d    ; offset = 0
    mov     eax, 9      ; syscall mmap
    syscall
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

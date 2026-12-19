section .text

; Anonymous mapping used for the sequences and the tree nodes of the module.
; Steps: fill the six argument registers of mmap (syscall 9) and issue it.
; Why: a negative return is an errno, not an address, so every caller tests
; the sign of rax (`js`) before using it; the kernel rounds the length up to a
; page, which is why the callers unmap with their own computed length.
; Input: RDI - bytes to map (the kernel rounds the length up to a page)
; Output: RAX - mapped address, or a negative errno
global map_anon
map_anon:
    mov     rsi, rdi        ; <rsi <- rdi (length)>
    xor     edi, edi        ; <rdi <- 0 (addr = NIL)>
    mov     rdx, 3          ; <rdx <- 3> PROT_READ | PROT_WRITE
    mov     r10, 0x22       ; <r10 <- 0x22> MAP_PRIVATE | MAP_ANONYMOUS
    mov     r8, -1          ; <r8 <- -1 (fd)> anonymous mapping
    xor     r9d, r9d        ; <r9 <- 0 (offset)>
    mov     eax, 9          ; <eax <- 9> syscall mmap
    syscall                 ; <rax <- mapped address, or -errno>
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

%include "efficient_sort.inc"

section .text

; Inspection surface of the tree: the suite reads the structure to verify the
; red-black invariants after every completed insertion, because the nodes live
; in the module and the tests are a separate program.
; NIL is the null pointer; rb_root accepts an absent descriptor, and the node
; accessors require a non-NIL node as the contract states.

; Input: RDI - pointer to the RedBlackTree descriptor (absent allowed)
; Output: RAX - root node, or 0 for NIL / absent descriptor
global rb_root
rb_root:
    xor     eax, eax
    test    rdi, rdi
    jz      .done
    mov     rax, [rdi + RedBlackTree.root]
.done:
    ret

; Input: RDI - non-NIL node
; Output: RAX - key
global rb_key
rb_key:
    mov     rax, [rdi + RedBlackNode.key]
    ret

; Input: RDI - non-NIL node
; Output: RAX - multiplicity of the key
global rb_count
rb_count:
    mov     rax, [rdi + RedBlackNode.count]
    ret

; Input: RDI - node (NIL allowed)
; Output: RAX - 1 when the node is red, 0 when it is black or NIL
global rb_is_red
rb_is_red:
    xor     eax, eax        ; is_red(NIL) is false
    test    rdi, rdi
    jz      .done
    cmp     qword [rdi + RedBlackNode.color], RED
    jne     .done
    mov     eax, 1
.done:
    ret

; Input: RDI - non-NIL node
; Output: RAX - left child, or 0 for NIL
global rb_left
rb_left:
    xor     eax, eax
    test    rdi, rdi
    jz      .done
    mov     rax, [rdi + RedBlackNode.left]
.done:
    ret

; Input: RDI - non-NIL node
; Output: RAX - right child, or 0 for NIL
global rb_right
rb_right:
    xor     eax, eax
    test    rdi, rdi
    jz      .done
    mov     rax, [rdi + RedBlackNode.right]
.done:
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

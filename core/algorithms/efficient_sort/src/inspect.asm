%include "efficient_sort.inc"

section .text

; Inspection surface of the tree (test surface, not a domain API): the suite
; reads the structure to verify the red-black invariants after every completed
; insertion, because the nodes live in the module and the tests are a separate
; program. The accessors are one `mov` each, so they carry no step comments;
; the flow notation is the one declared in efficient_sort.inc.

; Input: RDI - pointer to the RedBlackTree descriptor (absent allowed)
; Output: RAX - root node, or 0 for NIL / absent descriptor
global rb_root
rb_root:
    xor     eax, eax        ; <rax <- 0 (NIL)> absent descriptor case
    test    rdi, rdi
    jz      .done
    mov     rax, [rdi + RedBlackTree.root]  ; <rax <- tree.root>
.done:
    ret

; Input: RDI - non-NIL node
; Output: RAX - key
global rb_key
rb_key:
    mov     rax, [rdi + RedBlackNode.key]   ; <rax <- node.key>
    ret

; Input: RDI - non-NIL node
; Output: RAX - multiplicity of the key
global rb_count
rb_count:
    mov     rax, [rdi + RedBlackNode.count] ; <rax <- node.count>
    ret

; Input: RDI - node (NIL allowed)
; Output: RAX - 1 when the node is red, 0 when it is black or NIL
global rb_is_red
rb_is_red:
    xor     eax, eax        ; <rax <- 0> is_red(NIL) is false
    test    rdi, rdi
    jz      .done
    cmp     qword [rdi + RedBlackNode.color], RED
    jne     .done
    mov     eax, 1          ; <rax <- 1> the node is red
.done:
    ret

; Input: RDI - non-NIL node
; Output: RAX - left child, or 0 for NIL
global rb_left
rb_left:
    xor     eax, eax        ; <rax <- 0 (NIL)>
    test    rdi, rdi
    jz      .done
    mov     rax, [rdi + RedBlackNode.left]  ; <rax <- node.left>
.done:
    ret

; Input: RDI - non-NIL node
; Output: RAX - right child, or 0 for NIL
global rb_right
rb_right:
    xor     eax, eax        ; <rax <- 0 (NIL)>
    test    rdi, rdi
    jz      .done
    mov     rax, [rdi + RedBlackNode.right] ; <rax <- node.right>
.done:
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

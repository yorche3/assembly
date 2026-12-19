%include "efficient_sort.inc"

    extern map_anon

section .text

; Left-leaning red-black tree (LLRB) sort with per-key count.
; NIL is the null pointer (0), a conceptual black leaf: is_red(NIL) is false
; and no field of NIL is read. Each node is one mmap region, released by rb_free.
; Why the colour swaps on a rotation: the colour belongs to the incoming link,
; so the child takes the colour of the node it replaces while the node goes
; red; that keeps count travelling with its key.

; Tree initialization
; Input: RDI - pointer to the RedBlackTree descriptor
; Output: RAX - same pointer as RDI with NIL as root.
;         RAX - 0 if the storage is absent (failure indicator).
; clobbers: rax
global rb_init
rb_init:
    test    rdi, rdi        ; absent storage
    jz      .absent
    mov     qword [rdi + RedBlackTree.root], 0  ; root = NIL
    mov     rax, rdi
    ret
.absent:
    xor     eax, eax
    ret

; Node initialization: Node.init(value)
; Input: RDI - key, RSI - value
; Output: RAX - new node, or 0 when the mapping fails.
; clobbers: rax, rcx, rdx, rsi, rdi, r8, r9, r10, r11
node_init:
    push    rsi             ; keep the value across the mapping call
    mov     rdi, RedBlackNode_size
    call    map_anon
    pop     rsi
    test    rax, rax
    js      .absent
    mov     [rax + RedBlackNode.key], rsi       ; key = value
    mov     qword [rax + RedBlackNode.count], 1 ; count = 1
    mov     qword [rax + RedBlackNode.color], RED
    mov     qword [rax + RedBlackNode.left], 0  ; left = NIL
    mov     qword [rax + RedBlackNode.right], 0 ; right = NIL
    ret
.absent:
    xor     eax, eax
    ret

; LLRB left rotation: llrb_rotate_left(node)
; Input: RDI - subtree root
; Output: RAX - new subtree root
; clobbers: rax, rcx, rdx
global llrb_rotate_left
llrb_rotate_left:
    mov     rdx, [rdi + RedBlackNode.right]     ; child = node.right
    mov     rcx, [rdx + RedBlackNode.left]
    mov     [rdi + RedBlackNode.right], rcx     ; node.right = child.left
    mov     [rdx + RedBlackNode.left], rdi      ; child.left = node
    mov     rcx, [rdi + RedBlackNode.color]
    mov     [rdx + RedBlackNode.color], rcx     ; child.color = node.color
    mov     qword [rdi + RedBlackNode.color], RED
    mov     rax, rdx                            ; return child
    ret

; LLRB right rotation: llrb_rotate_right(node)
; Input: RDI - subtree root
; Output: RAX - new subtree root
; clobbers: rax, rcx, rdx
global llrb_rotate_right
llrb_rotate_right:
    mov     rdx, [rdi + RedBlackNode.left]      ; child = node.left
    mov     rcx, [rdx + RedBlackNode.right]
    mov     [rdi + RedBlackNode.left], rcx      ; node.left = child.right
    mov     [rdx + RedBlackNode.right], rdi     ; child.right = node
    mov     rcx, [rdi + RedBlackNode.color]
    mov     [rdx + RedBlackNode.color], rcx     ; child.color = node.color
    mov     qword [rdi + RedBlackNode.color], RED
    mov     rax, rdx                            ; return child
    ret

; Reference LLRB insertion: llrb_insert(node, value)
; Steps: 1) NIL -> new node with count 1  2) descend left or right by key, or
;        bump the counter of an equal key  3) on the way back repair in order:
;        rotate left if right is red and left is not, rotate right if left and
;        left-left are red, flip colours if both children are red.
; Why the order matters: one rotation can expose the next rule, so each check
; reads the node returned by the previous one. The returned root may still be
; red; rb_insert blackens it as a completed insertion.
; Input: RDI - subtree root (NIL allowed), RSI - value
; Output: RAX - new subtree root, or 0 when a node cannot be allocated.
; clobbers: rax, rbx (saved/restored), r12 -> value, r13 -> scratch
global llrb_insert
llrb_insert:
    test    rdi, rdi        ; if node == NIL return Node.init(value)
    jz      node_init

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13

    mov     rbx, rdi        ; node
    mov     r12, rsi        ; value
    cmp     r12, [rbx + RedBlackNode.key]
    jl      .go_left
    jg      .go_right
    inc     qword [rbx + RedBlackNode.count]    ; else node.count + 1
    jmp     .right_check
.go_left:
    mov     rdi, [rbx + RedBlackNode.left]
    mov     rsi, r12
    call    llrb_insert     ; node.left = llrb_insert(node.left, value)
    mov     [rbx + RedBlackNode.left], rax
    jmp     .right_check
.go_right:
    mov     rdi, [rbx + RedBlackNode.right]
    mov     rsi, r12
    call    llrb_insert     ; node.right = llrb_insert(node.right, value)
    mov     [rbx + RedBlackNode.right], rax
.right_check:
    mov     rax, [rbx + RedBlackNode.right]     ; is_red(node.right)
    test    rax, rax
    jz      .left_check
    cmp     qword [rax + RedBlackNode.color], RED
    jne     .left_check
    mov     rcx, [rbx + RedBlackNode.left]      ; and not is_red(node.left)
    test    rcx, rcx
    jz      .rotate_left
    cmp     qword [rcx + RedBlackNode.color], RED
    je      .left_check
.rotate_left:
    mov     rdi, rbx
    call    llrb_rotate_left
    mov     rbx, rax        ; node = llrb_rotate_left(node)
.left_check:
    mov     rax, [rbx + RedBlackNode.left]      ; is_red(node.left)
    test    rax, rax
    jz      .flip_check
    cmp     qword [rax + RedBlackNode.color], RED
    jne     .flip_check
    mov     rcx, [rax + RedBlackNode.left]      ; and is_red(node.left.left)
    test    rcx, rcx
    jz      .flip_check
    cmp     qword [rcx + RedBlackNode.color], RED
    jne     .flip_check
    mov     rdi, rbx
    call    llrb_rotate_right
    mov     rbx, rax        ; node = llrb_rotate_right(node)
.flip_check:
    mov     rax, [rbx + RedBlackNode.left]      ; is_red(node.left)
    test    rax, rax
    jz      .done
    cmp     qword [rax + RedBlackNode.color], RED
    jne     .done
    mov     rcx, [rbx + RedBlackNode.right]     ; and is_red(node.right)
    test    rcx, rcx
    jz      .done
    cmp     qword [rcx + RedBlackNode.color], RED
    jne     .done
    ; llrb_flip_colors(node): the colour alternates in the node and its children
    mov     rdx, [rbx + RedBlackNode.color]
    xor     rdx, 1
    mov     [rbx + RedBlackNode.color], rdx
    mov     rdx, [rax + RedBlackNode.color]
    xor     rdx, 1
    mov     [rax + RedBlackNode.color], rdx
    mov     rdx, [rcx + RedBlackNode.color]
    xor     rdx, 1
    mov     [rcx + RedBlackNode.color], rdx
.done:
    mov     rax, rbx        ; return node
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

; Completed insertion: rb_insert(tree, value)
; Steps: 1) absent storage -> ABSENT  2) llrb_insert on the root  3) paint the
;        returned root black  4) return the same descriptor.
; Why: LLRB repairs happen on the way back and leave the root red, so the
; completed insertion is the one that restores the black root.
; Input: RDI - pointer to the RedBlackTree descriptor, RSI - value
; Output: RAX - same pointer as RDI with the value inserted and the root black.
;         RAX - 0 on absent storage or allocation failure.
; clobbers: rax, rbx (saved/restored)
global rb_insert
rb_insert:
    test    rdi, rdi
    jz      .absent
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 8          ; keep rsp % 16 == 0 before the call
    mov     rbx, rdi
    mov     rdi, [rbx + RedBlackTree.root]
    call    llrb_insert
    test    rax, rax
    jz      .fail
    mov     qword [rax + RedBlackNode.color], BLACK    ; root.color = BLACK
    mov     [rbx + RedBlackTree.root], rax
    mov     rax, rbx
    add     rsp, 8
    pop     rbx
    pop     rbp
    ret
.fail:
    xor     eax, eax
    add     rsp, 8
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax
    ret

; Number of insertions held by the tree: sum of the node counts
; Input: RDI - subtree root
; Output: RAX - total count
; clobbers: rax, rbx (saved/restored), r12 -> accumulator
tree_total:
    test    rdi, rdi
    jz      .zero
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    mov     rbx, rdi
    mov     r12, [rbx + RedBlackNode.count]
    mov     rdi, [rbx + RedBlackNode.left]
    call    tree_total
    add     r12, rax
    mov     rdi, [rbx + RedBlackNode.right]
    call    tree_total
    add     r12, rax
    mov     rax, r12
    pop     r12
    pop     rbx
    pop     rbp
    ret
.zero:
    xor     eax, eax
    ret

; append_in_order(node, result): in-order emission with the multiplicity
; Steps: left subtree -> this key, count times -> right subtree.
; Why the cursor travels in rax: the output is one preallocated block, so the
; emission appends by moving a cursor and costs O(n) without concatenating.
; Input: RDI - subtree root, RSI - data pointer, RDX - cursor
; Output: RAX - cursor after the emitted keys
; clobbers: rax, rbx (saved/restored), r12 -> data, r13 -> cursor
fill_in_order:
    test    rdi, rdi        ; if node == NIL return
    jz      .same
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8          ; keep rsp % 16 == 0 before the calls
    mov     rbx, rdi
    mov     r12, rsi
    mov     r13, rdx
    mov     rdi, [rbx + RedBlackNode.left]
    mov     rsi, r12
    mov     rdx, r13
    call    fill_in_order   ; append_in_order(node.left, result)
    mov     r13, rax
    mov     rcx, [rbx + RedBlackNode.count]     ; repeat node.count times
    mov     rax, [rbx + RedBlackNode.key]
.write:
    test    rcx, rcx
    jz      .right
    mov     [r12 + r13 * 8], rax                ; append node.key
    inc     r13
    dec     rcx
    jmp     .write
.right:
    mov     rdi, [rbx + RedBlackNode.right]
    mov     rsi, r12
    mov     rdx, r13
    call    fill_in_order   ; append_in_order(node.right, result)
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.same:
    mov     rax, rdx
    ret

; In-order sequence of the tree
; Input: RDI - pointer to the RedBlackTree descriptor
; Output: RAX - new Sequence descriptor with the keys in order.
;         RAX - 0 for an absent tree or when the mapping fails.
; A present but empty tree yields a present sequence of length 0, which stays
; distinct from an absent tree.
; clobbers: rax, rbx (saved/restored), r12 -> total, r13 -> result
global rb_to_sequence
rb_to_sequence:
    test    rdi, rdi
    jz      .absent
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    mov     rbx, [rdi + RedBlackTree.root]
    mov     rdi, rbx
    call    tree_total
    mov     r12, rax
    lea     rdi, [r12 * 8 + Sequence_size]
    call    map_anon
    test    rax, rax
    js      .fail
    mov     r13, rax
    mov     [r13 + Sequence.length], r12
    lea     rcx, [r13 + Sequence_size]
    mov     [r13 + Sequence.data], rcx
    test    r12, r12
    jz      .ready
    mov     rdi, rbx
    mov     rsi, rcx
    xor     edx, edx
    call    fill_in_order
.ready:
    mov     rax, r13
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.fail:
    xor     eax, eax
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax
    ret

; Releases the nodes of a subtree, post-order
; Input: RDI - subtree root
; clobbers: rax, rdi, rsi, rcx, rdx, r8, r9, r10, r11
free_nodes:
    test    rdi, rdi
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 8          ; keep rsp % 16 == 0 before the calls
    mov     rbx, rdi
    mov     rdi, [rbx + RedBlackNode.left]
    call    free_nodes
    mov     rdi, [rbx + RedBlackNode.right]
    call    free_nodes
    mov     rdi, rbx        ; munmap(node, RedBlackNode_size)
    mov     rsi, RedBlackNode_size
    mov     eax, 11
    syscall
    add     rsp, 8
    pop     rbx
    pop     rbp
.ret:
    ret

; Tree release: rb_free(tree)
; Input: RDI - pointer to the RedBlackTree descriptor
; Output: none; the descriptor stays owned by the caller and its root is NIL.
; clobbers: rax, rdi, rsi, rcx, rdx, r8, r9, r10, r11
global rb_free
rb_free:
    test    rdi, rdi
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    mov     r12, rdi
    mov     rbx, [r12 + RedBlackTree.root]
    mov     rdi, rbx
    call    free_nodes
    mov     qword [r12 + RedBlackTree.root], 0
    pop     r12
    pop     rbx
    pop     rbp
.ret:
    ret

; Red-black tree sort: red_black_tree_sort(arr)
; Input: RDI - pointer to the Sequence descriptor, never written
; Output: RAX - new Sequence descriptor with the keys in order.
;         RAX - 0 for absent input or on allocation failure.
; clobbers: rax, rbx (saved/restored), r12 -> cursor, r13 -> size,
;           r14 -> data
global red_black_tree_sort
red_black_tree_sort:
    test    rdi, rdi
    jz      .absent
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    sub     rsp, 16         ; RedBlackTree descriptor at [rsp]

    mov     rbx, rdi
    mov     qword [rsp], 0  ; root = NIL
    mov     r13, [rbx + Sequence.length]
    mov     r14, [rbx + Sequence.data]
    xor     r12, r12
.insert_loop:
    cmp     r12, r13        ; for value in arr
    jae     .ordered
    mov     rdi, rsp
    mov     rsi, [r14 + r12 * 8]
    call    rb_insert       ; root = llrb_insert(root, value) + blacken
    test    rax, rax
    jz      .fail_free
    inc     r12
    jmp     .insert_loop
.ordered:
    mov     rdi, rsp
    call    rb_to_sequence  ; result = in-order sequence
    mov     r12, rax
    mov     rdi, rsp
    call    rb_free
    test    r12, r12
    jz      .fail
    mov     rax, r12
    add     rsp, 16
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.fail_free:
    mov     rdi, rsp
    call    rb_free
.fail:
    xor     eax, eax
    add     rsp, 16
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

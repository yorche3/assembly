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
; Steps: 1) absent storage -> ABSENT  2) root = NIL  3) return the same
;        descriptor.
; Input: RDI - pointer to the RedBlackTree descriptor
; Output: RAX - same pointer as RDI with NIL as root.
;         RAX - 0 if the storage is absent (failure indicator).
global rb_init
rb_init:
    test    rdi, rdi        ; <rdi = tree> absent storage?
    jz      .absent
    mov     qword [rdi + RedBlackTree.root], 0  ; <tree.root <- NIL>
    mov     rax, rdi        ; <rax <- rdi (tree)> return value
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

; Node initialization: Node.init(value)
; Steps: 1) keep the value across the mapping call  2) map one node
;        3) fill key, count = 1, colour red, children NIL  4) return the node.
; Why the value is pushed: `map_anon` may clobber rsi, so the key travels on the
; stack until the node exists.
; Input: RDI - key, RSI - value
; Output: RAX - new node, or 0 when the mapping fails.
node_init:
    push    rsi             ; <stack <- rsi (value)> survives the call
    mov     rdi, RedBlackNode_size  ; <rdi <- node size>
    call    map_anon        ; <rax <- node, or -errno>
    pop     rsi             ; <rsi <- stack (value)>
    test    rax, rax
    js      .absent
    mov     [rax + RedBlackNode.key], rsi       ; <node.key <- rsi>
    mov     qword [rax + RedBlackNode.count], 1 ; <node.count <- 1>
    mov     qword [rax + RedBlackNode.color], RED
    mov     qword [rax + RedBlackNode.left], 0  ; <node.left <- NIL>
    mov     qword [rax + RedBlackNode.right], 0 ; <node.right <- NIL>
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

; LLRB left rotation: llrb_rotate_left(node)
; Steps: 1) child = node.right  2) child.left becomes node.right  3) node
;        becomes child.left  4) the colour moves down with the link  5) return
;        the child as the new subtree root.
; Input: RDI - subtree root
; Output: RAX - new subtree root
global llrb_rotate_left
llrb_rotate_left:
    mov     rdx, [rdi + RedBlackNode.right]     ; <rdx <- node.right (child)>
    mov     rcx, [rdx + RedBlackNode.left]      ; <rcx <- child.left>
    mov     [rdi + RedBlackNode.right], rcx     ; <node.right <- rcx (child.left)>
    mov     [rdx + RedBlackNode.left], rdi      ; <child.left <- rdi (node)>
    mov     rcx, [rdi + RedBlackNode.color]     ; <rcx <- node.color>
    mov     [rdx + RedBlackNode.color], rcx     ; <child.color <- rcx>
    mov     qword [rdi + RedBlackNode.color], RED   ; <node.color <- RED>
    mov     rax, rdx                            ; <rax <- rdx (child)>
    ret

; LLRB right rotation: llrb_rotate_right(node)
; Steps: mirror image of the left rotation: child = node.left, child.right
;        becomes node.left, node becomes child.right, colour moves down.
; Input: RDI - subtree root
; Output: RAX - new subtree root
global llrb_rotate_right
llrb_rotate_right:
    mov     rdx, [rdi + RedBlackNode.left]      ; <rdx <- node.left (child)>
    mov     rcx, [rdx + RedBlackNode.right]     ; <rcx <- child.right>
    mov     [rdi + RedBlackNode.left], rcx      ; <node.left <- rcx (child.right)>
    mov     [rdx + RedBlackNode.right], rdi     ; <child.right <- rdi (node)>
    mov     rcx, [rdi + RedBlackNode.color]     ; <rcx <- node.color>
    mov     [rdx + RedBlackNode.color], rcx     ; <child.color <- rcx>
    mov     qword [rdi + RedBlackNode.color], RED   ; <node.color <- RED>
    mov     rax, rdx                            ; <rax <- rdx (child)>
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
global llrb_insert
llrb_insert:
    test    rdi, rdi        ; <rdi = node> NIL? then return Node.init(value)
    jz      node_init

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13

    mov     rbx, rdi        ; <rbx <- rdi (node)>
    mov     r12, rsi        ; <r12 <- rsi (value)>
    cmp     r12, [rbx + RedBlackNode.key]   ; <r12 = value> against node.key
    jl      .go_left
    jg      .go_right
    inc     qword [rbx + RedBlackNode.count]    ; <node.count <- node.count + 1>
    jmp     .right_check
.go_left:
    mov     rdi, [rbx + RedBlackNode.left]      ; <rdi <- node.left>
    mov     rsi, r12        ; <rsi <- r12 (value)>
    call    llrb_insert     ; node.left = llrb_insert(node.left, value)
    mov     [rbx + RedBlackNode.left], rax      ; <node.left <- rax (subtree)>
    jmp     .right_check
.go_right:
    mov     rdi, [rbx + RedBlackNode.right]     ; <rdi <- node.right>
    mov     rsi, r12        ; <rsi <- r12 (value)>
    call    llrb_insert     ; node.right = llrb_insert(node.right, value)
    mov     [rbx + RedBlackNode.right], rax     ; <node.right <- rax (subtree)>
.right_check:
    mov     rax, [rbx + RedBlackNode.right]     ; <rax <- node.right>
    test    rax, rax
    jz      .left_check
    cmp     qword [rax + RedBlackNode.color], RED   ; is_red(node.right)?
    jne     .left_check
    mov     rcx, [rbx + RedBlackNode.left]      ; <rcx <- node.left>
    test    rcx, rcx
    jz      .rotate_left
    cmp     qword [rcx + RedBlackNode.color], RED   ; is_red(node.left)?
    je      .left_check
.rotate_left:
    mov     rdi, rbx        ; <rdi <- rbx (node)>
    call    llrb_rotate_left
    mov     rbx, rax        ; <rbx <- rax (new subtree root)>
.left_check:
    mov     rax, [rbx + RedBlackNode.left]      ; <rax <- node.left>
    test    rax, rax
    jz      .flip_check
    cmp     qword [rax + RedBlackNode.color], RED   ; is_red(node.left)?
    jne     .flip_check
    mov     rcx, [rax + RedBlackNode.left]      ; <rcx <- node.left.left>
    test    rcx, rcx
    jz      .flip_check
    cmp     qword [rcx + RedBlackNode.color], RED   ; is_red(node.left.left)?
    jne     .flip_check
    mov     rdi, rbx        ; <rdi <- rbx (node)>
    call    llrb_rotate_right
    mov     rbx, rax        ; <rbx <- rax (new subtree root)>
.flip_check:
    mov     rax, [rbx + RedBlackNode.left]      ; <rax <- node.left>
    test    rax, rax
    jz      .done
    cmp     qword [rax + RedBlackNode.color], RED   ; is_red(node.left)?
    jne     .done
    mov     rcx, [rbx + RedBlackNode.right]     ; <rcx <- node.right>
    test    rcx, rcx
    jz      .done
    cmp     qword [rcx + RedBlackNode.color], RED   ; is_red(node.right)?
    jne     .done
    ; llrb_flip_colors(node): the colour alternates in the node and its children
    mov     rdx, [rbx + RedBlackNode.color]     ; <rdx <- node.color>
    xor     rdx, 1                              ; <rdx = colour ^ 1>
    mov     [rbx + RedBlackNode.color], rdx     ; <node.color <- rdx>
    mov     rdx, [rax + RedBlackNode.color]     ; <rdx <- node.left.color>
    xor     rdx, 1
    mov     [rax + RedBlackNode.color], rdx     ; <node.left.color <- rdx>
    mov     rdx, [rcx + RedBlackNode.color]     ; <rdx <- node.right.color>
    xor     rdx, 1
    mov     [rcx + RedBlackNode.color], rdx     ; <node.right.color <- rdx>
.done:
    mov     rax, rbx        ; <rax <- rbx (node)> return value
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
global rb_insert
rb_insert:
    test    rdi, rdi        ; <rdi = tree> absent?
    jz      .absent
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 8          ; keep rsp % 16 == 0 before the call
    mov     rbx, rdi        ; <rbx <- rdi (tree)>
    mov     rdi, [rbx + RedBlackTree.root]  ; <rdi <- tree.root>
    call    llrb_insert     ; <rax <- new root>
    test    rax, rax
    jz      .fail
    mov     qword [rax + RedBlackNode.color], BLACK    ; <root.color <- BLACK>
    mov     [rbx + RedBlackTree.root], rax  ; <tree.root <- rax (new root)>
    mov     rax, rbx        ; <rax <- rbx (tree)> return value
    add     rsp, 8
    pop     rbx
    pop     rbp
    ret
.fail:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    add     rsp, 8
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

; Number of insertions held by the tree: sum of the node counts
; Steps: 1) NIL -> 0  2) accumulate this node's count  3) add the left
;        subtree  4) add the right subtree.
; Input: RDI - subtree root
; Output: RAX - total count
tree_total:
    test    rdi, rdi        ; <rdi = node> NIL?
    jz      .zero
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    mov     rbx, rdi        ; <rbx <- rdi (node)>
    mov     r12, [rbx + RedBlackNode.count]     ; <r12 <- node.count>
    mov     rdi, [rbx + RedBlackNode.left]      ; <rdi <- node.left>
    call    tree_total      ; <rax <- left total>
    add     r12, rax        ; <r12 = r12 + rax (left total)>
    mov     rdi, [rbx + RedBlackNode.right]     ; <rdi <- node.right>
    call    tree_total      ; <rax <- right total>
    add     r12, rax        ; <r12 = r12 + rax (right total)>
    mov     rax, r12        ; <rax <- r12 (total)> return value
    pop     r12
    pop     rbx
    pop     rbp
    ret
.zero:
    xor     eax, eax        ; <rax <- 0 (NIL holds no insertions)>
    ret

; append_in_order(node, result): in-order emission with the multiplicity
; Steps: left subtree -> this key, count times -> right subtree.
; Why the cursor travels in rax: the output is one preallocated block, so the
; emission appends by moving a cursor and costs O(n) without concatenating.
; Input: RDI - subtree root, RSI - data pointer, RDX - cursor
; Output: RAX - cursor after the emitted keys
fill_in_order:
    test    rdi, rdi        ; <rdi = node> NIL?
    jz      .same
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    sub     rsp, 8          ; keep rsp % 16 == 0 before the calls
    mov     rbx, rdi        ; <rbx <- rdi (node)>
    mov     r12, rsi        ; <r12 <- rsi (data)>
    mov     r13, rdx        ; <r13 <- rdx (cursor)>
    mov     rdi, [rbx + RedBlackNode.left]  ; <rdi <- node.left>
    mov     rsi, r12        ; <rsi <- r12 (data)>
    mov     rdx, r13        ; <rdx <- r13 (cursor)>
    call    fill_in_order   ; append_in_order(node.left, result)
    mov     r13, rax        ; <r13 <- rax (cursor after the left subtree)>
    mov     rcx, [rbx + RedBlackNode.count] ; <rcx <- node.count>
    mov     rax, [rbx + RedBlackNode.key]   ; <rax <- node.key>
.write:
    test    rcx, rcx
    jz      .right
    mov     [r12 + r13 * 8], rax                ; <data[cursor] <- rax (key)>
    inc     r13             ; <r13 = cursor + 1>
    dec     rcx             ; <rcx = count - 1>
    jmp     .write
.right:
    mov     rdi, [rbx + RedBlackNode.right] ; <rdi <- node.right>
    mov     rsi, r12        ; <rsi <- r12 (data)>
    mov     rdx, r13        ; <rdx <- r13 (cursor)>
    call    fill_in_order   ; <rax <- cursor after the right subtree>
    add     rsp, 8
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.same:
    mov     rax, rdx        ; <rax <- rdx (cursor)> NIL emits nothing
    ret

; In-order sequence of the tree
; Steps: 1) absent tree -> ABSENT  2) count the insertions  3) map descriptor
;        and output  4) emit in order  5) return the new descriptor.
; A present but empty tree yields a present sequence of length 0, which stays
; distinct from an absent tree.
; Input: RDI - pointer to the RedBlackTree descriptor
; Output: RAX - new Sequence descriptor with the keys in order.
;         RAX - 0 for an absent tree or when the mapping fails.
global rb_to_sequence
rb_to_sequence:
    test    rdi, rdi        ; <rdi = tree> absent?
    jz      .absent
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    mov     rbx, [rdi + RedBlackTree.root]  ; <rbx <- tree.root>
    mov     rdi, rbx        ; <rdi <- rbx (root)>
    call    tree_total      ; <rax <- total insertions>
    mov     r12, rax        ; <r12 <- rax (total)>
    lea     rdi, [r12 * 8 + Sequence_size]  ; <rdi <- descriptor + n * 8>
    call    map_anon        ; <rax <- mapped address, or -errno>
    test    rax, rax
    js      .fail
    mov     r13, rax        ; <r13 <- rax (result)>
    mov     [r13 + Sequence.length], r12    ; <result.length <- r12 (total)>
    lea     rcx, [r13 + Sequence_size]      ; <rcx <- result.data (cells)>
    mov     [r13 + Sequence.data], rcx      ; <result.data <- rcx>
    test    r12, r12
    jz      .ready          ; empty tree: a present sequence of length 0
    mov     rdi, rbx        ; <rdi <- rbx (root)>
    mov     rsi, rcx        ; <rsi <- rcx (result data)>
    xor     edx, edx        ; <edx <- 0 (cursor)>
    call    fill_in_order
.ready:
    mov     rax, r13        ; <rax <- r13 (result)> return value
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.fail:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

; Releases the nodes of a subtree, post-order
; Steps: 1) NIL -> nothing  2) release the left subtree  3) release the right
;        subtree  4) munmap this node.
; Input: RDI - subtree root
free_nodes:
    test    rdi, rdi        ; <rdi = node> NIL?
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    sub     rsp, 8          ; keep rsp % 16 == 0 before the calls
    mov     rbx, rdi        ; <rbx <- rdi (node)>
    mov     rdi, [rbx + RedBlackNode.left]  ; <rdi <- node.left>
    call    free_nodes
    mov     rdi, [rbx + RedBlackNode.right] ; <rdi <- node.right>
    call    free_nodes
    mov     rdi, rbx        ; <rdi <- rbx (node)> munmap address
    mov     rsi, RedBlackNode_size          ; <rsi <- node size> munmap length
    mov     eax, 11         ; <eax <- 11> syscall munmap
    syscall
    add     rsp, 8
    pop     rbx
    pop     rbp
.ret:
    ret

; Tree release: rb_free(tree)
; Steps: 1) absent tree -> nothing  2) release the nodes under the root
;        3) leave the descriptor with NIL as root (the caller owns it).
; Input: RDI - pointer to the RedBlackTree descriptor
; Output: none; the descriptor stays owned by the caller and its root is NIL.
global rb_free
rb_free:
    test    rdi, rdi        ; <rdi = tree> absent?
    jz      .ret
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    mov     r12, rdi        ; <r12 <- rdi (tree)>
    mov     rbx, [r12 + RedBlackTree.root]  ; <rbx <- tree.root>
    mov     rdi, rbx        ; <rdi <- rbx (root)>
    call    free_nodes
    mov     qword [r12 + RedBlackTree.root], 0  ; <tree.root <- NIL>
    pop     r12
    pop     rbx
    pop     rbp
.ret:
    ret

; Red-black tree sort: red_black_tree_sort(arr)
; Steps: 1) absent input -> ABSENT  2) keep the tree descriptor on the stack
;        3) insert every value  4) emit the in-order sequence  5) release the
;        nodes  6) return the new sequence.
; Why the tree lives at [rsp]: `rb_insert` takes a descriptor pointer, so the
; one-field tree is built on the stack and nothing is allocated for it.
; Input: RDI - pointer to the Sequence descriptor, never written
; Output: RAX - new Sequence descriptor with the keys in order.
;         RAX - 0 for absent input or on allocation failure.
global red_black_tree_sort
red_black_tree_sort:
    test    rdi, rdi        ; <rdi = arr> absent?
    jz      .absent
    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    sub     rsp, 16         ; RedBlackTree descriptor at [rsp]

    mov     rbx, rdi        ; <rbx <- rdi (arr)>
    mov     qword [rsp], 0  ; <[rsp] = tree.root <- NIL>
    mov     r13, [rbx + Sequence.length]    ; <r13 <- arr.length (size)>
    mov     r14, [rbx + Sequence.data]      ; <r14 <- arr.data (cells)>
    xor     r12, r12        ; <r12 <- 0 (cursor)>
.insert_loop:
    cmp     r12, r13        ; while cursor < size
    jae     .ordered
    mov     rdi, rsp        ; <rdi <- rsp (tree descriptor)>
    mov     rsi, [r14 + r12 * 8]            ; <rsi <- arr[cursor]>
    call    rb_insert       ; <rax <- tree> root = llrb_insert(root, value)
    test    rax, rax
    jz      .fail_free
    inc     r12             ; <r12 = cursor + 1>
    jmp     .insert_loop
.ordered:
    mov     rdi, rsp        ; <rdi <- rsp (tree descriptor)>
    call    rb_to_sequence  ; <rax <- result sequence>
    mov     r12, rax        ; <r12 <- rax (result)>
    mov     rdi, rsp        ; <rdi <- rsp (tree descriptor)>
    call    rb_free
    test    r12, r12
    jz      .fail
    mov     rax, r12        ; <rax <- r12 (result)> return value
    add     rsp, 16
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.fail_free:
    mov     rdi, rsp        ; <rdi <- rsp (tree descriptor)>
    call    rb_free
.fail:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    add     rsp, 16
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret
.absent:
    xor     eax, eax        ; <rax <- 0 (ABSENT)>
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

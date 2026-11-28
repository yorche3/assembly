; Efficient Sort contract for the System V AMD64 ABI.
; A sequence is absent only when its descriptor pointer is 0. A present
; empty sequence has length 0 and may have a 0 data pointer.
%define ABSENT 0
%define BLACK 0
%define RED 1

struc Sequence
    .data:   resq 1             ; pointer to signed 64-bit integers
    .length: resq 1
endstruc

struc RedBlackNode
    .key:   resq 1              ; signed 64-bit integer
    .count: resq 1
    .color: resq 1
    .left:  resq 1              ; RedBlackNode *, 0 for NIL
    .right: resq 1
endstruc

struc RedBlackTree
    .root: resq 1
endstruc

; Arguments are passed in rdi, rsi, rdx as appropriate; return values in rax.
;
; quick_sort(Sequence *arr) -> Sequence *
;   Sorts in place and returns arr, or ABSENT for absent input.
; merge_sort(const Sequence *arr) -> Sequence *
;   Preserves arr and returns a new sequence, or ABSENT for absent input.
; heap_sort(Sequence *arr) -> Sequence *
;   Sorts in place and returns arr, or ABSENT for absent input.
; red_black_tree_sort(const Sequence *arr) -> Sequence *
;   Preserves arr and returns a new sequence, or ABSENT for absent input.
;
; New sequences occupy one mmap allocation: the Sequence descriptor followed
; by length signed 64-bit elements. The caller releases it with munmap using
; the descriptor address and Sequence_size + length * 8 as the length.
;
; Test surface: tree storage is caller-owned; rb_free releases its nodes.
; heap_build(Sequence *arr) -> Sequence *
;   Builds a max-heap in arr, or returns ABSENT for absent input.
; sift_down(Sequence *arr, uint64_t n, uint64_t root) -> Sequence *
;   Repairs the heap prefix of length n; n <= arr.length and root < n.
;   Returns ABSENT for absent input or invalid bounds, without mutation.
; rb_init(RedBlackTree *tree) -> RedBlackTree *
;   Initializes an empty tree; returns ABSENT for absent storage.
; rb_insert(RedBlackTree *tree, int64_t value) -> RedBlackTree *
;   Completes insertion and blackens the root; returns ABSENT on failure.
; rb_to_sequence(const RedBlackTree *tree) -> Sequence *
;   Returns a new in-order sequence, or ABSENT for absent tree or allocation
;   failure. The caller releases the result as described above.
; rb_free(RedBlackTree *tree)
;   Releases nodes; the caller retains ownership of the tree descriptor.
; rb_root(const RedBlackTree *tree) -> RedBlackNode * (0 for NIL)
; rb_key(const RedBlackNode *node) -> int64_t
; rb_count(const RedBlackNode *node) -> uint64_t
; rb_is_red(const RedBlackNode *node) -> uint64_t (0 or 1; NIL is black)
; rb_left(const RedBlackNode *node) -> RedBlackNode * (0 for NIL)
; rb_right(const RedBlackNode *node) -> RedBlackNode * (0 for NIL)
; rb_key, rb_count, rb_left and rb_right require a non-NIL node.
;
; Source map / Mapa de fuentes:
;   src/alloc.asm            map_anon
;   src/quick_sort.asm       quick_sort, quick_help, partition
;   src/merge_sort.asm       merge_sort, merge_help
;   src/heap_sort.asm        sift_down, heap_build, heap_sort
;   src/red_black_tree.asm   rb_init, llrb_insert, rb_insert, rb_to_sequence,
;                            rb_free and their helpers
;   src/inspect.asm          rb_root, rb_key, rb_count, rb_is_red, rb_left,
;                            rb_right

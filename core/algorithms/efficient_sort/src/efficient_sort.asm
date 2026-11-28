%include "efficient_sort.inc"

section .text
    global quick_sort, merge_sort, heap_sort, red_black_tree_sort
    global heap_build, sift_down
    global rb_init, rb_insert, rb_to_sequence, rb_free
    global rb_root, rb_key, rb_count, rb_is_red, rb_left, rb_right

quick_sort:
    xor eax, eax
    ret

merge_sort:
    xor eax, eax
    ret

heap_sort:
    xor eax, eax
    ret

red_black_tree_sort:
    xor eax, eax
    ret

heap_build:
    xor eax, eax
    ret

sift_down:
    xor eax, eax
    ret

rb_init:
    xor eax, eax
    ret

rb_insert:
    xor eax, eax
    ret

rb_to_sequence:
    xor eax, eax
    ret

rb_free:
    ret

rb_root:
    xor eax, eax
    ret

rb_key:
    xor eax, eax
    ret

rb_count:
    xor eax, eax
    ret

rb_is_red:
    xor eax, eax
    ret

rb_left:
    xor eax, eax
    ret

rb_right:
    xor eax, eax
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

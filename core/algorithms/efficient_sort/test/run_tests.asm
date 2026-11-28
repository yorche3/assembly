; run_tests.asm
; Entry point that runs every Efficient Sort group and exits non-zero on any failure.

section .data
    header db "=== Efficient Sort Module Tests ===", 10, 0
    newline db 10, 0

section .text
    global _start
    extern run_sort_tests, run_heap_tests, run_tree_tests
    extern print_string, init_test_counters, print_summary, tests_failed

_start:
    call init_test_counters

    mov rdi, header
    call print_string
    mov rdi, newline
    call print_string

    call run_sort_tests
    call run_heap_tests
    call run_tree_tests

    call print_summary

    xor edi, edi
    cmp qword [tests_failed], 0
    setne dil
    mov rax, 60
    syscall

section .note.GNU-stack noalloc noexec nowrite progbits

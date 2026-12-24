; run_tests.asm
; Entry point that runs the Distributed Sort test suite

section .data
    header db "=== Distributed Sort Module Tests ===", 10, 0
    newline db 10, 0

section .text
    global _start
    extern run_distributed_sort_tests
    extern print_string, init_test_counters, print_summary, tests_failed

_start:
    call init_test_counters

    mov rdi, header
    call print_string
    mov rdi, newline
    call print_string

    call run_distributed_sort_tests

    call print_summary

    mov rax, 60
    mov rdi, [tests_failed]
    syscall

section .note.GNU-stack noalloc noexec nowrite progbits

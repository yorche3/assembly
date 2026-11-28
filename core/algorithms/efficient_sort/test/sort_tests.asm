; Sorting and ownership group: the table cases of the specification run for
; quick_sort and heap_sort (in place, mode 0) and for merge_sort and
; red_black_tree_sort (copying, mode 1).
%include "efficient_sort.inc"

section .data
    header db "=== Sorting and Ownership Tests ===", 10, 0

    quick_subject db "quick_sort", 0
    merge_subject db "merge_sort", 0
    heap_subject db "heap_sort", 0
    red_black_subject db "red_black_tree_sort", 0

    unordered_name db "should sort an unordered sequence", 0
    duplicates_name db "should sort a sequence with duplicates", 0
    all_equal_name db "should keep a sequence of equal elements", 0
    ascending_name db "should keep an ascending sequence", 0
    reverse_name db "should sort a reverse-ordered sequence", 0
    odd_even_name db "should sort odd and even sized sequences", 0
    negatives_name db "should sort a sequence with negatives", 0
    two_elements_name db "should sort two-element sequences", 0
    repeated_negatives_name db "should sort repeated negatives", 0
    single_empty_name db "should handle single-element and empty sequences", 0
    absent_name db "should return absent for absent input and keep [], [0] and [-1] present", 0

    unordered_input dq 12, 11, 13, 5, 6, 7
    unordered_output dq 5, 6, 7, 11, 12, 13
    duplicates_input dq 4, 10, 3, 5, 1, 4
    duplicates_output dq 1, 3, 4, 4, 5, 10
    all_equal_input dq 5, 5, 5
    all_equal_output dq 5, 5, 5
    ascending_input dq 1, 2, 3, 4, 5
    ascending_output dq 1, 2, 3, 4, 5
    reverse_input dq 9, 8, 7, 6, 5, 4
    reverse_output dq 4, 5, 6, 7, 8, 9
    odd_input dq 3, 1, 2
    odd_output dq 1, 2, 3
    even_input dq 4, 2, 1, 3
    even_output dq 1, 2, 3, 4
    negatives_input dq 0, -5, 7, -2, 3
    negatives_output dq -5, -2, 0, 3, 7
    pair_descending_input dq 2, 1
    pair_ascending_input dq 1, 2
    pair_equal_input dq 1, 1
    pair_sorted_output dq 1, 2
    pair_equal_output dq 1, 1
    repeated_negatives_input dq -1, 0, -1
    repeated_negatives_output dq -1, -1, 0
    single_input dq 1
    single_output dq 1
    empty_input dq 0
    empty_output dq 0
    zero_input dq 0
    zero_output dq 0
    minus_one_input dq -1
    minus_one_output dq -1

    ; Case layout: pair count, then (length, input, expected output) per pair.
    unordered_case dq 1, 6, unordered_input, unordered_output
    duplicates_case dq 1, 6, duplicates_input, duplicates_output
    all_equal_case dq 1, 3, all_equal_input, all_equal_output
    ascending_case dq 1, 5, ascending_input, ascending_output
    reverse_case dq 1, 6, reverse_input, reverse_output
    odd_even_case dq 2, 3, odd_input, odd_output, 4, even_input, even_output
    negatives_case dq 1, 5, negatives_input, negatives_output
    two_elements_case dq 3, 2, pair_descending_input, pair_sorted_output, 2, pair_ascending_input, pair_sorted_output, 2, pair_equal_input, pair_equal_output
    repeated_negatives_case dq 1, 3, repeated_negatives_input, repeated_negatives_output
    single_empty_case dq 2, 1, single_input, single_output, 0, empty_input, empty_output
    present_case dq 3, 0, empty_input, empty_output, 1, zero_input, zero_output, 1, minus_one_input, minus_one_output

section .bss
    ; Longest case array the suite holds: keep every buffer in step with it.
%define WORK_MAX 16
    work_data resq WORK_MAX
    snapshot_data resq WORK_MAX
    work_seq resb Sequence_size

section .text
    extern quick_sort, merge_sort, heap_sort, red_black_tree_sort
    extern copy_array, arrays_equal, release_sequence
    %include "test_macros.inc"
    global run_sort_tests

%macro run_sort 5                       ; subject, behaviour, function, case, mode
    inc qword [tests_total]
    mov rdi, %3
    mov rsi, %4
    mov edx, %5
    call run_sort_case
    report %1, %2
%endmacro

%macro sort_group 3                     ; subject, function, mode
    run_sort %1, unordered_name, %2, unordered_case, %3
    run_sort %1, duplicates_name, %2, duplicates_case, %3
    run_sort %1, all_equal_name, %2, all_equal_case, %3
    run_sort %1, ascending_name, %2, ascending_case, %3
    run_sort %1, reverse_name, %2, reverse_case, %3
    run_sort %1, odd_even_name, %2, odd_even_case, %3
    run_sort %1, negatives_name, %2, negatives_case, %3
    run_sort %1, two_elements_name, %2, two_elements_case, %3
    run_sort %1, repeated_negatives_name, %2, repeated_negatives_case, %3
    run_sort %1, single_empty_name, %2, single_empty_case, %3
    inc qword [tests_total]
    mov rdi, %2
    mov esi, %3
    call run_absent_case
    report %1, absent_name
%endmacro

run_sort_tests:
    push rbp
    mov rbp, rsp
    print_str header
    sort_group quick_subject, quick_sort, 0
    sort_group merge_subject, merge_sort, 1
    sort_group heap_subject, heap_sort, 0
    sort_group red_black_subject, red_black_tree_sort, 1
    print_str newline
    pop rbp
    ret

; run_sort_case(function rdi, case rsi, mode rdx) -> rax = 1 when every pair passes.
; Each pair is copied into a fresh work buffer; mode 0 expects in-place
; sorting that returns the same descriptor, mode 1 expects a new sequence
; and an untouched input.
run_sort_case:
    push rbx
    push r12
    push r13
    push r14
    push r15
    push rbp
    sub rsp, 8                      ; keep rsp % 16 == 0 for the calls below
    mov rbx, rdi
    mov r15, rsi
    mov rbp, rdx
    mov r13, [r15]
    add r15, 8
.pair:
    test r13, r13
    jz .pass
    mov r12, [r15]
    mov rdi, work_data
    mov rsi, [r15 + 8]
    mov rdx, r12
    call copy_array
    mov rdi, snapshot_data
    mov rsi, [r15 + 8]
    mov rdx, r12
    call copy_array
    mov qword [work_seq + Sequence.data], work_data
    mov [work_seq + Sequence.length], r12
    mov rdi, work_seq
    call rbx
    mov r14, rax
    test r14, r14
    jz .fail
    test rbp, rbp
    jnz .copying
    cmp r14, work_seq
    jne .fail
    cmp [work_seq + Sequence.length], r12
    jne .fail
    cmp qword [work_seq + Sequence.data], work_data
    jne .fail
    mov rdi, work_data
    mov rsi, [r15 + 16]
    mov rdx, r12
    call arrays_equal
    test rax, rax
    jz .fail
    jmp .next
.copying:
    cmp r14, work_seq
    je .fail
    cmp [r14 + Sequence.length], r12
    jne .fail_release
    mov rdi, [r14 + Sequence.data]
    cmp rdi, work_data
    je .fail_release
    mov rsi, [r15 + 16]
    mov rdx, r12
    call arrays_equal
    test rax, rax
    jz .fail_release
    cmp [work_seq + Sequence.length], r12
    jne .fail_release
    cmp qword [work_seq + Sequence.data], work_data
    jne .fail_release
    mov rdi, work_data
    mov rsi, snapshot_data
    mov rdx, r12
    call arrays_equal
    test rax, rax
    jz .fail_release
    mov rdi, r14
    call release_sequence
.next:
    add r15, 24
    dec r13
    jmp .pair
.fail_release:
    mov rdi, r14
    call release_sequence
.fail:
    xor eax, eax
    jmp .done
.pass:
    mov eax, 1
.done:
    add rsp, 8
    pop rbp
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; run_absent_case(function rdi, mode rsi) -> rax = 1 when absent stays absent
; and the present [], [0] and [-1] are not reported as absent.
run_absent_case:
    push rbx
    push r12
    sub rsp, 8                      ; keep rsp % 16 == 0 for the calls below
    mov rbx, rdi
    mov r12, rsi
    xor edi, edi
    call rbx
    test rax, rax
    jnz .fail
    mov rdi, rbx
    mov rsi, present_case
    mov rdx, r12
    call run_sort_case
    jmp .done
.fail:
    xor eax, eax
.done:
    add rsp, 8
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

section .data
    header db "=== Distributed Sort Tests ===", 10, 0
    test_passed_message db "  PASSED: ", 0
    test_failed_message db "  FAILED: ", 0
    newline db 10, 0

    counting_standard_input   dq 4, 2, 2, 8, 3, 3, 1
    counting_standard_output  dq 1, 2, 2, 3, 3, 4, 8
    radix_standard_input      dq 170, 45, 75, 90, 802, 24, 2, 66
    radix_standard_output     dq 2, 24, 45, 66, 75, 90, 170, 802
    shell_standard_input      dq 12, 34, 54, 2, 3
    shell_standard_output     dq 2, 3, 12, 34, 54
    counting_zeros_input      dq 0, 0, 1, 0
    counting_zeros_output     dq 0, 0, 0, 1
    bucket_standard_input     dq 8, 2, 4, 1
    bucket_standard_output    dq 1, 2, 4, 8
    bucket_equal_input        dq 5, 5, 5, 5
    bucket_equal_output       dq 5, 5, 5, 5
    bucket_sparse_input       dq 2, 1, 0, 16
    bucket_sparse_output      dq 0, 1, 2, 16
    duplicates_wide_input     dq 1000, 0, 10, 1000
    duplicates_wide_output    dq 0, 10, 1000, 1000
    radix_digits_input        dq 21, 12, 11
    radix_digits_output       dq 11, 12, 21
    radix_zeros_input         dq 0, 0
    radix_zeros_output        dq 0, 0
    shell_gaps_input          dq 4, 0, 5, 1, 6, 2, 7, 3
    shell_gaps_output         dq 0, 1, 2, 3, 4, 5, 6, 7
    empty_input               dq 0
    empty_output              dq 0
    single_input              dq 5
    single_output             dq 5
    all_mixed_input           dq 3, 0, 3, 1
    all_mixed_output          dq 0, 1, 3, 3

section .bss
    work_buffer resq 16
    sequence_fixture resq 2

section .text
    extern counting_sort, radix_sort, bucket_sort, shell_sort
    extern print_string, tests_total, tests_passed, tests_failed
    %include "test_macros.inc"
    global run_distributed_sort_tests

run_distributed_sort_tests:
    print_str header
    sort_case "counting_sort standard input sorts", counting_sort, counting_standard_input, counting_standard_output, 7
    sort_case "radix_sort standard input sorts", radix_sort, radix_standard_input, radix_standard_output, 8
    sort_case "shell_sort standard input sorts", shell_sort, shell_standard_input, shell_standard_output, 5
    sort_case "counting_sort zeros and one sorts", counting_sort, counting_zeros_input, counting_zeros_output, 4
    sort_case "bucket_sort standard input sorts", bucket_sort, bucket_standard_input, bucket_standard_output, 4
    sort_case "bucket_sort equal values stay equal", bucket_sort, bucket_equal_input, bucket_equal_output, 4
    sort_case "bucket_sort sparse values sorts", bucket_sort, bucket_sparse_input, bucket_sparse_output, 4
    sort_case "bucket_sort duplicates and wide range sorts", bucket_sort, duplicates_wide_input, duplicates_wide_output, 4
    sort_case "radix_sort duplicates and wide range sorts", radix_sort, duplicates_wide_input, duplicates_wide_output, 4
    sort_case "radix_sort digit passes sort", radix_sort, radix_digits_input, radix_digits_output, 3
    sort_case "radix_sort zeros stay zeros", radix_sort, radix_zeros_input, radix_zeros_output, 2
    sort_case "shell_sort halving gaps sorts", shell_sort, shell_gaps_input, shell_gaps_output, 8

    sort_case "counting_sort empty sequence stays empty", counting_sort, empty_input, empty_output, 0
    sort_case "radix_sort empty sequence stays empty", radix_sort, empty_input, empty_output, 0
    sort_case "bucket_sort empty sequence stays empty", bucket_sort, empty_input, empty_output, 0
    sort_case "shell_sort empty sequence stays empty", shell_sort, empty_input, empty_output, 0
    sort_case "counting_sort single element stays", counting_sort, single_input, single_output, 1
    sort_case "radix_sort single element stays", radix_sort, single_input, single_output, 1
    sort_case "bucket_sort single element stays", bucket_sort, single_input, single_output, 1
    sort_case "shell_sort single element stays", shell_sort, single_input, single_output, 1

    sort_case "counting_sort mixed duplicates sorts", counting_sort, all_mixed_input, all_mixed_output, 4
    sort_case "radix_sort mixed duplicates sorts", radix_sort, all_mixed_input, all_mixed_output, 4
    sort_case "bucket_sort mixed duplicates sorts", bucket_sort, all_mixed_input, all_mixed_output, 4
    sort_case "shell_sort mixed duplicates sorts", shell_sort, all_mixed_input, all_mixed_output, 4

    absent_case "counting_sort absent input returns failure indicator", counting_sort
    absent_case "radix_sort absent input returns failure indicator", radix_sort
    absent_case "bucket_sort absent input returns failure indicator", bucket_sort
    absent_case "shell_sort absent input returns failure indicator", shell_sort
    print_str newline
    ret

; check_sort(rdi = function, rsi = input, rdx = expected, rcx = length)
; Sorts a private copy of the input in place and returns rax = 1 only when the
; same Sequence is returned, its fields are intact and the data equals expected.
check_sort:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov rbx, rdi
    mov r12, rdx
    mov r13, rcx
    xor r14, r14
.copy:
    cmp r14, r13
    jae .copied
    mov rax, [rsi + r14 * 8]
    mov [work_buffer + r14 * 8], rax
    inc r14
    jmp .copy
.copied:
    mov qword [sequence_fixture], work_buffer
    mov [sequence_fixture + 8], r13
    mov rdi, sequence_fixture
    call rbx
    cmp rax, sequence_fixture
    jne .fail
    cmp qword [sequence_fixture], work_buffer
    jne .fail
    cmp [sequence_fixture + 8], r13
    jne .fail
    xor r14, r14
.compare:
    cmp r14, r13
    jae .pass
    mov rax, [work_buffer + r14 * 8]
    cmp rax, [r12 + r14 * 8]
    jne .fail
    inc r14
    jmp .compare
.pass:
    mov eax, 1
    jmp .done
.fail:
    xor eax, eax
.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; check_absent(rdi = function): rax = 1 when a null Sequence yields null.
check_absent:
    push rbx
    mov rbx, rdi
    xor edi, edi
    call rbx
    test rax, rax
    sete al
    movzx eax, al
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

; Heap group (Path B step helpers): heap_build and sift_down checked after
; building and after every extraction, on even and odd sizes.
%include "efficient_sort.inc"

section .data
    header db "=== Heap Tests ===", 10, 0

    build_subject db "heap_build and sift_down", 0
    heap_build_subject db "heap_build", 0
    sift_down_subject db "sift_down", 0

    unordered_name db "should keep parent >= children and a sorted suffix on [12, 11, 13, 5, 6, 7] (even)", 0
    negatives_name db "should keep parent >= children and a sorted suffix on [0, -5, 7, -2, 3] (odd)", 0
    even_name db "should keep parent >= children and a sorted suffix on [4, 2, 1, 3] (left-only child)", 0
    odd_name db "should keep parent >= children and a sorted suffix on [3, 1, 2] (odd)", 0
    build_absent_name db "should return absent for absent input", 0
    invalid_name db "should return absent without mutation for absent input or invalid bounds", 0

    unordered_input dq 12, 11, 13, 5, 6, 7
    negatives_input dq 0, -5, 7, -2, 3
    even_input dq 4, 2, 1, 3
    odd_input dq 3, 1, 2
    invalid_input dq 1, 5, 3
    zero_input dq 0
    single_input dq 1

    zero_name db "should accept an empty sequence", 0
    single_name db "should accept a single-element sequence", 0

    ; Case layout: length, input.
    unordered_case dq 6, unordered_input
    negatives_case dq 5, negatives_input
    even_case dq 4, even_input
    odd_case dq 3, odd_input
    zero_case dq 0, zero_input
    single_case dq 1, single_input

section .bss
    ; Longest case array the suite holds: keep every buffer in step with it.
%define WORK_MAX 16
    work_data resq WORK_MAX
    work_seq resb Sequence_size

section .text
    extern heap_build, sift_down
    extern copy_array, arrays_equal
    %include "test_macros.inc"
    global run_heap_tests

%macro run_heap 2                       ; behaviour, case
    inc qword [tests_total]
    mov rdi, %2
    call run_heap_case
    report build_subject, %1
%endmacro

run_heap_tests:
    push rbp
    mov rbp, rsp
    print_str header
    run_heap unordered_name, unordered_case
    run_heap negatives_name, negatives_case
    run_heap even_name, even_case
    run_heap odd_name, odd_case
    run_test heap_build_subject, build_absent_name, test_build_absent
    run_heap zero_name, zero_case
    run_heap single_name, single_case
    run_test sift_down_subject, invalid_name, test_sift_down_invalid
    print_str newline
    pop rbp
    ret

; run_heap_case(case rdi) -> rax = 1 when the heap invariants hold at every step.
run_heap_case:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 8                      ; keep rsp % 16 == 0 for the calls below
    mov r12, [rdi]
    mov rsi, [rdi + 8]
    mov rdi, work_data
    mov rdx, r12
    call copy_array
    mov rdi, work_data
    mov rsi, r12
    call sum_array
    mov r14, rax
    mov qword [work_seq + Sequence.data], work_data
    mov [work_seq + Sequence.length], r12
    mov rdi, work_seq
    call heap_build
    cmp rax, work_seq
    jne .fail
    mov rdi, work_data
    mov rsi, r12
    call is_heap
    test rax, rax
    jz .fail
    cmp r12, 1
    jbe .final                      ; nothing to extract for length <= 1
    mov r13, r12
.extract:
    dec r13
    jz .final
    mov rax, [work_data]
    mov rcx, [work_data + r13 * 8]
    mov [work_data], rcx
    mov [work_data + r13 * 8], rax
    mov rdi, work_seq
    mov rsi, r13
    xor edx, edx
    call sift_down
    test rax, rax
    jz .fail
    mov rdi, work_data
    mov rsi, r13
    call is_heap
    test rax, rax
    jz .fail
    lea rdi, [work_data + r13 * 8]
    mov rsi, r12
    sub rsi, r13
    call is_sorted
    test rax, rax
    jz .fail
    mov rax, [work_data]
    cmp rax, [work_data + r13 * 8]
    jg .fail
    jmp .extract
.final:
    mov rdi, work_data
    mov rsi, r12
    call sum_array
    cmp rax, r14
    jne .fail
    mov rdi, work_data
    mov rsi, r12
    call is_sorted
    jmp .done
.fail:
    xor eax, eax
.done:
    add rsp, 8
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

test_build_absent:
    push rbp
    mov rbp, rsp
    xor edi, edi
    call heap_build
    test rax, rax
    setz al
    movzx eax, al
    pop rbp
    ret

; sift_down must reject absent input, n > length, root >= n and keep the array intact.
test_sift_down_invalid:
    push rbp
    mov rbp, rsp
    mov rdi, work_data
    mov rsi, invalid_input
    mov edx, 3
    call copy_array
    mov qword [work_seq + Sequence.data], work_data
    mov qword [work_seq + Sequence.length], 3
    xor edi, edi
    mov esi, 3
    xor edx, edx
    call sift_down
    test rax, rax
    jnz .fail
    mov rdi, work_seq
    mov esi, 4
    xor edx, edx
    call sift_down
    test rax, rax
    jnz .fail
    mov rdi, work_seq
    mov esi, 3
    mov edx, 3
    call sift_down
    test rax, rax
    jnz .fail
    mov rdi, work_seq
    xor esi, esi
    xor edx, edx
    call sift_down
    test rax, rax
    jnz .fail
    cmp qword [work_seq + Sequence.length], 3
    jne .fail
    cmp qword [work_seq + Sequence.data], work_data
    jne .fail
    mov rdi, work_data
    mov rsi, invalid_input
    mov edx, 3
    call arrays_equal
    pop rbp
    ret
.fail:
    xor eax, eax
    pop rbp
    ret

; is_heap(data rdi, n rsi) -> rax = 1 when every parent >= its children
is_heap:
    mov rcx, 1
.loop:
    cmp rcx, rsi
    jae .yes
    mov rax, rcx
    dec rax
    shr rax, 1
    mov rdx, [rdi + rax * 8]
    cmp rdx, [rdi + rcx * 8]
    jl .no
    inc rcx
    jmp .loop
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

; is_sorted(data rdi, n rsi) -> rax = 1 when non-decreasing
is_sorted:
    mov rcx, 1
.loop:
    cmp rcx, rsi
    jae .yes
    mov rax, [rdi + rcx * 8 - 8]
    cmp rax, [rdi + rcx * 8]
    jg .no
    inc rcx
    jmp .loop
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

; sum_array(data rdi, n rsi) -> rax
sum_array:
    xor eax, eax
    xor ecx, ecx
.loop:
    cmp rcx, rsi
    jae .done
    add rax, [rdi + rcx * 8]
    inc rcx
    jmp .loop
.done:
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

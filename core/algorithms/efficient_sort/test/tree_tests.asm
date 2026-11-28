; Tree group (Path B inspectors): after every completed rb_insert the suite
; checks BST order against ancestor bounds, black root, no red-red links,
; equal black height, no right-leaning red links (LLRB) and positive counts
; whose sum equals the number of insertions.
%include "efficient_sort.inc"

section .data
    header db "=== Red-Black Tree Tests ===", 10, 0

    tree_subject db "rb_insert", 0
    absent_subject db "rb_init and rb_to_sequence", 0
    step_message db "    invariant broken after insertion ", 0

    left_rotation_name db "should keep the invariants inserting [1, 2]", 0
    right_rotation_name db "should keep the invariants inserting [3, 2, 1]", 0
    combined_name db "should keep the invariants inserting [3, 1, 2]", 0
    ascending_name db "should keep the invariants inserting [1, 2, 3, 4, 5, 6, 7]", 0
    descending_name db "should keep the invariants inserting [7, 6, 5, 4, 3, 2, 1]", 0
    counts_name db "should keep the invariants and counts inserting [2, 2, 1, 3, 2]", 0
    absent_name db "should return absent for absent storage or tree", 0
    empty_name db "should return a present empty sequence for an empty tree", 0

    left_rotation_input dq 1, 2
    left_rotation_output dq 1, 2
    right_rotation_input dq 3, 2, 1
    right_rotation_output dq 1, 2, 3
    combined_input dq 3, 1, 2
    combined_output dq 1, 2, 3
    ascending_input dq 1, 2, 3, 4, 5, 6, 7
    ascending_output dq 1, 2, 3, 4, 5, 6, 7
    descending_input dq 7, 6, 5, 4, 3, 2, 1
    descending_output dq 1, 2, 3, 4, 5, 6, 7
    counts_input dq 2, 2, 1, 3, 2
    counts_output dq 1, 2, 2, 2, 3

    ; Case layout: length, input, expected in-order output.
    left_rotation_case dq 2, left_rotation_input, left_rotation_output
    right_rotation_case dq 3, right_rotation_input, right_rotation_output
    combined_case dq 3, combined_input, combined_output
    ascending_case dq 7, ascending_input, ascending_output
    descending_case dq 7, descending_input, descending_output
    counts_case dq 5, counts_input, counts_output

section .bss
    tree_fixture resb RedBlackTree_size
    count_sum resq 1

section .text
    extern rb_init, rb_insert, rb_to_sequence, rb_free
    extern rb_root, rb_key, rb_count, rb_is_red, rb_left, rb_right
    extern print_number, arrays_equal, release_sequence
    %include "test_macros.inc"
    global run_tree_tests

%macro run_tree 2                       ; behaviour, case
    inc qword [tests_total]
    mov rdi, %2
    call run_tree_case
    report tree_subject, %1
%endmacro

run_tree_tests:
    push rbp
    mov rbp, rsp
    print_str header
    run_tree left_rotation_name, left_rotation_case
    run_tree right_rotation_name, right_rotation_case
    run_tree combined_name, combined_case
    run_tree ascending_name, ascending_case
    run_tree descending_name, descending_case
    run_tree counts_name, counts_case
    run_test absent_subject, absent_name, test_absent
    run_test absent_subject, empty_name, test_empty_sequence
    print_str newline
    pop rbp
    ret

test_absent:
    push rbp
    mov rbp, rsp
    xor edi, edi
    call rb_init
    test rax, rax
    jnz .fail
    xor edi, edi
    call rb_to_sequence
    test rax, rax
    jnz .fail
    mov eax, 1
    pop rbp
    ret
.fail:
    xor eax, eax
    pop rbp
    ret

; Empty but present tree: the in-order sequence exists and has length 0, so it
; stays distinct from an absent tree.
test_empty_sequence:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8                      ; keep rsp % 16 == 0 for the calls below
    mov rdi, tree_fixture
    call rb_init
    test rax, rax
    jz .fail
    mov rdi, tree_fixture
    call rb_to_sequence
    test rax, rax
    jz .fail_free
    mov rbx, rax
    cmp qword [rbx + Sequence.length], 0
    jne .fail_release
    mov rdi, rbx
    call release_sequence
    mov rdi, tree_fixture
    call rb_free
    mov eax, 1
    jmp .done
.fail_release:
    mov rdi, rbx
    call release_sequence
.fail_free:
    mov rdi, tree_fixture
    call rb_free
.fail:
    xor eax, eax
.done:
    add rsp, 8
    pop rbx
    pop rbp
    ret

; run_tree_case(case rdi) -> rax = 1 when every insertion step and the final
; in-order sequence match.
run_tree_case:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 8                      ; keep rsp % 16 == 0 for the calls below
    mov rbx, rdi
    mov r12, [rbx]
    mov rdi, tree_fixture
    call rb_init
    test rax, rax
    jz .fail
    xor r13d, r13d
.insert:
    cmp r13, r12
    jae .sequence
    mov rax, [rbx + 8]
    mov rdi, tree_fixture
    mov rsi, [rax + r13 * 8]
    call rb_insert
    test rax, rax
    jz .fail_free
    inc r13
    mov rdi, tree_fixture
    mov rsi, r13
    call check_tree
    test rax, rax
    jnz .insert
    print_str step_message
    mov rdi, r13
    call print_number
    print_str newline
    jmp .fail_free
.sequence:
    mov rdi, tree_fixture
    call rb_to_sequence
    mov r14, rax
    test r14, r14
    jz .fail_free
    cmp [r14 + Sequence.length], r12
    jne .fail_release
    mov rdi, [r14 + Sequence.data]
    mov rsi, [rbx + 16]
    mov rdx, r12
    call arrays_equal
    test rax, rax
    jz .fail_release
    mov rdi, r14
    call release_sequence
    mov rdi, tree_fixture
    call rb_free
    mov eax, 1
    jmp .done
.fail_release:
    mov rdi, r14
    call release_sequence
.fail_free:
    mov rdi, tree_fixture
    call rb_free
.fail:
    xor eax, eax
.done:
    add rsp, 8
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; check_tree(tree rdi, insertions rsi) -> rax = 1 when all invariants hold
check_tree:
    push rbx
    push r12
    sub rsp, 8                      ; keep rsp % 16 == 0 for the calls below
    mov r12, rsi
    call rb_root
    mov rbx, rax
    mov qword [count_sum], 0
    test rbx, rbx
    jz .counts
    mov rdi, rbx
    call rb_is_red
    test rax, rax
    jnz .fail
    mov rdi, rbx
    xor esi, esi
    xor edx, edx
    call check_node
    test rax, rax
    js .fail
.counts:
    cmp [count_sum], r12
    jne .fail
    mov eax, 1
    jmp .done
.fail:
    xor eax, eax
.done:
    add rsp, 8
    pop r12
    pop rbx
    ret

; check_node(node rdi, lower ancestor rsi, upper ancestor rdx) -> black height
; (NIL = 1) or -1 on a violated invariant; adds node counts to count_sum.
; Black height convention: NIL counts as one black node. CLRS counts NIL as
; black too but excludes it from the number, and the invariant of equal black
; heights holds under either convention, so the test reads the same.
check_node:
    push rbx
    push r12
    push r13
    push r14
    push r15
    push rbp
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    test rbx, rbx
    jnz .node
    mov eax, 1
    jmp .done
.node:
    mov rdi, rbx
    call rb_key
    mov r14, rax
    test r12, r12
    jz .no_lower
    mov rdi, r12
    call rb_key
    cmp r14, rax
    jle .fail
.no_lower:
    test r13, r13
    jz .no_upper
    mov rdi, r13
    call rb_key
    cmp r14, rax
    jge .fail
.no_upper:
    mov rdi, rbx
    call rb_count
    test rax, rax
    jz .fail
    add [count_sum], rax
    mov rdi, rbx
    call rb_is_red
    mov rbp, rax
    mov rdi, rbx
    call rb_left
    mov r15, rax
    mov rdi, rbx
    call rb_right
    mov r14, rax
    test r14, r14
    jz .right_black
    mov rdi, r14
    call rb_is_red
    test rax, rax
    jnz .fail
.right_black:
    test rbp, rbp
    jz .recurse
    test r15, r15
    jz .recurse
    mov rdi, r15
    call rb_is_red
    test rax, rax
    jnz .fail
.recurse:
    mov rdi, r15
    mov rsi, r12
    mov rdx, rbx
    call check_node
    test rax, rax
    js .fail
    mov [rsp], rax
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r13
    call check_node
    test rax, rax
    js .fail
    cmp rax, [rsp]
    jne .fail
    inc rax
    sub rax, rbp
    jmp .done
.fail:
    mov rax, -1
.done:
    add rsp, 8
    pop rbp
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

section .bss
    number_buffer resb 21

section .data
    global tests_total, tests_passed, tests_failed
    global test_passed_message, test_failed_message, space_string, newline
    tests_total  dq 0
    tests_passed dq 0
    tests_failed dq 0

    tests_run_message   db "tests run ", 0
    passed_message      db "passed ", 0
    failed_message      db "failed ", 0
    test_passed_message db "  PASSED: ", 0
    test_failed_message db "  FAILED: ", 0
    space_string        db " ", 0
    newline             db 10, 0

section .text
    global print_string, print_number, init_test_counters, print_summary
    global copy_array, arrays_equal, release_sequence

print_string:
    push rdi
    xor rdx, rdx
.length:
    cmp byte [rdi + rdx], 0
    je .write
    inc rdx
    jmp .length
.write:
    mov rsi, rdi
    mov rax, 1
    mov rdi, 1
    syscall
    pop rdi
    ret

print_number:
    lea rsi, [number_buffer + 20]
    mov byte [rsi], 0
    mov rax, rdi
    xor rcx, rcx
    mov r8, 10
    test rax, rax
    jns .convert
    neg rax
    mov cl, 1
.convert:
    dec rsi
    xor rdx, rdx
    div r8
    add dl, '0'
    mov [rsi], dl
    test rax, rax
    jnz .convert
    test rcx, rcx
    jz .print
    dec rsi
    mov byte [rsi], '-'
.print:
    mov rdi, rsi
    call print_string
    ret

init_test_counters:
    mov qword [tests_total], 0
    mov qword [tests_passed], 0
    mov qword [tests_failed], 0
    ret

print_summary:
    push rbp
    mov rbp, rsp
    mov rdi, tests_run_message
    call print_string
    mov rdi, [tests_total]
    call print_number
    mov rdi, newline
    call print_string
    mov rdi, passed_message
    call print_string
    mov rdi, [tests_passed]
    call print_number
    mov rdi, newline
    call print_string
    mov rdi, failed_message
    call print_string
    mov rdi, [tests_failed]
    call print_number
    mov rdi, newline
    call print_string
    pop rbp
    ret

; copy_array(dst rdi, src rsi, n rdx)
copy_array:
    xor rcx, rcx
.loop:
    cmp rcx, rdx
    jae .done
    mov rax, [rsi + rcx * 8]
    mov [rdi + rcx * 8], rax
    inc rcx
    jmp .loop
.done:
    ret

; arrays_equal(a rdi, b rsi, n rdx) -> rax = 1 when all n elements match
arrays_equal:
    xor rcx, rcx
.loop:
    cmp rcx, rdx
    jae .equal
    mov rax, [rdi + rcx * 8]
    cmp rax, [rsi + rcx * 8]
    jne .different
    inc rcx
    jmp .loop
.equal:
    mov eax, 1
    ret
.different:
    xor eax, eax
    ret

; release_sequence(seq rdi): munmap of descriptor (16 bytes) + length * 8
release_sequence:
    mov rsi, [rdi + 8]
    shl rsi, 3
    add rsi, 16
    mov eax, 11
    syscall
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

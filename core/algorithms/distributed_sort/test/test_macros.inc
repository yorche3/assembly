%macro print_str 1
    mov rdi, %1
    call print_string
%endmacro

; Reports the verdict left in rax (1 = pass) under the given test name.
%macro report_result 1
    inc qword [tests_total]
    test rax, rax
    jnz %%passed
    print_str test_failed_message
    print_str %1
    print_str newline
    inc qword [tests_failed]
    jmp %%done
%%passed:
    print_str test_passed_message
    print_str %1
    print_str newline
    inc qword [tests_passed]
%%done:
%endmacro

; sort_case "name", function, input, expected, length
%macro sort_case 5
section .data
%%name: db %1, 0
section .text
    mov rdi, %2
    mov rsi, %3
    mov rdx, %4
    mov rcx, %5
    call check_sort
    report_result %%name
%endmacro

; absent_case "name", function
%macro absent_case 2
section .data
%%name: db %1, 0
section .text
    mov rdi, %2
    call check_absent
    report_result %%name
%endmacro

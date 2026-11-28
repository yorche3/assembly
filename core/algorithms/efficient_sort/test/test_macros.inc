extern print_string, tests_total, tests_passed, tests_failed
extern test_passed_message, test_failed_message, space_string, newline

%macro print_str 1
    mov rdi, %1
    call print_string
%endmacro

; Reads the verdict from rax (non-zero = passed) and prints "<subject> <behaviour>".
%macro report 2
    test rax, rax
    jnz %%passed
    print_str test_failed_message
    print_str %1
    print_str space_string
    print_str %2
    print_str newline
    inc qword [tests_failed]
    jmp %%done
%%passed:
    print_str test_passed_message
    print_str %1
    print_str space_string
    print_str %2
    print_str newline
    inc qword [tests_passed]
%%done:
%endmacro

; run_test subject, behaviour, label: the label takes no arguments and returns 1/0 in rax.
%macro run_test 3
    inc qword [tests_total]
    call %3
    report %1, %2
%endmacro

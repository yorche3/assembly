%include "distributed_sort.inc"

section .text
    global counting_sort, radix_sort, bucket_sort, shell_sort

counting_sort:
    xor eax, eax
    ret

radix_sort:
    xor eax, eax
    ret

bucket_sort:
    xor eax, eax
    ret

shell_sort:
    xor eax, eax
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

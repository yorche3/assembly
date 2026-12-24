%include "distributed_sort.inc"

section .text
    global bucket_sort, shell_sort, counting_sort, radix_sort

; Bucket sort: n buckets over [0, max_val], own insertion sort inside each
; bucket and concatenation; O(n^2) worst case.
; Steps: 1) absent -> 0 (failure indicator, no exceptions)
;        2) n = size(arr); n <= 1 -> return arr
;        3) max_val = maximum(data, n)
;        4) buckets = n empty sequences
;        5) for x in arr: index = floor(x * n / (max_val + 1));
;           append x to buckets[index]
;        6) output = empty sequence
;        7) for bucket in buckets: insertion_sort(bucket);
;           append all bucket values to output
;        8) the output goes back into the received sequence: the contract
;           sorts in place and returns the same Sequence *.
; Why: the caller hands over its sequence and its data and gets both back
; sorted, so the buckets are auxiliary and the concatenation is written over
; the input; the bucket boundaries follow the reference formula and every
; bucket is ordered with the module's own insertion sort, not a library call.
; Input: RDI - Sequence * (absent when 0)
; Output: RAX - the same Sequence *, sorted
;         RAX - 0 when the descriptor is absent
bucket_sort:
    test    rdi, rdi        ; <rdi = arr> absent?
    jz      .absent

    push    rbp
    mov     rbp, rsp
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 8          ; keep rsp % 16 == 0 before every call

    mov     r12, rdi                        ; <r12 <- rdi (arr)>
    mov     r13, [r12 + Sequence.length]    ; <r13 <- arr.length (n)>
    cmp     r13, 1
    jbe     .ready          ; n <= 1: the input already is the answer

    mov     rdi, [r12 + Sequence.data]      ; <rdi <- arr.data>
    mov     rsi, r13                        ; <rsi <- r13 (n)>
    call    maximum         ; <rax <- max_val>
    mov     rbx, rax                        ; <rbx <- rax (max_val)>

    ; One mapping holds the work of the reference: n bucket ends (counters)
    ; first, then n cells that receive the distributed values.
    mov     rdi, r13                        ; <rdi <- r13 (n)>
    shl     rdi, 4                          ; <rdi = n * 16> bytes
    call    map_anon        ; <rax <- mapped address, or -errno>
    test    rax, rax
    js      .failed         ; negative: the mapping failed, 0 is the answer
    mov     r14, rax                        ; <r14 <- rax (ends)>

    ; ends[0 .. n-1] = 0: no bucket has elements yet.
    mov     rdi, r14                        ; <rdi <- r14 (ends)>
    mov     rcx, r13                        ; <rcx <- r13 (n)>
    xor     eax, eax                        ; <rax = 0>
    rep     stosq

    ; Pass 1: count the elements of every bucket.
    xor     r15d, r15d                      ; <r15 = i = 0>
.count_loop:
    cmp     r15, r13
    jge     .counted
    mov     r10, [r12 + Sequence.data]      ; <r10 <- arr.data>
    mov     rdi, [r10 + r15 * 8]            ; <rdi <- data[i] (x)>
    mov     rsi, r13                        ; <rsi <- r13 (n)>
    mov     rdx, rbx                        ; <rdx <- rbx (max_val)>
    call    bucket_index    ; <rax <- bucket(x)>
    inc     qword [r14 + rax * 8]           ; <ends[bucket] += 1>
    inc     r15
    jmp     .count_loop
.counted:

    ; Pass 2: prefix sums give the exclusive end of every bucket.
    mov     r15, 1                          ; <r15 = i = 1>
.prefix_loop:
    cmp     r15, r13
    jge     .prefixed
    mov     rax, [r14 + r15 * 8 - 8]        ; <rax <- ends[i - 1]>
    add     [r14 + r15 * 8], rax            ; <ends[i] <- ends[i] + rax>
    inc     r15
    jmp     .prefix_loop
.prefixed:

    ; Pass 3: place from the end of the input; each decrement of ends[i]
    ; hands out the last free cell of bucket i, so ends[i] ends up as its
    ; first cell.
    mov     r15, r13
    dec     r15                             ; <r15 = i = n - 1>
.place_loop:
    test    r15, r15
    js      .placed
    mov     r10, [r12 + Sequence.data]      ; <r10 <- arr.data>
    mov     rdi, [r10 + r15 * 8]            ; <rdi <- data[i] (x)>
    mov     rsi, r13                        ; <rsi <- r13 (n)>
    mov     rdx, rbx                        ; <rdx <- rbx (max_val)>
    call    bucket_index    ; <rax <- bucket(x)>
    dec     qword [r14 + rax * 8]           ; <ends[bucket] -= 1>
    mov     rcx, [r14 + rax * 8]            ; <rcx <- cell index>
    mov     r10, [r12 + Sequence.data]      ; <r10 <- arr.data>
    mov     rdx, [r10 + r15 * 8]            ; <rdx <- data[i] (x)>
    lea     r11, [r14 + r13 * 8]            ; <r11 <- cells>
    mov     [r11 + rcx * 8], rdx            ; <cells[cell] <- x>
    dec     r15
    jmp     .place_loop
.placed:

    ; Pass 4: insertion_sort every bucket. ends[i] is its first cell and
    ; ends[i + 1] its exclusive end; the last bucket ends at n.
    ; insertion_sort keeps r8, r9, r10 and r15 intact, which this loop uses.
    xor     r15d, r15d                      ; <r15 = i = 0>
.sort_loop:
    cmp     r15, r13
    jge     .sorted
    mov     r8, [r14 + r15 * 8]             ; <r8 <- ends[i] (first)>
    mov     r9, r13                         ; <r9 <- r13 (n)> last bucket end
    lea     r10, [r15 + 1]                  ; <r10 = i + 1>
    cmp     r10, r13
    jge     .last_bucket
    mov     r9, [r14 + r10 * 8]             ; <r9 <- ends[i + 1] (end)>
.last_bucket:
    sub     r9, r8                          ; <r9 = length of bucket i>
    cmp     r9, 1
    jbe     .next_bucket                    ; empty or single-cell bucket
    lea     rdi, [r14 + r13 * 8]            ; <rdi <- cells>
    lea     rdi, [rdi + r8 * 8]             ; <rdi <- cells + first>
    mov     rsi, r9                         ; <rsi <- r9 (length)>
    call    insertion_sort
.next_bucket:
    inc     r15
    jmp     .sort_loop
.sorted:

    ; Pass 5: the cells hold the buckets in order, so they already are the
    ; sorted sequence; copy them over the input data.
    mov     rdi, [r12 + Sequence.data]      ; <rdi <- arr.data> destination
    lea     rsi, [r14 + r13 * 8]            ; <rsi <- cells> source
    mov     rcx, r13                        ; <rcx <- r13 (n)> cells
    rep     movsq

    ; Release the mapping: the caller owns only the sequence and its data.
    mov     rdi, r14                        ; <rdi <- r14 (ends)> munmap address
    mov     rsi, r13                        ; <rsi <- r13 (n)>
    shl     rsi, 4                          ; <rsi = n * 16> munmap length
    mov     eax, 11                         ; <eax <- 11> syscall munmap
    syscall
.ready:
    mov     rax, r12                        ; <rax <- r12 (arr)> return value
    jmp     .epilogue
.failed:
    xor     eax, eax                        ; 0: the mapping failed
.epilogue:
    add     rsp, 8
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    ret

.absent:
    xor     eax, eax        ; 0: failure indicator
    ret

; maximum: largest value of a non-empty sequence (reference helper).
; Steps: 1) result = data[0]
;        2) for i = 1 .. length - 1: keep the larger value
;        3) return result
; Why: bucket_sort and radix_sort need the range of the data; the caller
; guarantees length >= 1, as the reference pseudocode states.
; Input: RDI - data pointer, RSI - length, >= 1
; Output: RAX - largest cell
maximum:
    mov rax, [rdi]       ; rax = data[0]
    mov rcx, 1
.maximum_loop:
    cmp rcx, rsi
    jge .maximum_done
    mov rdx, [rdi + rcx * 8]
    cmp rdx, rax
    jle .skip_update
    mov rax, rdx
.skip_update:
    inc rcx
    jmp .maximum_loop
.maximum_done:
    ret

; insertion_sort: in-place insertion with shifts (reference helper for the
; buckets, as in 05).
; Steps: 1) for i = 1 .. length - 1: key = data[i]; j = i - 1
;        2) while j >= 0 and data[j] > key: data[j + 1] = data[j]; j = j - 1
;        3) data[j + 1] = key
; Why: each bucket is ordered by the module's own code, not a library sort.
; Input: RDI - data pointer, RSI - length
; Output: none
insertion_sort:
    mov     rcx, 1                  ; <rcx = i = 1>
.sort_outer:
    cmp     rcx, rsi                ; i >= length?
    jge     .sort_done
    mov     rax, [rdi + rcx * 8]    ; <rax <- data[i] (key)>
    mov     rdx, rcx                ; <rdx = j = i>
.sort_inner:
    dec     rdx                     ; <rdx = j - 1>
    js      .insert_key             ; j < 0: insert at the front
    cmp     [rdi + rdx * 8], rax    ; data[j] > key?
    jle     .insert_key             ; no: insert after data[j]
    mov     r11, [rdi + rdx * 8]    ; <r11 <- data[j]>
    mov     [rdi + rdx * 8 + 8], r11 ; <data[j + 1] <- r11 (data[j])>
    jmp     .sort_inner
.insert_key:
    mov     [rdi + rdx * 8 + 8], rax ; <data[j + 1] <- rax (key)>
    inc     rcx
    jmp     .sort_outer
.sort_done:
    ret

; bucket_index: bucket of x, the reference formula
; floor(x * n / (max_val + 1)) in 0 .. n - 1.
; Steps: 1) x * n and max_val + 1 as mathematical integers
;        2) divide and return the quotient
; Why: 64-bit registers overflow on x * n and on max_val + 1; the
; implementation must avoid that across the common domain.
; Input: RDI - x, RSI - n, RDX - max_val
; Output: RAX - bucket index in 0 .. n - 1
bucket_index:
    mov     rcx, rdx        ; <rcx <- rdx (max_val)>
    inc     rcx             ; <rcx = max_val + 1> divisor
    mov     rax, rdi        ; <rax <- rdi (x)>
    mul     rsi             ; <rdx:rax = x * n> 128-bit product
    div     rcx             ; <rax = floor (x * n / (max_val + 1))>
    ret

; map_anon: anonymous mapping for the module's auxiliary sequences.
; Steps: fill the six argument registers of mmap (syscall 9) and issue it.
; Why: the buckets live outside the stack; a negative return is an errno, not
; an address, so callers test the sign of rax before using it and unmap with
; their own computed length.
; Input: RDI - bytes to map (the kernel rounds the length up to a page)
; Output: RAX - mapped address, or a negative errno
map_anon:
    mov     rsi, rdi        ; <rsi <- rdi (length)>
    xor     edi, edi        ; <rdi <- 0 (addr = NIL)>
    mov     rdx, 3          ; <rdx <- 3> PROT_READ | PROT_WRITE
    mov     r10, 0x22       ; <r10 <- 0x22> MAP_PRIVATE | MAP_ANONYMOUS
    mov     r8, -1          ; <r8 <- -1 (fd)> anonymous mapping
    xor     r9d, r9d        ; <r9 <- 0 (offset)>
    mov     eax, 9          ; <eax <- 9> syscall mmap
    syscall                 ; <rax <- mapped address, or -errno>
    ret

; Shell sort: insertion sort with halving gaps (gap = floor (gap / 2)),
; O(n^2) worst case, O(1) auxiliary and no copy: sorts the received sequence
; in place and returns the same Sequence *.
; Steps: 1) absent -> 0 (failure indicator, no exceptions)
;        2) n = size(arr); gap = div (n, 2)
;        3) while gap > 0:
;             for i = gap .. n - 1 (0-based, as in the pseudocode):
;               temp = arr[i]; j = i
;               while j >= gap and arr[j - gap] > temp:
;                 arr[j] = arr[j - gap]; j = j - gap
;               arr[j] = temp
;             gap = div (gap, 2)
;        4) the sequence is already sorted in place: return the same
;           Sequence *.
; Why: the contract returns the caller's sequence and its data sorted, so
; the gapped insertion works directly on arr.data and needs no auxiliary
; storage; halving the gap reaches 1, which is the final full insertion.
; Input: RDI - Sequence * (absent when 0)
; Output: RAX - the same Sequence *, sorted
;         RAX - 0 when the descriptor is absent
shell_sort:
    test    rdi, rdi        ; <rdi = arr> absent?
    jz      .absent

    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15

    mov     r12, rdi                        ; <r12 <- rdi (arr)>
    mov     r13, [r12 + Sequence.length]    ; <r13 <- arr.length (n)>
    cmp     r13, 1
    jbe     .ready          ; n <= 1: the input already is the answer

    mov     r14, [r12 + Sequence.data]      ; <r14 <- arr.data>
    mov     r15, r13                        ; <r15 = gap>
    shr     r15, 1                          ; <r15 = n / 2>

.gap_loop:
    test    r15, r15
    jz      .ready          ; gap = 0: every pass is done
    mov     rbx, r15                        ; <rbx = i = gap>
.i_loop:
    cmp     rbx, r13
    jge     .next_gap       ; i >= n: halve the gap
    mov     rax, [r14 + rbx * 8]            ; <rax <- arr[i] (temp)>
    mov     rcx, rbx                        ; <rcx = j = i>
.while_loop:
    cmp     rcx, r15
    jb      .insert         ; j < gap: temp stays at arr[j]
    mov     r8, rcx                         ; <r8 = j>
    sub     r8, r15                         ; <r8 = j - gap>
    mov     rdx, [r14 + r8 * 8]             ; <rdx <- arr[j - gap]>
    cmp     rdx, rax
    jle     .insert         ; arr[j - gap] <= temp: arr[j] is its place
    mov     [r14 + rcx * 8], rdx            ; <arr[j] <- rdx (arr[j - gap])>
    mov     rcx, r8                         ; <rcx = j - gap>
    jmp     .while_loop
.insert:
    mov     [r14 + rcx * 8], rax            ; <arr[j] <- rax (temp)>
    inc     rbx
    jmp     .i_loop
.next_gap:
    shr     r15, 1                          ; <r15 = gap / 2>
    jmp     .gap_loop

.ready:
    mov     rax, r12        ; <rax <- r12 (arr)> return value
.epilogue:
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

.absent:
    xor     eax, eax        ; 0: failure indicator
    ret

; Counting sort: cumulative count table of size k = max_val + 1 and stable
; placement read from right to left; Theta(n + k) for n >= 2.
; Steps: 1) absent -> 0 (failure indicator, no exceptions)
;        2) n = size(arr); n <= 1 -> return arr
;        3) max_val = maximum(data, n)
;        4) count = max_val + 1 counters at 0 (auxiliary table of size k)
;        5) for x in arr: count[x] += 1
;        6) for i = 1 .. max_val: count[i] += count[i - 1]; the prefix sums
;           are the exclusive end of every group
;        7) for i = n - 1 down to 0, to stay stable:
;             output[count[arr[i]] - 1] = arr[i]; count[arr[i]] -= 1
;        8) the output goes back into the received sequence: the contract
;           sorts in place and returns the same Sequence *.
; Why: the counters and the output are auxiliary, so the copy back happens
; once the placement is complete; the table is size k, proportional to the
; maximum, so it lives outside the stack and its arithmetic must not overflow.
; Input: RDI - Sequence * (absent when 0)
; Output: RAX - the same Sequence *, sorted
;         RAX - 0 when the descriptor is absent
counting_sort:
    test    rdi, rdi        ; <rdi = arr> absent?
    jz      .absent

    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15

    mov     r12, rdi                        ; <r12 <- rdi (arr)>
    mov     r13, [r12 + Sequence.length]    ; <r13 <- arr.length (n)>
    cmp     r13, 1
    jbe     .ready          ; n <= 1: the input already is the answer

    mov     rdi, [r12 + Sequence.data]      ; <rdi <- arr.data>
    mov     rsi, r13                        ; <rsi <- r13 (n)>
    call    maximum                         ; <rax <- max_val>

    lea     r15, [rax + 1]                  ; <r15 = max_val + 1 (k)>
    ; One mapping holds the work of the reference: k counters followed by
    ; n cells that receive the stable placement.
    mov     rdi, r15                        ; <rdi <- r15 (k)>
    add     rdi, r13                        ; <rdi = k + n> counters and cells
    jc      .failed         ; carry: the size does not fit in 64 bits
    mov     rax, rdi
    shr     rax, 61
    jnz     .failed         ; more than 2^61 cells: the byte count overflows
    shl     rdi, 3                          ; <rdi = (k + n) * 8> bytes
    call    map_anon        ; <rax <- mapped address, or -errno>
    test    rax, rax
    js      .failed         ; negative: the mapping failed, 0 is the answer
    mov     r14, rax                        ; <r14 <- rax (count)>
    lea     r11, [r14 + r15 * 8]            ; <r11 <- cells = count + k>

    ; count[0 .. k-1] = 0: no key has been seen yet.
    mov     rdi, r14                        ; <rdi <- r14 (count)>
    mov     rcx, r15                        ; <rcx <- r15 (k)>
    xor     eax, eax                        ; <rax = 0>
    rep     stosq

    ; Pass 1: frequencies of every key; count[x] is the counter of key x.
    mov     r10, [r12 + Sequence.data]      ; <r10 <- arr.data>
    xor     rcx, rcx                        ; <rcx = i = 0>
.count_loop:
    cmp     rcx, r13
    jge     .counted
    mov     rdx, [r10 + rcx * 8]            ; <rdx <- arr[i] (x)>
    inc     qword [r14 + rdx * 8]           ; <count[x] += 1>
    inc     rcx
    jmp     .count_loop
.counted:

    ; Pass 2: prefix sums; count[i] is the exclusive end of group i.
    mov     rcx, 1                          ; <rcx = i = 1>
.prefix_loop:
    cmp     rcx, r15
    jge     .prefixed
    mov     rax, [r14 + rcx * 8 - 8]        ; <rax <- count[i - 1]>
    add     [r14 + rcx * 8], rax            ; <count[i] <- count[i] + rax>
    inc     rcx
    jmp     .prefix_loop
.prefixed:

    ; Pass 3: place from the end of the input, so equal keys keep their
    ; order; the cells are written, the input is only read.
    mov     rcx, r13
    dec     rcx                             ; <rcx = i = n - 1>
.place_loop:
    test    rcx, rcx
    js      .placed
    mov     r10, [r12 + Sequence.data]      ; <r10 <- arr.data>
    mov     rdx, [r10 + rcx * 8]            ; <rdx <- arr[i] (x)>
    dec     qword [r14 + rdx * 8]           ; <count[x] -= 1>
    mov     rax, [r14 + rdx * 8]            ; <rax <- cell index>
    mov     [r11 + rax * 8], rdx            ; <cells[cell] <- x>
    dec     rcx
    jmp     .place_loop
.placed:

    ; Pass 4: the cells already are the sorted sequence; copy them over the
    ; input data, since the contract sorts in place.
    mov     rdi, [r12 + Sequence.data]      ; <rdi <- arr.data> destination
    mov     rsi, r11                        ; <rsi <- r11 (cells)> source
    mov     rcx, r13                        ; <rcx <- r13 (n)> cells
    rep     movsq

    ; Release the mapping: the caller owns only the sequence and its data.
    mov     rdi, r14                        ; <rdi <- r14 (count)> munmap addr
    mov     rsi, r15                        ; <rsi <- r15 (k)>
    add     rsi, r13                        ; <rsi = k + n>
    shl     rsi, 3                          ; <rsi = (k + n) * 8> length
    mov     eax, 11                         ; <eax <- 11> syscall munmap
    syscall
.ready:
    mov     rax, r12                        ; <rax <- r12 (arr)> return value
    jmp     .epilogue
.failed:
    xor     eax, eax        ; 0: the table does not fit or the mapping failed
.epilogue:
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

.absent:
    xor     eax, eax        ; 0: failure indicator
    ret

; Radix sort: stable counting sort per digit, LSD (least significant digit
; first), base 10; O(n + d (n + b)) with d passes and b = 10.
; Steps: 1) absent -> 0 (failure indicator, no exceptions)
;        2) n = size(arr); n <= 1 -> return arr
;        3) max_val = maximum(data, n); exp = 1
;        4) while div (max_val, exp) > 0:
;             one counting_sort_by_digit pass with the current exp;
;             if exp > div (max_val, 10) stop;
;             exp = exp * 10
;        5) the sequence is already sorted in place: return the same
;           Sequence *.
; Why: the contract returns the caller's sequence and its data sorted, so
; each LSD pass reads and writes the input through the buffer its helper
; receives; every pass must be stable, and the decimal power stops before
; overflowing 64 bits.
; Input: RDI - Sequence * (absent when 0)
; Output: RAX - the same Sequence *, sorted
;         RAX - 0 when the descriptor is absent
radix_sort:
    test    rdi, rdi        ; <rdi = arr> absent?
    jz      .absent

    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    sub     rsp, 16         ; [rsp] = buffer, [rsp + 8] = exp; rsp % 16 == 0

    mov     r12, rdi                        ; <r12 <- rdi (arr)>
    mov     r13, [r12 + Sequence.length]    ; <r13 <- arr.length (n)>
    cmp     r13, 1
    jbe     .ready          ; n <= 1: the input already is the answer

    mov     rdi, [r12 + Sequence.data]      ; <rdi <- arr.data>
    mov     rsi, r13                        ; <rsi <- r13 (n)>
    call    maximum         ; <rax <- max_val>
    mov     rbx, rax                        ; <rbx <- rax (max_val)>

    ; The pass buffer is auxiliary: every pass reads one side and writes the
    ; other, so it alternates with the caller's data and only one mapping is
    ; needed.
    mov     rdi, r13                        ; <rdi <- r13 (n)>
    shl     rdi, 3                          ; <rdi = n * 8> bytes
    call    map_anon        ; <rax <- mapped address, or -errno>
    test    rax, rax
    js      .failed         ; negative: the mapping failed, 0 is the answer
    mov     [rsp], rax                      ; <buffer <- rax>
    mov     r14, [r12 + Sequence.data]      ; <r14 <- arr.data> source
    mov     r15, rax                        ; <r15 <- rax (buffer)> destination
    mov     qword [rsp + 8], 1              ; <exp = 1>

.check_condition:
    ; while div (max_val, exp) > 0
    mov     rcx, [rsp + 8]                  ; <rcx <- exp>
    mov     rax, rbx                        ; <rax <- rbx (max_val)>
    xor     edx, edx
    div     rcx             ; <rax = max_val / exp>
    test    rax, rax
    jz      .done_passes
    ; one stable pass by the current digit position
    mov     rdx, rcx                        ; <rdx <- rcx (exp)>
    mov     rdi, r14                        ; <rdi <- r14 (source)>
    mov     rsi, r13                        ; <rsi <- r13 (n)>
    mov     rcx, r15                        ; <rcx <- r15 (destination)>
    call    counting_sort_by_digit
    xchg    r14, r15                        ; the destination holds the result
    ; if exp > div (max_val, 10): stop before exp * 10 can overflow
    mov     rax, rbx                        ; <rax <- rbx (max_val)>
    xor     edx, edx
    mov     r8, 10
    div     r8              ; <rax = max_val / 10>
    mov     rcx, [rsp + 8]                  ; <rcx <- exp>
    cmp     rcx, rax
    ja      .done_passes
    imul    rcx, rcx, 10                    ; <rcx = exp * 10>
    mov     [rsp + 8], rcx                  ; <exp <- rcx>
    jmp     .check_condition
.done_passes:

    ; The result is in r14; the contract wants it in the caller's data.
    mov     rdi, [r12 + Sequence.data]      ; <rdi <- arr.data> destination
    cmp     r14, rdi
    je      .release
    mov     rsi, r14                        ; <rsi <- r14 (result)> source
    mov     rcx, r13                        ; <rcx <- r13 (n)> cells
    rep     movsq
.release:
    mov     rdi, [rsp]                      ; <rdi <- buffer> munmap address
    mov     rsi, r13                        ; <rsi <- r13 (n)>
    shl     rsi, 3                          ; <rsi = n * 8> munmap length
    mov     eax, 11                         ; <eax <- 11> syscall munmap
    syscall
.ready:
    mov     rax, r12                        ; <rax <- r12 (arr)> return value
    jmp     .epilogue
.failed:
    xor     eax, eax        ; 0: the mapping failed
.epilogue:
    add     rsp, 16
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

.absent:
    xor     eax, eax        ; 0: failure indicator
    ret

; counting_sort_by_digit: one stable counting pass by the digit
; div (x, exp) mod 10, with a table of 10 counters (reference helper).
; Steps: 1) count = 10 counters at 0; output = sequence of size(arr)
;        2) for x in arr: digit = div (x, exp) mod 10; count[digit] += 1
;        3) for i = 1 to 9: count[i] += count[i - 1]
;        4) for i = size(arr) - 1 down to 0, to stay stable:
;             digit = div (arr[i], exp) mod 10
;             output[count[digit] - 1] = arr[i]; count[digit] -= 1
;        5) the output buffer is complete; nothing is returned.
; Why: each LSD pass must be stable, and the caller provides the buffer, so
; the pass needs no mapping of its own beyond its 10 counters.
; Input: RDI - data pointer, RSI - length, RDX - exp, RCX - output buffer
; Output: none
counting_sort_by_digit:
    sub     rsp, 80         ; 10 counters of 8 bytes
    mov     r10, rdx                        ; <r10 <- rdx (exp)>

    ; count[0 .. 9] = 0
    xor     eax, eax                        ; <rax = 0>
    mov     r8, rsp                         ; <r8 <- rsp (count)>
    mov     r9d, 10                         ; <r9 = 10>
.zero_counters:
    mov     [r8], rax
    add     r8, 8
    dec     r9
    jnz     .zero_counters

    ; Pass 1: frequencies of every digit div (x, exp) mod 10.
    xor     r8, r8                          ; <r8 = i = 0>
.count_loop:
    cmp     r8, rsi
    jge     .counted
    mov     rax, [rdi + r8 * 8]             ; <rax <- data[i] (x)>
    xor     edx, edx
    div     r10             ; <rax = x / exp>
    xor     edx, edx
    mov     r9, 10
    div     r9              ; <rdx = digit = (x / exp) mod 10>
    inc     qword [rsp + rdx * 8]           ; <count[digit] += 1>
    inc     r8
    jmp     .count_loop
.counted:

    ; Pass 2: prefix sums; count[i] is the exclusive end of group i.
    mov     r8, 1                           ; <r8 = i = 1>
.prefix_loop:
    cmp     r8, 10
    jge     .prefixed
    mov     rax, [rsp + r8 * 8 - 8]         ; <rax <- count[i - 1]>
    add     [rsp + r8 * 8], rax             ; <count[i] <- count[i] + rax>
    inc     r8
    jmp     .prefix_loop
.prefixed:

    ; Pass 3: place from the end of the input, so equal digits keep order.
    mov     r8, rsi
    dec     r8                              ; <r8 = i = n - 1>
.place_loop:
    test    r8, r8
    js      .placed
    mov     rax, [rdi + r8 * 8]             ; <rax <- data[i] (x)>
    xor     edx, edx
    div     r10             ; <rax = x / exp>
    xor     edx, edx
    mov     r9, 10
    div     r9              ; <rdx = digit>
    dec     qword [rsp + rdx * 8]           ; <count[digit] -= 1>
    mov     rax, [rsp + rdx * 8]            ; <rax <- slot>
    mov     r9, [rdi + r8 * 8]              ; <r9 <- data[i] (x)>
    mov     [rcx + rax * 8], r9             ; <output[slot] <- x>
    dec     r8
    jmp     .place_loop
.placed:
    add     rsp, 80
    ret

section .note.GNU-stack noalloc noexec nowrite progbits

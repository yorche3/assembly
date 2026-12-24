# Distributed Sort — Assembly (NASM x86-64)

Implementación de la especificación [09 — Distributed Sort](https://github.com/yorche3/programming_languages/blob/main/docs/core/algorithms/09_Distributed_Sort.md) en **NASM x86-64** para Linux (ABI System V), con un enfoque manual y minimalista. Implementa `counting_sort`, `radix_sort`, `bucket_sort` y `shell_sort` sobre secuencias de enteros no negativos; se compila con `make` (NASM + `ld`) y se prueba con un marco de pruebas casero, porque NASM no tiene framework de pruebas propio.

Implementation of the [09 — Distributed Sort](https://github.com/yorche3/programming_languages/blob/main/docs/core/algorithms/09_Distributed_Sort.md) specification in **NASM x86-64** for Linux (System V ABI), with a manual and minimalist approach. It implements `counting_sort`, `radix_sort`, `bucket_sort` and `shell_sort` over sequences of non-negative integers; it is built with `make` (NASM + `ld`) and tested with a homemade harness, because NASM has no native test framework.

---

## 📂 Archivos y estructura / Files & Structure

| Archivo / Directory | Propósito / Purpose |
|---|---|
| [`src/distributed_sort.inc`](src/distributed_sort.inc) | **Contrato compartido**: `struc Sequence` (`data`, `length`) y las firmas de las cuatro operaciones / **Shared contract**: `struc Sequence` (`data`, `length`) and the four operation signatures |
| [`src/distributed_sort.asm`](src/distributed_sort.asm) | Implementación de las cuatro operaciones y sus helpers internos (`maximum`, `insertion_sort`, `bucket_index`, `map_anon`, `counting_sort_by_digit`) / Implementation of the four operations and their internal helpers |
| [`test/distributed_sort_tests.asm`](test/distributed_sort_tests.asm) | Casos de la especificación para las cuatro operaciones y función `run_distributed_sort_tests` / Specification cases for the four operations and the `run_distributed_sort_tests` function |
| [`test/run_tests.asm`](test/run_tests.asm) | Punto de entrada (`_start`): ejecuta la suite, imprime el resumen y sale con el número de fallos / Entry point (`_start`): runs the suite, prints the summary and exits with the failure count |
| [`test/test_utils.asm`](test/test_utils.asm) | Utilidades compartidas: `print_string`, `print_number`, contadores y `print_summary` / Shared utilities: `print_string`, `print_number`, counters and `print_summary` |
| [`test/test_macros.inc`](test/test_macros.inc) | Macros `sort_case`, `absent_case` y `report_result` / Macros `sort_case`, `absent_case` and `report_result` |
| [`Makefile`](Makefile) | Compilación (`make`, `make build`, `make run`, `make clean`) / Build (`make`, `make build`, `make run`, `make clean`) |
| [`.gitignore`](.gitignore) | Ignora `obj/`, `test/run_tests` y `test/run_tests.exe` / Ignores `obj/`, `test/run_tests` and `test/run_tests.exe` |

**ES:** El layout **se desvía** de «Ubicación esperada» de la especificación en dos puntos, justificados en _Adaptaciones idiomáticas_: la extensión es `.asm` (con `.inc` para el contrato), y el fichero de casos se llama `distributed_sort_tests.asm` con un `test_utils.asm` y un `test_macros.inc` de apoyo.

**EN:** The layout **deviates** from the specification's "Expected Location" in two points, justified under _Idiomatic adaptations_: the extension is `.asm` (with a `.inc` for the contract), and the cases file is named `distributed_sort_tests.asm`, supported by `test_utils.asm` and `test_macros.inc`.

## 🛠️ Enfoque y construcción / Approach & Build

**ES:** No se usa generador de proyecto: el `Makefile` y el `.gitignore` son ficheros escritos a mano. No enlaza con libc; el programa es un `_start` con syscalls directas, por lo que la memoria auxiliar se pide con `mmap` y se devuelve con `munmap`. Cada `.asm` de `src/` y de `test/` se ensambla a un objeto propio, y el enlace se hace con `ld -m elf_x86_64`.

**EN:** The project was created by hand: the `Makefile` and `.gitignore` were written without a generator. It does not link libc; the program is a `_start` with direct syscalls, so auxiliary memory is requested with `mmap` and returned with `munmap`. Each `.asm` in `src/` and `test/` is assembled into its own object, and linking uses `ld -m elf_x86_64`.

### Convención de llamada / Calling Convention

**ES:** Cada operación recibe `rdi = Sequence *` y devuelve en `rax` el **mismo** `Sequence *` (ordenado in place) o `0` si la entrada es ausente. Se preservan `rbx`, `r12`–`r15` y `rbp` (con `push`/`pop`). `syscall` destruye `rcx` y `r11`, y el código no los usa tras una llamada al sistema.

**EN:** Each operation takes `rdi = Sequence *` and returns in `rax` the **same** `Sequence *` (sorted in place) or `0` when the input is absent. `rbx`, `r12`–`r15` and `rbp` are preserved (with `push`/`pop`). `syscall` clobbers `rcx` and `r11`, and the code does not use them after a system call.

---

## 📄 Configuración clave / Key Configuration

| Archivo / File | Qué aporta / What it provides |
|---|---|
| `Makefile` | `ASMFLAGS ?= -f elf64 -g -F dwarf -I$(SRC_DIR)/ -I$(TEST_DIR)/`: las dos rutas de inclusión resuelven `%include "distributed_sort.inc"` y `%include "test_macros.inc"` / The two include paths resolve `%include "distributed_sort.inc"` and `%include "test_macros.inc"` |
| `Makefile` | `SRC_FILES := $(wildcard $(SRC_DIR)/*.asm)` y `TEST_FILES` excluye `run_tests.asm`: cada `.asm` es una unidad de traducción, sin listar ficheros a mano / Each `.asm` is a translation unit; no files are listed by hand |
| `Makefile` | `LDFLAGS ?= -m elf_x86_64`; el objetivo `$(TARGET)` es `test/run_tests` / The `$(TARGET)` target is `test/run_tests` |
| `Makefile` | `build` falla con un mensaje explícito si falta `test/run_tests.asm` o `src/*.asm` / `build` fails with an explicit message when `test/run_tests.asm` or `src/*.asm` is missing |
| `.gitignore` | Excluye los objetos y los ejecutables generados / Excludes generated objects and executables |

## 🚀 Compilación y ejecución / Build & Run

```bash
make clean
make
```

**Salida real / Actual output:**

```text
nasm -f elf64 -g -F dwarf -Isrc/ -Itest/ src/distributed_sort.asm -o obj/src_distributed_sort.o
nasm -f elf64 -g -F dwarf -Isrc/ -Itest/ test/distributed_sort_tests.asm -o obj/test_distributed_sort_tests.o
nasm -f elf64 -g -F dwarf -Isrc/ -Itest/ test/test_utils.asm -o obj/test_test_utils.o
nasm -f elf64 -g -F dwarf -Isrc/ -Itest/ test/run_tests.asm -o obj/test_run_tests.o
ld -m elf_x86_64 obj/src_distributed_sort.o obj/test_distributed_sort_tests.o obj/test_test_utils.o obj/test_run_tests.o -o test/run_tests
=== Distributed Sort Module Tests ===

=== Distributed Sort Tests ===
  PASSED: counting_sort standard input sorts
  PASSED: radix_sort standard input sorts
  PASSED: shell_sort standard input sorts
  PASSED: counting_sort zeros and one sorts
  PASSED: bucket_sort standard input sorts
  PASSED: bucket_sort equal values stay equal
  PASSED: bucket_sort sparse values sorts
  PASSED: bucket_sort duplicates and wide range sorts
  PASSED: radix_sort duplicates and wide range sorts
  PASSED: radix_sort digit passes sort
  PASSED: radix_sort zeros stay zeros
  PASSED: shell_sort halving gaps sorts
  PASSED: counting_sort empty sequence stays empty
  PASSED: radix_sort empty sequence stays empty
  PASSED: bucket_sort empty sequence stays empty
  PASSED: shell_sort empty sequence stays empty
  PASSED: counting_sort single element stays
  PASSED: radix_sort single element stays
  PASSED: bucket_sort single element stays
  PASSED: shell_sort single element stays
  PASSED: counting_sort mixed duplicates sorts
  PASSED: radix_sort mixed duplicates sorts
  PASSED: bucket_sort mixed duplicates sorts
  PASSED: shell_sort mixed duplicates sorts
  PASSED: counting_sort absent input returns failure indicator
  PASSED: radix_sort absent input returns failure indicator
  PASSED: bucket_sort absent input returns failure indicator
  PASSED: shell_sort absent input returns failure indicator

tests run 28
passed 28
failed 0
```

**ES:** Salida copiada de la última ejecución real (`make clean && make`), sin editar. Código de salida `0`. Sin `-w+all` la compilación no emitió avisos; `nasm -Wall -w+all` sobre `src/` y `test/` tampoco emitió ninguno.

**EN:** Output copied from the last real run (`make clean && make`), unedited. Exit code `0`. Compilation emitted no warnings; `nasm -Wall -w+all` over `src/` and `test/` emitted none either.

---

## 🧠 Algoritmos y operaciones / Algorithms & Operations

### Representación / Representation

**ES:** Una secuencia es un `Sequence` con un puntero `data` a `length` enteros de 64 bits en el dominio no negativo; una secuencia válida tiene dirección no nula aunque `length` sea `0`. La **ausencia** es el puntero `0` (`Sequence * = NULL`). Los valores se comparan con instrucciones con signo (`jle`, `cmp`), así que el dominio útil es `0 … 2^63 − 1`.

**EN:** A sequence is a `Sequence` with a `data` pointer to `length` 64-bit integers in the non-negative domain; a valid sequence has a nonzero address even when `length` is `0`. **Absence** is the pointer `0` (`Sequence * = NULL`). Values are compared with signed instructions (`jle`, `cmp`), so the useful domain is `0 … 2^63 − 1`.

| Operación / Operation | Entrada → salida / Input → output | Complejidad / Complexity | Notas / Notes |
|---|---|---|---|
| `counting_sort` | `Sequence * → Sequence *` (misma dirección, ordenada in place; o `0`) | Tiempo `Θ(n + k)`, `k = max + 1`; auxiliar `O(n + k)` / Time `Θ(n + k)`, `k = max + 1`; auxiliary `O(n + k)` | Tabla de `k` contadores y `n` celdas en una sola `mmap` de `(k + n) · 8` bytes; colocación estable de derecha a izquierda; la salida se copia sobre `data` / One `mmap` of `(k + n) · 8` bytes holds `k` counters and `n` cells; stable right-to-left placement; the output is copied over `data` |
| `radix_sort` | `Sequence * → Sequence *` (o `0`) | Tiempo `Θ(n + d(n + 10))` con `d` pasadas (`Θ(d(n + 10))` si `d ≥ 1`); auxiliar `O(n + 10)` / Time `Θ(n + d(n + 10))` with `d` passes; auxiliary `O(n + 10)` | LSD base 10; un buffer de `n` celdas que alterna con `data`; si el número de pasadas es impar, se copia el resultado a `data` / LSD base 10; one buffer of `n` cells alternates with `data`; with an odd number of passes the result is copied to `data` |
| `bucket_sort` | `Sequence * → Sequence *` (o `0`) | Peor caso `O(n²)`; `O(n + Σnᵢ²)` por distribución; auxiliar `O(n)` / Worst case `O(n²)`; `O(n + Σnᵢ²)` by distribution; auxiliary `O(n)` | `n` cubetas con `floor(x · n / (max + 1))` calculado en 128 bits; inserción propia por cubeta; un `mmap` de `2n` celdas (conteos/posiciones y resultado) / `n` buckets with `floor(x · n / (max + 1))` computed in 128 bits; own insertion per bucket; one `mmap` of `2n` cells (counts/positions and result) |
| `shell_sort` | `Sequence * → Sequence *` (o `0`) | Peor caso `O(n²)`; auxiliar `O(1)` / Worst case `O(n²)`; auxiliary `O(1)` | Brechas `n/2, n/4, …, 1`; trabaja directamente sobre `data`, sin copia ni `mmap` / Gaps `n/2, n/4, …, 1`; works directly on `data`, with no copy and no `mmap` |

**ES:** Las cuatro operaciones **ordenan el `data` del llamador en su lugar** y devuelven el mismo `Sequence *`: el llamador conserva la propiedad de la secuencia y de sus datos. Todas las tablas auxiliares se liberan antes de volver. Ningún caso sale por excepción: la ausencia y los fallos de memoria devuelven `0`.

**EN:** All four operations **sort the caller's `data` in place** and return the same `Sequence *`: the caller keeps ownership of the sequence and its data. All auxiliary tables are released before returning. No case raises an exception: absence and memory failures return `0`.

### Idea, invariante y terminación / Idea, invariant and termination

**Counting.** ES: cuenta cuántas veces aparece cada clave, convierte los conteos en finales exclusivos de cada grupo y coloca cada elemento desde el final de la entrada, decrementando su posición; así los iguales conservan su orden (estabilidad). EN: it counts each key, turns counts into each group's exclusive end, and places each element from the end of the input, decrementing its position; equal keys keep their order (stability).
- *Invariante / Invariant:* tras colocar `x_{i}…x_{n-1}`, cada grupo `v` ocupa las posiciones libres que le quedan a la izquierda de su final. / After placing `x_i…x_{n-1}`, each group `v` occupies the free positions left of its end.
- *Terminación / Termination:* el bucle de colocación baja `i` de `n-1` a `0`; los bucles de conteo y de acumulados recorren `n` y `k-1` posiciones. / The placement loop decreases `i` from `n-1` to `0`; counting and prefix loops traverse `n` and `k-1` positions.
- *Coste / Cost:* `Θ(n + k)` en todos los casos; `k` determina el tamaño de la tabla, de ahí la `mmap` de `(k + n) · 8` bytes.

*Ejemplo / Example:* entrada `[2, 0, 2, 1]`, `k = 3`. Conteos `[1, 1, 2]`; acumulados `[1, 2, 4]`. Colocación de derecha a izquierda: `1 → cell[1]`, `2 → cell[3]`, `0 → cell[0]`, `2 → cell[2]`. Resultado `[0, 1, 2, 2]`. Los dos `2` se colocan en orden inverso de aparición (el segundo primero), y como el entero es el mismo, su orden solo se razona, no se observa.

**Radix LSD.** ES: ordena por dígitos, del menos al más significativo, aplicando una pasada de conteo estable por cada dígito. La estabilidad de cada pasada garantiza que el orden de un dígito anterior sobreviva a los posteriores. EN: it sorts by digits from least to most significant, applying one stable counting pass per digit; each pass's stability keeps earlier digit order through later passes.
- *Invariante / Invariant:* tras la pasada con `exp`, la secuencia está ordenada por el número formado por los dígitos `0 … log10(exp)`. / After the pass with `exp`, the sequence is ordered by the number formed by digits `0 … log10(exp)`.
- *Terminación / Termination:* `exp` crece por `×10` y el bucle para cuando `max / exp = 0`, o cuando `exp > max / 10` (evita desbordar `exp · 10`). / `exp` grows by `×10` and the loop stops when `max / exp = 0`, or when `exp > max / 10` (avoids overflowing `exp · 10`).
- *Coste / Cost:* `d` pasadas de `Θ(n + 10)`, más la búsqueda del máximo `Θ(n)`.

*Ejemplo / Example:* `[21, 12, 11]`, `max = 21`. Pasada `exp = 1` (unidades): `[21, 11, 12]`. Pasada `exp = 10` (decenas): `[11, 12, 21]`. Tras la segunda, `exp = 10 > 21 / 10 = 2` detiene el bucle: `d = 2`.

**Bucket.** ES: reparte los valores en `n` intervalos iguales por `floor(x · n / (max + 1))`, ordena cada cubeta con inserción propia y las concatena. Los intervalos están ordenados, así que la concatenación ya es ordenada. EN: it distributes values into `n` equal intervals by `floor(x · n / (max + 1))`, sorts each bucket with its own insertion sort, and concatenates them; intervals are ordered, so concatenation is already sorted.
- *Invariante / Invariant:* cada valor está en la cubeta de su intervalo, y al terminar cada cubeta está ordenada por inserción. / Each value sits in the bucket of its interval, and at the end each bucket is sorted by insertion.
- *Terminación / Termination:* la distribución recorre `n` valores una vez; cada inserción recorre a lo sumo el tamaño de su cubeta.
- *Coste / Cost:* `Θ(n)` de distribución más `Σ O(nᵢ²)` de inserciones: en el peor caso todos los valores caen en una cubeta en orden inverso, `O(n²)`.

*Ejemplo / Example:* `[8, 2, 4, 1]`, `n = 4`, `max = 8`. Índices: `8 → 3`, `2 → 0`, `4 → 1`, `1 → 0`. Cubetas: `0: [2, 1] → [1, 2]`, `1: [4]`, `2: []`, `3: [8]`. Concatenación `[1, 2, 4, 8]`.

**Shell.** ES: inserción con brechas. Cada pasada ordena por inserción las subsecuencias separadas por `gap`; con brecha `1` la última pasada es una inserción completa. La brecha se reduce por mitades. EN: gapped insertion. Each pass insertion-sorts the subsequences separated by `gap`; with gap `1` the last pass is a full insertion. The gap is halved each time.
- *Invariante / Invariant:* tras cada pasada, cada subsecuencia de paso `gap` está ordenada. / After each pass, every subsequence with step `gap` is sorted.
- *Terminación / Termination:* la brecha se divide por dos hasta `0`; cada pasada recorre `n - gap` posiciones.
- *Coste / Cost:* peor caso `O(n²)` con esta secuencia de brechas; no comparte cotas con otras secuencias. Shell no es estable.

*Ejemplo / Example:* `[12, 34, 54, 2, 3]`, `gap = 2` → `[3, 2, 12, 34, 54]`; `gap = 1` → `[2, 3, 12, 34, 54]`. Con `gap = 2` el valor `3`, que empieza en la posición 4, salta dos veces hacia atrás de dos en dos hasta la posición 0.

### Notas de dominio / Domain notes

**ES:** Los cálculos `max + 1`, `x · n`, `exp · 10` y `k + n` se hacen sin desbordar: `max + 1` cabe porque `max ≤ 2^63 − 1`; `x · n` usa `mul` (128 bits) y el cociente cabe en 64 bits porque `x ≤ max`; `exp` se detiene antes de `exp · 10`; y `counting_sort` rechaza con `0` tamaños cuyo número de bytes no cabe en 64 bits. Los negativos están fuera del dominio y **no se comprueban**.

**EN:** The computations `max + 1`, `x · n`, `exp · 10` and `k + n` do not overflow: `max + 1` fits because `max ≤ 2^63 − 1`; `x · n` uses `mul` (128 bits) and the quotient fits in 64 bits because `x ≤ max`; `exp` stops before `exp · 10`; and `counting_sort` returns `0` for sizes whose byte count does not fit in 64 bits. Negatives are outside the domain and are **not checked**.

---

## 🧩 Decisiones de diseño / Design decisions

| Decisión / Decision | Alternativa considerada / Alternative | Razón / Reason |
|---|---|---|
| Ordenar in place y devolver el mismo `Sequence *` | Devolver una secuencia nueva de salida | La especificación admite in-place si conserva el contrato; evita una asignación de `n` celdas en el llamador y deja la propiedad clara. Counting, Bucket y Radix pagan una copia final de `n` celdas (en Radix, solo con pasadas impares) |
| Auxiliares con `mmap`/`munmap`, de tamaño por llamada | Un `.bss` de tamaño fijo, o la pila | Un `.bss` fijaría un límite de capacidad arbitrario, que la especificación no pide; la pila no escala con `k`. `mmap` no requiere libc |
| Un solo `Sequence` en un `.inc` compartido | Pasar puntero y longitud por separado en cada función | Fuentes y pruebas comparten el mismo `struc`, así no se desincronizan. Un único registro de entrada simplifica la convención |
| Shell sin copia | Copiar la secuencia para ordenar fuera de ella | `O(1)` auxiliar es la propiedad del algoritmo; una copia la añadiría. Cumple el contrato in place |
| Una suite con un grupo por operación en un solo fichero | Un fichero de pruebas por algoritmo | Los casos comparten el helper `check_sort`; separar ficheros duplicaría el andamiaje sin aportar aislamiento: cada caso ya copia su entrada |

## 🔀 Adaptaciones idiomáticas / Idiomatic adaptations

| Especificación / Specification | Adaptación / Adaptation | Justificación / Justification |
|---|---|---|
| `distributed_sort.bucket_sort` (notación `módulo.algoritmo`) | Etiquetas globales `counting_sort`, `radix_sort`, `bucket_sort`, `shell_sort` | NASM no tiene espacios de nombres; la notación de la especificación es conceptual y la cabecera no crea espacio de nombres para el enlazador. Se conserva el nombre de la operación |
| `arr` como secuencia indexable | `Sequence *` con `data` y `length` (`struc` en `.inc`) | Assembly no tiene secuencias con longitud; el par puntero + longitud es la representación explícita del contrato |
| Ordenar la secuencia y devolverla (`return output`) | Ordena `arr.data` in place y devuelve el mismo `Sequence *` | La especificación admite una modificación in-place que conserve el contrato. Counting, Bucket y Radix escriben el resultado en un buffer y lo copian sobre `data` |
| `sequence(k, 0)`, `sequence(n)` auxiliares | Bloques de `mmap` anónimo liberados con `munmap` | Sin libc ni heap de runtime, la memoria auxiliar se pide con la syscall `mmap` (9) y se devuelve con `munmap` (11) antes de volver |
| `null` → indicador de fallo (`-1` cuando el tipo lo permite) | Puntero `0` (`NULL`) como indicador, en `rax` | Un `Sequence *` no admite `-1` como valor distinguible de un puntero: `0` es el nulo de x86-64 y nunca es una dirección válida |
| Sin fallo de memoria en el pseudocódigo | `mmap` fallido o tamaño no representable devuelve `0`, sin tocar la entrada | Añade un caso de fallo que la especificación no enumera; `0` es el mismo indicador y el dato no se altera, así que no colisiona con una salida válida. Es la «capacidad fija» de la familia Assembly |
| Helpers internos (`insertion_sort`, `maximum`, etc.) | Símbolos locales, no `global` | Solo las cuatro operaciones forman el contrato; los helpers no se exportan |
| Algoritmo idéntico al de la referencia | `counting_sort_by_digit` devuelve el resultado en el buffer que recibe | Una pasada LSD escribe en un buffer que le pasa el llamador, y el llamador alterna los dos buffers |
| Ubicación esperada `src/…ext` y `test/distributed_sort_test.ext` | `src/distributed_sort.asm` + `src/distributed_sort.inc`; `test/distributed_sort_tests.asm` (plural) + `test/run_tests.asm` | Convención de los módulos Assembly del repositorio (`data_structures_basics`, `numbers`): la extensión es `.asm`, el contrato va en `.inc` y la suite se llama en plural |
| «Usa el framework de pruebas del lenguaje» | Marco casero: `sort_case`/`absent_case` en `test_macros.inc`, contadores y `print_summary` en `test_utils.asm`, `run_tests.asm` como `_start` | NASM no trae framework de pruebas. Se sigue la forma de `data_structures_basics`, que también usa un marco propio |

## 🚨 Indicadores de fallo / Failure indicators

| Operación / Operation | Situación de fallo / Failure situation | Indicador / Indicator | Ejemplo / Example |
|---|---|---|---|
| `counting_sort` | Entrada ausente / absent input | `0` en `rax` | `counting_sort(0) = 0` |
| `counting_sort` | `k + n` no cabe en 64 bits, o `k + n ≥ 2^61` (`(k + n) · 8` no cabe en 64 bits) / `k + n` overflows 64 bits, or `k + n ≥ 2^61` (`(k + n) · 8` overflows 64 bits) | `0`, sin tocar la entrada / `0`, input untouched | Ver _Notas de dominio_ / See _Domain notes_ |
| `counting_sort` | `mmap` rechazado por el sistema (p. ej. tamaño mayor que el permitido) / `mmap` refused by the system (e.g. size above the allowed limit) | `0`, sin tocar la entrada / `0`, input untouched | — |
| `radix_sort` | Entrada ausente / absent input | `0` en `rax` | `radix_sort(0) = 0` |
| `radix_sort` | `mmap` rechazado / `mmap` refused | `0`, sin tocar la entrada / `0`, input untouched | — |
| `bucket_sort` | Entrada ausente / absent input | `0` en `rax` | `bucket_sort(0) = 0` |
| `bucket_sort` | `mmap` rechazado / `mmap` refused | `0`, sin tocar la entrada / `0`, input untouched | — |
| `shell_sort` | Entrada ausente / absent input | `0` en `rax` | `shell_sort(0) = 0` |
| `shell_sort` | No aplica: no reserva memoria / Not applicable: no allocation | — | — |
| Todas / All | Entrada vacía o unitaria / Empty or single-element input | Devuelve el mismo `Sequence *` (distinto de `0`) / Returns the same `Sequence *` (not `0`) | `counting_sort([]) = &seq` |
| Todas / All | Entrada negativa / negative input | **No representable en el dominio común**; no se comprueba / **Outside the common domain**; not checked | Ver _Limitaciones conocidas_ / See _Known limitations_ |

**ES:** `0` es el único indicador de fallo y nunca es una dirección de secuencia válida, así que no colisiona con una salida. Las pruebas distinguen la ausencia (`0`) de la entrada vacía (un `Sequence *` no nulo con `length = 0`).

**EN:** `0` is the only failure indicator and is never a valid sequence address, so it cannot collide with an output. The tests distinguish absence (`0`) from empty input (a non-null `Sequence *` with `length = 0`).

## ✅ Cobertura de pruebas / Test coverage

**ES:** Trazabilidad **caso → prueba**. Cada fila de «Casos de prueba» de la especificación tiene su grupo en `test/distributed_sort_tests.asm`. Los nombres coinciden con la salida real. Las filas «Todos / All» se prueban para cada una de las cuatro operaciones; un caso de la especificación puede ocupar varias filas de la suite, porque cada operación es un contrato separado.

**EN:** **Case → test** traceability. Each row of the specification's "Test Cases" table has its group in `test/distributed_sort_tests.asm`. Names match the real output. "All" rows are tested for each of the four operations; one specification case can occupy several suite rows, because each operation is a separate contract.

| Caso de la especificación / Specification case | Cubierto / Covered | Prueba / Test | Notas / Notes |
|---|:--:|---|---|
| `counting_sort` `[4, 2, 2, 8, 3, 3, 1]` → `[1, 2, 2, 3, 3, 4, 8]` | Sí / Yes | `counting_sort standard input sorts` | — |
| `radix_sort` `[170, 45, 75, 90, 802, 24, 2, 66]` | Sí / Yes | `radix_sort standard input sorts` | — |
| `shell_sort` `[12, 34, 54, 2, 3]` | Sí / Yes | `shell_sort standard input sorts` | — |
| `counting_sort` `[0, 0, 1, 0]` | Sí / Yes | `counting_sort zeros and one sorts` | — |
| `bucket_sort` `[8, 2, 4, 1]` | Sí / Yes | `bucket_sort standard input sorts` | — |
| `bucket_sort` `[5, 5, 5, 5]` | Sí / Yes | `bucket_sort equal values stay equal` | — |
| `bucket_sort` `[2, 1, 0, 16]` | Sí / Yes | `bucket_sort sparse values sorts` | — |
| `bucket_sort`, `radix_sort` `[1000, 0, 10, 1000]` | Sí / Yes | `bucket_sort duplicates and wide range sorts`; `radix_sort duplicates and wide range sorts` | Una prueba por operación / One test per operation |
| `radix_sort` `[21, 12, 11]` | Sí / Yes | `radix_sort digit passes sort` | — |
| `radix_sort` `[0, 0]` | Sí / Yes | `radix_sort zeros stay zeros` | — |
| `shell_sort` `[4, 0, 5, 1, 6, 2, 7, 3]` | Sí / Yes | `shell_sort halving gaps sorts` | — |
| Todos / All: `[]` y `[5]` | Sí / Yes | `<op> empty sequence stays empty`; `<op> single element stays` (×4 operaciones / ×4 operations) | Devuelven el mismo `Sequence *` / Return the same `Sequence *` |
| Todos / All: `[3, 0, 3, 1]` → `[0, 1, 3, 3]` | Sí / Yes | `<op> mixed duplicates sorts` (×4) | — |
| Todos, si es representable / All, if representable: entrada ausente / absent input | Sí / Yes | `<op> absent input returns failure indicator` (×4) | Indicador `0`, distinto de la entrada vacía / Indicator `0`, distinct from empty input |

**ES:** Total: **28 pruebas** (`tests run 28`): 12 casos concretos, 8 de vacío y unitario, 4 de duplicados mixtos y 4 de ausencia. Ninguna prueba cubre el fallo de `mmap` ni `max` grandes: esa rama se justifica por construcción, no por prueba.

**EN:** Total: **28 tests** (`tests run 28`): 12 concrete cases, 8 empty and single-element, 4 mixed duplicates and 4 absence. No test covers a failing `mmap` or large `max`: that branch is justified by construction, not by test.

Stability is checked by review, not by tests: with indistinguishable integers, no output reveals the relative order of equal keys.

## ⚠️ Limitaciones conocidas / Known limitations

| Limitación / Limitation | Impacto / Impact | Alternativa o plan / Workaround or plan |
|---|---|---|
| Entradas negativas (o con bit 63 activo) no se comprueban: el comportamiento es indefinido, porque el índice de `counting_sort` y de cubeta se calcula sin signo / Negative inputs (or with bit 63 set) are not checked: behaviour is undefined, since the index of `counting_sort` and bucket is computed unsigned | Un valor fuera de dominio puede escribir fuera de la tabla auxiliar / An out-of-domain value can write outside the auxiliary table | El llamador garantiza el dominio, como exige la especificación; no hay comprobación en producción / The caller guarantees the domain, as the specification requires; there is no runtime check |
| Sin prueba de `max` grande ni de fallo de `mmap` / No test for large `max` or failing `mmap` | La rama `0` por memoria no está ejercitada / The memory `0` branch is not exercised | Añadir un caso con `max` alto y verificar el `0` / Add a high-`max` case and check for `0` |
| Estabilidad no observable con enteros / Stability not observable with integers | Solo se verifica por revisión del código / Verified only by code review | Ninguna con enteros; un registro con clave y etiqueta la haría observable / None with integers; a record with key and tag would make it observable |
| Tiempo no medido: las cotas son de análisis / Timing not measured: bounds are analytical | Una ejecución no demuestra la cota / One run does not prove the bound | Medir con entradas de peor caso, fuera de este módulo / Benchmark worst-case inputs, outside this module |
| Código de salida = número de fallos, truncado por el SO a 8 bits / Exit code = failure count, truncated by the OS to 8 bits | Con 256 fallos el código sería `0` / With 256 failures the code would be `0` | El resumen `failed N` es la fuente de verdad / The `failed N` summary is the source of truth |

## 📝 Notas de implementación / Implementation Notes

**ES:** **Recursión y TCO.** El módulo no es recursivo: todas las operaciones son bucles con saltos, así que no hay pila que crezca con `n` ni TCO que verificar. **Memoria.** Counting y Bucket piden un bloque `mmap` y lo liberan con `munmap` antes de volver; Radix pide un buffer de `n` celdas. `counting_sort_by_digit` mantiene sus 10 contadores en la pila (`sub rsp, 80`). **Alineación.** `radix_sort` y `bucket_sort` mantienen `rsp % 16 == 0` antes de cada `call`. **Propiedad.** El llamador es dueño de `Sequence` y de `data`; el módulo solo escribe en `data` y en sus bloques auxiliares.

**EN:** **Recursion and TCO.** The module is not recursive: every operation is a loop with jumps, so there is no stack growing with `n` and no TCO to verify. **Memory.** Counting and Bucket request one `mmap` block and release it with `munmap` before returning; Radix requests a buffer of `n` cells. `counting_sort_by_digit` keeps its 10 counters on the stack (`sub rsp, 80`). **Alignment.** `radix_sort` and `bucket_sort` keep `rsp % 16 == 0` before each `call`. **Ownership.** The caller owns `Sequence` and `data`; the module writes only to `data` and its auxiliary blocks.

**ES:** **Pruebas.** `check_sort` copia la entrada a `work_buffer` (16 celdas), ejecuta la operación sobre un `Sequence` propio y comprueba que se devuelve el mismo puntero, que `data` y `length` no cambian y que los valores son los esperados. Por eso cada caso está aislado aunque la operación modifique sus datos. Las entradas de prueba tienen como máximo 8 elementos, dentro de `work_buffer`. `run_tests.asm` llama a `run_distributed_sort_tests`, imprime el resumen y sale con el número de fallos.

**EN:** **Tests.** `check_sort` copies the input into `work_buffer` (16 cells), runs the operation on its own `Sequence`, and checks that the same pointer is returned, that `data` and `length` are unchanged, and that values match. Each case is therefore isolated even though the operation mutates its data. Test inputs have at most 8 elements, within `work_buffer`. `run_tests.asm` calls `run_distributed_sort_tests`, prints the summary and exits with the failure count.

**ES:** **Rutas de la especificación.** Las cuatro operaciones aplican las fórmulas de la referencia (`floor(x · n / (max + 1))`, `div(x, exp) mod 10`, brechas `n/2 … 1`); ninguna usa una rutina de ordenamiento de biblioteca. `insertion_sort` del módulo ordena cada cubeta con desplazamientos.

**EN:** **Specification paths.** The four operations apply the reference formulas (`floor(x · n / (max + 1))`, `div(x, exp) mod 10`, gaps `n/2 … 1`); none uses a library sort routine. The module's `insertion_sort` orders each bucket with shifts.

**Otras implementaciones / Other implementations:** El proyecto también existe en otros lenguajes del repositorio principal. / The project also exists in other languages of the main repository.

## 🔍 Checklist de validación / Validation checklist

- [x] **ES:** La suite nativa se ejecutó y su salida real está copiada en este README. / **EN:** The native suite ran and its real output is copied in this README.
- [x] **ES:** _Algoritmos y operaciones_ incluye explicación teórica (idea, invariantes, terminación, coste) y ejemplo razonado. / **EN:** _Algorithms & Operations_ includes theoretical explanation (idea, invariants, termination, cost) and a worked example.
- [x] **ES:** Cada caso de la especificación tiene su fila en _Cobertura de pruebas_. / **EN:** Every specification case has its row in _Test coverage_.
- [x] **ES:** Cada desviación del pseudocódigo, representación o ubicación esperada está en _Adaptaciones idiomáticas_. / **EN:** Every deviation from pseudocode, representation or expected location is in _Idiomatic adaptations_.
- [x] **ES:** Cada operación con fallo posible y su coste/mutabilidad están en _Indicadores de fallo_ y _Algoritmos y operaciones_. / **EN:** Every fallible operation and its cost/mutability are in _Failure indicators_ and _Algorithms & Operations_.
- [x] **ES:** No hay rutas absolutas del autor, credenciales ni salidas inventadas. / **EN:** No author absolute paths, credentials or invented outputs.
- [x] **ES:** Los enlaces relativos resuelven dentro del repositorio y el documento es bilingüe. / **EN:** Relative links resolve inside the repository and the document is bilingual.
- [x] **ES:** Ninguna sección repite en bloque lo que ya dice la especificación. / **EN:** No section copies the specification verbatim.

## 📚 Referencias / References

| Tipo / Kind | Referencia / Reference |
|---|---|
| Especificación / Specification | [`09_Distributed_Sort.md`](https://github.com/yorche3/programming_languages/blob/main/docs/core/algorithms/09_Distributed_Sort.md) |
| Guía por familias (si existe) / Family guide (if present) | [`09_Distributed_Sort.md`](https://github.com/yorche3/programming_languages/blob/main/docs/implementations/09_Distributed_Sort.md) |
| Primera base del lenguaje / First language reference | `data_structures_basics` — [`../data_structures_basics/README.md`](../data_structures_basics/README.md): forma de `src/` y `test/`, Makefile, marco de pruebas casero y convención de llamada / layout of `src/` and `test/`, Makefile, homemade test harness and calling convention |
| Segunda base del lenguaje / Second language reference | `numbers` — [`../../foundations/numbers/README.md`](../../foundations/numbers/README.md): estructura de pruebas y `run_tests` / test structure and `run_tests` |
| Guía de inicialización / Initialisation guide | [`00_Project_Initialization_Guide.md`](https://github.com/yorche3/programming_languages/blob/main/docs/core/00_Project_Initialization_Guide.md) |
| Adaptaciones idiomáticas / Idiomatic adaptations | [`AGENT_Template.md`](https://github.com/yorche3/programming_languages/blob/main/docs/AGENT_Template.md) |
| Validación de la documentación / Documentation validation | [`WORKFLOW.md`](https://github.com/yorche3/programming_languages/blob/main/docs/WORKFLOW.md) |
| Documentación oficial del lenguaje / Language official docs | [NASM documentation](https://www.nasm.us/doc/) |

**ES:** Las bases se usan solo como referencia de forma (layout, Makefile, marco de pruebas, convención de llamada). Ninguna aporta contenido de algoritmos, dominio ni indicadores: `data_structures_basics` y `numbers` no implementan estas operaciones.

**EN:** The bases are used only as form references (layout, Makefile, test harness, calling convention). Neither contributes algorithm content, domain or indicators: `data_structures_basics` and `numbers` do not implement these operations.

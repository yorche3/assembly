# Efficient Sort — Assembly (NASM x86-64)

Implementación de la especificación [08_Efficient_Sort](https://yorche3.github.io/programming_languages/core/algorithms/08_Efficient_Sort/) en **Assembly x86-64** con **NASM**, con un enfoque manual y minimalista: sin bibliotecas externas, solo llamadas al sistema de Linux (`syscall`) para gestión de memoria anónima (`mmap` / `munmap`).

Implementation of the [08_Efficient_Sort](https://yorche3.github.io/programming_languages/core/algorithms/08_Efficient_Sort/) specification in **x86-64 Assembly** with **NASM**, manual and minimalist: no external libraries, only Linux system calls (`syscall`) for anonymous memory management (`mmap` / `munmap`).

---

## 📂 Archivos y estructura / Files & Structure

### Fuentes / Sources (`src/`)

| Archivo / File | Propósito / Purpose |
|---|---|
| [`src/efficient_sort.inc`](src/efficient_sort.inc) | **Contrato compartido**: `ABSENT`, colores `BLACK`/`RED`, estructuras `Sequence`, `RedBlackNode`, `RedBlackTree` y firmas ABI documentadas. Se incluye con `%include`. |
| [`src/alloc.asm`](src/alloc.asm) | Asignador anónimo de páginas (`map_anon`) mediante la llamada al sistema `mmap` (`sys_mmap`, 9). |
| [`src/quick_sort.asm`](src/quick_sort.asm) | `quick_sort`, `quick_help` y partición Hoare (`partition`) con pivote central y recursión en el subproblema menor. |
| [`src/merge_sort.asm`](src/merge_sort.asm) | `merge_sort` y `merge_help`: división recursiva top-down, búfer auxiliar $O(n)$ y fusión ordenada preservando la entrada. |
| [`src/heap_sort.asm`](src/heap_sort.asm) | `heap_sort`, `heap_build` y `sift_down`: max-heap plano implícito en array con reparación iterativa. |
| [`src/red_black_tree.asm`](src/red_black_tree.asm) | `red_black_tree_sort`, `rb_init`, `llrb_insert`, `rb_insert`, `rb_to_sequence`, `rb_free`: árbol LLRB 2-3 con contador de duplicados y emisión in-order. |
| [`src/inspect.asm`](src/inspect.asm) | Superficie de inspección de solo lectura (Vía B): `rb_root`, `rb_key`, `rb_count`, `rb_is_red`, `rb_left`, `rb_right`. |

### Pruebas / Tests (`test/`)

| Archivo / File | Propósito / Purpose |
|---|---|
| [`test/sort_tests.asm`](test/sort_tests.asm) | Pruebas de ordenamiento, cardinalidad y propiedad para los 4 algoritmos (44 pruebas). |
| [`test/heap_tests.asm`](test/heap_tests.asm) | Pruebas de invariantes de heap (`padre >= hijos`, sufijo ordenado, `prefijo <= sufijo`) tras construir y tras cada extracción (8 pruebas). |
| [`test/tree_tests.asm`](test/tree_tests.asm) | Pruebas de las 5 invariantes LLRB tras cada inserción completa (`rb_insert`), sumas de conteo, rotaciones y casos límite (8 pruebas). |
| [`test/run_tests.asm`](test/run_tests.asm) | Punto de entrada (`_start`) — ejecuta las suites agregadas e imprime el resumen con código de salida. |
| [`test/test_utils.asm`](test/test_utils.asm) | Utilidades compartidas: contadores globales, `print_string`, `print_number`, comparadores de arrays y liberación de secuencias. |
| [`test/test_macros.inc`](test/test_macros.inc) | Macros NASM (`print_str`, `run_test`, `report`) vía `%include`. |

### Infraestructura / Infrastructure

| Archivo / File | Propósito / Purpose |
|---|---|
| [`Makefile`](Makefile) | Automatización del ciclo de vida (`make`, `make build`, `make run`, `make clean`). |
| [`.gitignore`](.gitignore) | Exclusión de objetos compilados (`obj/`) y del binario de pruebas (`test/run_tests`). |

**Estructura de directorios / Directory structure:**

```text
efficient_sort/
├── src/
│   ├── efficient_sort.inc   # Contrato compartido / Shared contract
│   ├── alloc.asm            # Asignador de memoria (mmap) / Memory allocator
│   ├── quick_sort.asm       # Quick sort (Hoare in-place)
│   ├── merge_sort.asm       # Merge sort (top-down, nueva secuencia)
│   ├── heap_sort.asm        # Heap sort (max-heap plano in-place)
│   ├── red_black_tree.asm   # LLRB 2-3 con contador / LLRB 2-3 with counter
│   └── inspect.asm          # Inspectores Vía B / Path B inspectors
├── test/
│   ├── sort_tests.asm       # 4 algoritmos x casos de orden y propiedad
│   ├── heap_tests.asm       # Invariantes de heap / Heap invariants
│   ├── tree_tests.asm       # Invariantes LLRB / LLRB invariants
│   ├── run_tests.asm        # Punto de entrada (_start) / Entry point
│   ├── test_utils.asm       # Helpers de prueba / Test helpers
│   └── test_macros.inc      # Macros NASM
├── Makefile
├── .gitignore
└── obj/                     # Objetos generados / Generated object files
```

**Desviación respecto a la ubicación esperada / Deviation from the expected location:**
La especificación propone `src/efficient_sort.ext` y `test/efficient_sort_test.ext` + `test/run_tests.ext` (un fichero monolítico por carpeta). Siguiendo la convención homologada de Assembly en el monorepo ([`data_structures_basics`](../data_structures_basics/README.md) y [`numbers`](../../foundations/numbers/README.md)), el proyecto se organiza en **siete ficheros en `src/`** (separando contrato, asignador de memoria, cada algoritmo y los inspectores Vía B) y seis en `test/`. Esto aísla responsabilidades y permite verificar e inspeccionar cada componente de manera modular sin penalizar encapsulación.

---

## 🛠️ Enfoque y construcción / Approach & Build

**ES:** Proyecto construido manualmente en ensamblador x86-64 puro con NASM y GNU ld, sin libc ni runtime externo. Se implementan los cuatro algoritmos de ordenamiento directamente sobre memoria: Quick Sort y Heap Sort ordenan *in-place* sobre el descriptor de la secuencia provista; Merge Sort y Red-Black Tree Sort crean una nueva secuencia mediante asignación dinámica anónima de páginas con `mmap` (`sys_mmap`), preservando intacta la secuencia de entrada. El árbol LLRB asigna cada `RedBlackNode` individualmente con `mmap` y los libera limpiamente post-order con `munmap` mediante `rb_free`.

**EN:** Project built manually in pure x86-64 assembly with NASM and GNU ld, without libc or external runtime. All four sorting algorithms are implemented directly in memory: Quick Sort and Heap Sort sort *in-place* modifying the provided sequence descriptor; Merge Sort and Red-Black Tree Sort allocate a new sequence using anonymous memory pages via `mmap` (`sys_mmap`), preserving input untouched. The LLRB tree allocates each `RedBlackNode` individually via `mmap` and cleanly releases them post-order via `munmap` in `rb_free`.

### Convención de llamada / Calling Convention

```text
Argumentos / Arguments:  rdi = primer argumento / first argument (descriptor o nodo)
                         rsi = segundo argumento / second argument (longitud, valor, etc.)
                         rdx = tercer argumento / third argument
Retorno / Return value:  rax = descriptor resultante, nodo, entero o 0 (ABSENT)
Preservados / Saved:     rbx, rbp, r12–r15 (callee-saved)
Volátiles / Clobbered:   rax, rcx, rdx, rsi, rdi, r8–r11 (caller-saved)
```

**Salida de estilos y avisos / Style and warning output:**
El ensamblado con `nasm -f elf64 -g -F dwarf` y el enlazado con `ld -m elf_x86_64` se completan sin un solo aviso (*zero warnings*) ni errores.

---

## 📄 Configuración clave / Key Configuration

| Archivo / File | Qué aporta / What it provides |
|---|---|
| `Makefile` | Define `ASMFLAGS := -f elf64 -g -F dwarf -I$(SRC_DIR)/ -I$(TEST_DIR)/`. Reglas automáticas para compilar cada `.asm` de `src/` y `test/` hacia `obj/` y enlazar el ejecutable ELF64 estático `test/run_tests`. |
| `src/efficient_sort.inc` | Constantes `ABSENT = 0`, `BLACK = 0`, `RED = 1`, y definiciones de estructuras `struc Sequence` (puntero a datos y longitud en qwords) y `struc RedBlackNode` (clave, contador, color, enlace izquierdo, enlace derecho). |
| `.gitignore` | Ignora el directorio `obj/` y el binario ejecutable `test/run_tests`. |

---

## 🚀 Compilación y ejecución / Build & Run

```bash
make          # Compilar y ejecutar pruebas / Build and run tests
make build    # Solo compilar / Build only
make run      # Solo ejecutar / Run only
make clean    # Limpiar objetos y ejecutables / Clean objects and executable
```

**Salida real / Actual output:**

```text
$ make run
make[1]: 'test/run_tests' is up to date.
=== Efficient Sort Module Tests ===

=== Sorting and Ownership Tests ===
  PASSED: quick_sort should sort an unordered sequence
  PASSED: quick_sort should sort a sequence with duplicates
  PASSED: quick_sort should keep a sequence of equal elements
  PASSED: quick_sort should keep an ascending sequence
  PASSED: quick_sort should sort a reverse-ordered sequence
  PASSED: quick_sort should sort odd and even sized sequences
  PASSED: quick_sort should sort a sequence with negatives
  PASSED: quick_sort should sort two-element sequences
  PASSED: quick_sort should sort repeated negatives
  PASSED: quick_sort should handle single-element and empty sequences
  PASSED: quick_sort should return absent for absent input and keep [], [0] and [-1] present
  PASSED: merge_sort should sort an unordered sequence
  PASSED: merge_sort should sort a sequence with duplicates
  PASSED: merge_sort should keep a sequence of equal elements
  PASSED: merge_sort should keep an ascending sequence
  PASSED: merge_sort should sort a reverse-ordered sequence
  PASSED: merge_sort should sort odd and even sized sequences
  PASSED: merge_sort should sort a sequence with negatives
  PASSED: merge_sort should sort two-element sequences
  PASSED: merge_sort should sort repeated negatives
  PASSED: merge_sort should handle single-element and empty sequences
  PASSED: merge_sort should return absent for absent input and keep [], [0] and [-1] present
  PASSED: heap_sort should sort an unordered sequence
  PASSED: heap_sort should sort a sequence with duplicates
  PASSED: heap_sort should keep a sequence of equal elements
  PASSED: heap_sort should keep an ascending sequence
  PASSED: heap_sort should sort a reverse-ordered sequence
  PASSED: heap_sort should sort odd and even sized sequences
  PASSED: heap_sort should sort a sequence with negatives
  PASSED: heap_sort should sort two-element sequences
  PASSED: heap_sort should sort repeated negatives
  PASSED: heap_sort should handle single-element and empty sequences
  PASSED: heap_sort should return absent for absent input and keep [], [0] and [-1] present
  PASSED: red_black_tree_sort should sort an unordered sequence
  PASSED: red_black_tree_sort should sort a sequence with duplicates
  PASSED: red_black_tree_sort should keep a sequence of equal elements
  PASSED: red_black_tree_sort should keep an ascending sequence
  PASSED: red_black_tree_sort should sort a reverse-ordered sequence
  PASSED: red_black_tree_sort should sort odd and even sized sequences
  PASSED: red_black_tree_sort should sort a sequence with negatives
  PASSED: red_black_tree_sort should sort two-element sequences
  PASSED: red_black_tree_sort should sort repeated negatives
  PASSED: red_black_tree_sort should handle single-element and empty sequences
  PASSED: red_black_tree_sort should return absent for absent input and keep [], [0] and [-1] present

=== Heap Tests ===
  PASSED: heap_build and sift_down should keep parent >= children and a sorted suffix on [12, 11, 13, 5, 6, 7] (even)
  PASSED: heap_build and sift_down should keep parent >= children and a sorted suffix on [0, -5, 7, -2, 3] (odd)
  PASSED: heap_build and sift_down should keep parent >= children and a sorted suffix on [4, 2, 1, 3] (left-only child)
  PASSED: heap_build and sift_down should keep parent >= children and a sorted suffix on [3, 1, 2] (odd)
  PASSED: heap_build should return absent for absent input
  PASSED: heap_build and sift_down should accept an empty sequence
  PASSED: heap_build and sift_down should accept a single-element sequence
  PASSED: sift_down should return absent without mutation for absent input or invalid bounds

=== Red-Black Tree Tests ===
  PASSED: rb_insert should keep the invariants inserting [1, 2]
  PASSED: rb_insert should keep the invariants inserting [3, 2, 1]
  PASSED: rb_insert should keep the invariants inserting [3, 1, 2]
  PASSED: rb_insert should keep the invariants inserting [1, 2, 3, 4, 5, 6, 7]
  PASSED: rb_insert should keep the invariants inserting [7, 6, 5, 4, 3, 2, 1]
  PASSED: rb_insert should keep the invariants and counts inserting [2, 2, 1, 3, 2]
  PASSED: rb_init and rb_to_sequence should return absent for absent storage or tree
  PASSED: rb_init and rb_to_sequence should return a present empty sequence for an empty tree

tests run 60
passed 60
failed 0
```

---

## 🧠 Algoritmos y operaciones / Algorithms & Operations

| Operación / Operation | Entrada → salida / Input → output | Complejidad / Complexity | Notas / Notes |
|---|---|---|---|
| `quick_sort(arr)` | `Sequence * → Sequence *` | Tiempo: $O(n \log n)$ promedio, $O(n^2)$ peor.<br>Espacio: $O(\log n)$ peor (pila). | In-place (V1). Partición Hoare con pivote central; recursión obligatoria sobre partición menor e iteración sobre la mayor para acotar pila a $O(\log n)$. |
| `merge_sort(arr)` | `const Sequence * → Sequence *` | Tiempo: $O(n \log n)$ todos los casos.<br>Espacio: $O(n)$ (secuencia y búfer auxiliar). | Nueva secuencia (preserva entrada). División recursiva a la mitad top-down y fusión estable (`left[i] <= right[j]`). |
| `heap_sort(arr)` | `Sequence * → Sequence *` | Tiempo: $O(n \log n)$ peor.<br>Espacio: $O(1)$ auxiliar. | In-place (V1). Construcción bottom-up $O(n)$ con `sift_down` iterativo sobre heap plano implícito (`2*i + 1`, `2*i + 2`) y extracciones sucesivas. |
| `red_black_tree_sort(arr)` | `const Sequence * → Sequence *` | Tiempo: $O(n \log(d+1))$ peor.<br>Espacio: $O(n)$ árbol y salida. | Nueva secuencia (preserva entrada). Inserción recursiva en LLRB 2-3 con contador de duplicados, ennegrecido de raíz y emisión in-order $\Theta(n)$. |
| `heap_build(arr)` *(Vía B)* | `Sequence * → Sequence *` | Tiempo: $O(n)$ peor.<br>Espacio: $O(1)$ auxiliar. | Helper de paso: construye max-heap mediante `sift_down` desde `div(n, 2) - 1` hasta 0. |
| `sift_down(arr, n, root)` *(Vía B)* | `(Sequence *, uint64_t, uint64_t) → Sequence *` | Tiempo: $O(\log n)$ peor.<br>Espacio: $O(1)$ auxiliar. | Helper de paso: repara la propiedad de max-heap en el prefijo activo `[0, n)`. Valida límites y devuelve `ABSENT` sin mutar si son inválidos. |
| `rb_init(tree)` *(Vía B)* | `RedBlackTree * → RedBlackTree *` | Tiempo: $O(1)$.<br>Espacio: $O(1)$. | Inicializa descriptor con raíz `NIL` (0). |
| `rb_insert(tree, value)` *(Vía B)* | `(RedBlackTree *, int64_t) → RedBlackTree *` | Tiempo: $O(\log(d+1))$.<br>Espacio: $O(\log(d+1))$ pila. | Inserción LLRB completa: repara enlaces y ennegrece la raíz. |
| `rb_to_sequence(tree)` *(Vía B)* | `const RedBlackTree * → Sequence *` | Tiempo: $\Theta(n)$.<br>Espacio: $O(n)$ salida. | Emisión in-order respetando multiplicidad de cada clave. |
| `rb_free(tree)` *(Vía B)* | `RedBlackTree * → void` | Tiempo: $O(d)$.<br>Espacio: $O(\log d)$ pila. | Liberación post-order de nodos mediante `munmap`. |

### Fundamento teórico de los algoritmos / Theoretical foundations

#### 1. Quick Sort
- **Idea central:** Seleccionar un elemento pivote (`arr[low + div(high - low, 2)]`) y particionar el array mediante el esquema de Hoare, ubicando todos los elementos `<= pivot` a la izquierda y `>= pivot` a la derecha. Devuelve una frontera `p` tal que `low <= p < high`.
- **Invariante:** En cada iteración de la partición, los elementos en `[low, i)` son `<= pivot` y en `(j, high]` son `>= pivot`. Al cruzarse `i >= j`, no queda región pendiente.
- **Terminación y pila:** Como `p < high`, los subproblemas `[low, p]` y `[p + 1, high]` son estrictamente menores que `[low, high]`, alcanzando trivialmente los casos base de tamaño 0 o 1. Al recurrir siempre sobre la partición menor (`p - low < high - p - 1`) e iterar sobre la mayor actualizando límites, la profundidad de la pila de llamadas queda estrictamente acotada a $O(\log n)$ en el peor caso.
- **Ejemplo razonado:** `[2, 3, 1]`, `low=0, high=2`. Pivote central en índice 1 es `3`. Escaneo `i` encuentra `2 < 3` ($i=1$), scan `j` se detiene en `1 < 3` ($j=2$). Intercambio y avance producen partición con frontera $j=1$: subproblema izquierdo `[2, 1]` y derecho `[3]`. `[2, 1]` particiona con pivote `2`, intercambia a `[1, 2]` y finaliza.

#### 2. Merge Sort
- **Idea central:** Divide y vencerás puro. Divide la secuencia recursivamente por la mitad hasta secuencias de longitud `<= 1` y fusiona subsecuencias ordenadas contiguas usando un búfer auxiliar de tamaño $O(n)$.
- **Invariante de fusión:** En cada paso de mezcla entre `left[i]` y `right[j]`, la cabeza menor es el mínimo global de los elementos pendientes de ambas subsecuencias. Al elegir `left[i]` en caso de igualdad (`left[i] <= right[j]`), se preserva la estabilidad de ordenamiento.
- **Coste:** Cada nivel del árbol de recursión procesa $n$ elementos distribuidos en mitades exactas, sumando $\lceil \log_2 n \rceil$ niveles para un tiempo determinista de $O(n \log n)$ en todos los casos.
- **Ejemplo razonado:** `[4, 1, 3, 2]` se divide en `[4, 1]` y `[3, 2]`. Éstos se ordenan como `[1, 4]` y `[2, 3]`. La fusión compara cabezas `1 < 2` (toma 1), `4 > 2` (toma 2), `4 > 3` (toma 3), y vacía el resto (toma 4), produciendo `[1, 2, 3, 4]`.

#### 3. Heap Sort
- **Idea central:** Organiza los elementos en un montículo binario máximo (*max-heap*) plano implícito en array donde el elemento en índice `i` tiene hijos en `2*i + 1` y `2*i + 2`. La raíz siempre contiene el valor máximo.
- **Invariante:** En cada nodo, `arr[padre] >= arr[hijo_izq]` y `arr[padre] >= arr[hijo_der]`. Durante la fase de ordenación, el array mantiene la invariante: `arr[0..i)` es un max-heap, `arr[i..n)` es un sufijo ordenado ascendente, y todo elemento del prefijo es `<= ` cualquier elemento del sufijo.
- **Terminación y coste:** La construcción bottom-up con `sift_down` inicia en `div(n, 2) - 1` hacia 0 y suma $n \sum (h / 2^{h+1}) = O(n)$. Las $n - 1$ extracciones extraen la raíz hacia la posición `i` y restauran el heap en $O(\log n)$, alcanzando $O(n \log n)$ peor caso con $O(1)$ memoria auxiliar.
- **Ejemplo razonado:** `[2, 1, 3]`. `heap_build` repara desde `i=0`: compara raíz `2` con hijos `1` y `3`; hijo mayor `3 > 2`, intercambia resultando en `[3, 1, 2]`. Extracción: intercambia raíz `3` con último `2` (`[2, 1 | 3]`), `sift_down` en `[0, 2)` intercambia `2` y `1` (`[2, 1 | 3]`), siguiente extracción coloca `2` (`[1 | 2, 3]`), terminando ordenado.

#### 4. Red-Black Tree Sort (LLRB 2-3)
- **Idea central:** Inserta los elementos en un árbol binario de búsqueda balanceado Left-Leaning Red-Black (LLRB 2-3) donde los enlaces rojos representan nodos 2-3 lógicos y se inclinan estrictamente a la izquierda. Un contador por nodo almacena duplicados.
- **Invariantes LLRB:**
  1. Todo nodo es rojo o negro.
  2. La raíz es negra (tras completar cada inserción).
  3. No existen enlaces rojos consecutivos (`is_red(node.left) && is_red(node.left.left)` está prohibido).
  4. Ningún enlace rojo se inclina a la derecha (`is_red(node.right) && !is_red(node.left)` se corrige con rotación izquierda).
  5. Todo camino desde la raíz a las hojas `NIL` contiene exactamente el mismo número de nodos negros (*black height*).
- **Coste:** Con $d$ claves distintas, la altura está acotada por $2 \log_2(d + 1)$. Insertar $n$ valores toma $O(n \log(d + 1))$. El recorrido in-order emite recursivamente izquierda, clave repetida `count` veces y derecha en tiempo lineal $\Theta(n)$.
- **Ejemplo razonado:** Inserción de `1`, luego `2`: `1` es raíz negra, `2` entra a la derecha como rojo (`1 --rojo--> 2`). Rotación izquierda convierte a `2` en raíz negra con hijo izquierdo rojo `1`. Al insertar `3` a la derecha de `2`, ambos hijos son rojos; el cambio de color (*flip colors*) divide el nodo 2-3 y colorea ambos hijos de negro, manteniendo balance perfecto.

---

## 🧩 Decisiones de diseño / Design decisions

| Decisión / Decision | Alternativa considerada / Alternative | Razón / Reason |
|---|---|---|
| Asignación de páginas anónimas con `mmap` (`src/alloc.asm`) | `brk` (bump allocator) o enlace con libc `malloc` | `brk` no permite liberar bloques intermedios y degrada la memoria en ejecuciones sucesivas; libc rompería el enfoque autónomo en ensamblador puro sin runtime. `mmap`/`munmap` permite reservar y liberar páginas limpias directamente con syscalls del kernel. |
| Nodos `RedBlackNode` asignados individualmente con `mmap` | Pool estático en `.bss` o buffer contiguo precálculado | Un pool estático impone un límite artificial de capacidad proscrito por la especificación. La asignación dinámica respeta el crecimiento arbitrario del árbol. |
| In-place para Quick y Heap Sort, copia para Merge y Red-Black | Forzar copia o in-place en todos los algoritmos | Respeta estrictamente el contrato V1 de la especificación: Quick y Heap son naturalmente in-place; Merge requiere un búfer de fusión y Red-Black construye una estructura nodal propia cuya salida in-order es una nueva secuencia. |
| Contrato de inspección Vía B en `src/inspect.asm` | Exponer símbolos internos con trampas o no verificar invariantes | Al compilar la suite como un binario separado, los inspectores de solo lectura permiten a `test/tree_tests.asm` y `test/heap_tests.asm` auditar las invariantes estructurales directamente nodo por nodo sin violar encapsulación ni crear dependencias artificiales. |
| Descriptor `struc Sequence` (`data`, `length`) | Arrays planos terminados en centinela o puntero sin longitud | Los arrays numéricos del dominio admiten cualquier entero de 64 bits con signo (incluyendo 0 y -1), por lo que un centinela colisionaría con datos reales. El descriptor encapsula tamaño y puntero unívocamente. |

---

## 🔀 Adaptaciones idiomáticas / Idiomatic adaptations

| Especificación / Specification | Adaptación / Adaptation | Justificación / Justification |
|---|---|---|
| Retorno de `absent` conceptual ante entrada ausente | Puntero nulo (`ABSENT = 0`) en el descriptor de secuencia o árbol | En Assembly x86-64 no existen tipos algebraicos nativos (`Option`/`Result`). La ausencia de secuencia o almacenamiento se representa con el puntero nulo `0`, mientras que una secuencia vacía válida tiene un descriptor presente con longitud `length = 0`. |
| `slice(arr, begin, end)` en `merge_sort` | Paso de índices inclusivos `low` y `high` sobre el buffer mutable | Evita reservar múltiples arrays temporales en cada nivel de recursión, realizando la división conceptual en el mismo búfer y fusionando con un único búfer auxiliar $O(n)$. |
| Preservación de duplicados en árbol balanceado | Campo `count` en `RedBlackNode` | Evita nodos redundantes con claves idénticas y rotaciones degeneradas, garantizando $O(d)$ nodos para $d$ claves únicas y conservando multiplicidad exacta en la emisión. |
| Ubicación esperada: un archivo monolítico en `src/` y `test/` | Estructura modular multiactivo en `src/` y `test/` | Convención obligatoria de Assembly en el monorepo para mantener cohesión, modularidad y legibilidad. |

---

## 🚨 Indicadores de fallo / Failure indicators

| Operación / Operation | Situación de fallo / Failure situation | Indicador / Indicator | Ejemplo / Example |
|---|---|---|---|
| `quick_sort(arr)` | Entrada ausente (`arr == 0`) | `ABSENT` (`0`) en `rax` | `quick_sort(0) = 0` |
| `merge_sort(arr)` | Entrada ausente o fallo de memoria en `mmap` | `ABSENT` (`0`) en `rax` | `merge_sort(0) = 0` |
| `heap_sort(arr)` | Entrada ausente (`arr == 0`) | `ABSENT` (`0`) en `rax` | `heap_sort(0) = 0` |
| `red_black_tree_sort(arr)` | Entrada ausente o fallo de memoria en `mmap` | `ABSENT` (`0`) en `rax` | `red_black_tree_sort(0) = 0` |
| `heap_build(arr)` | Entrada ausente (`arr == 0`) | `ABSENT` (`0`) en `rax` | `heap_build(0) = 0` |
| `sift_down(arr, n, root)` | Entrada ausente o límites inválidos (`n > length` o `root >= n`) | `ABSENT` (`0`) en `rax` sin mutar | `sift_down(arr, 3, 3) = 0` |
| `rb_init(tree)` | Puntero a almacenamiento ausente (`tree == 0`) | `ABSENT` (`0`) en `rax` | `rb_init(0) = 0` |
| `rb_insert(tree, value)` | Árbol ausente o fallo de reserva en `mmap` | `ABSENT` (`0`) en `rax` | `rb_insert(0, 10) = 0` |
| `rb_to_sequence(tree)` | Árbol ausente o fallo de reserva en `mmap` | `ABSENT` (`0`) en `rax` | `rb_to_sequence(0) = 0` |
| Entrada nula o ausente | Descriptor de secuencia nulo (`rdi == 0`) | `0` en `rax` (distinguible de secuencia vacía `[]`) | `quick_sort(0) == ABSENT` |

---

## ✅ Cobertura de pruebas / Test coverage

La suite de pruebas ejecuta **60 pruebas unitarias** divididas en 3 grupos lógicos, todas en estado verde (*PASSED*).

| Caso de la especificación / Specification case | Cubierto / Covered | Prueba / Test | Notas / Notes |
|---|:--:|---|---|
| Secuencia desordenada (`[12, 11, 13, 5, 6, 7]`) | Sí / Yes | `sort_tests.asm:94`, `heap_tests.asm:61` | Verificado para los 4 algoritmos y para invariantes de heap en longitud par. |
| Secuencia con duplicados (`[4, 10, 3, 5, 1, 4]`) | Sí / Yes | `sort_tests.asm:95` | Verificado para los 4 algoritmos; preserva multiplicidad. |
| Todos iguales (`[5, 5, 5]`) | Sí / Yes | `sort_tests.asm:96` | Verificado para los 4 algoritmos; partición y árbol estables. |
| Ascendente (`[1, 2, 3, 4, 5]`) | Sí / Yes | `sort_tests.asm:97`, `tree_tests.asm:69` | Verificado para los 4 algoritmos y propagación LLRB con 7 elementos. |
| Secuencia ordenada inversamente (`[9, 8, 7, 6, 5, 4]`) | Sí / Yes | `sort_tests.asm:98`, `tree_tests.asm:70` | Verificado para los 4 algoritmos e inserción decreciente en árbol LLRB. |
| Secuencia de tamaño impar y par (`[3, 1, 2]` y `[4, 2, 1, 3]`) | Sí / Yes | `sort_tests.asm:99`, `heap_tests.asm:63-64` | Verificado para los 4 algoritmos y caso de hijo izquierdo único en heap. |
| Secuencia con negativos (`[0, -5, 7, -2, 3]`) | Sí / Yes | `sort_tests.asm:100`, `heap_tests.asm:62` | Verificado para los 4 algoritmos y mantenimiento de invariantes de heap. |
| Dos elementos (`[2, 1]`, `[1, 2]`, `[1, 1]`) | Sí / Yes | `sort_tests.asm:101`, `tree_tests.asm:66` | Cubre pares ascendentes, descendentes e iguales, y rotación izquierda LLRB. |
| Negativos repetidos (`[-1, 0, -1]`) | Sí / Yes | `sort_tests.asm:102` | Verificado para los 4 algoritmos con duplicados negativos. |
| Un solo elemento y vacía (`[1]` y `[]`) | Sí / Yes | `sort_tests.asm:103`, `heap_tests.asm:66-67`, `tree_tests.asm:73` | Verificados casos identidad y secuencia vacía presente para los 4 algoritmos. |
| Entrada ausente (`absent`) | Sí / Yes | `sort_tests.asm:104`, `heap_tests.asm:65`, `tree_tests.asm:72` | Retorna `ABSENT` (0); distingue ausencia de `[]`, `[0]` y `[-1]`. |
| Invariante de Heap tras construir y tras cada extracción | Sí / Yes | `heap_tests.asm:74-140` | Audita `padre >= hijos`, `prefijo <= sufijo` y sufijo ordenado paso a paso. |
| Invariantes LLRB tras cada inserción completa | Sí / Yes | `tree_tests.asm:103-200` | Audita orden ABB, raíz negra, sin rojo-rojo, altura negra idéntica, sin rojo a la derecha y suma de contadores. |

---

## ⚠️ Limitaciones conocidas / Known limitations

| Limitación / Limitation | Impacto / Impact | Alternativa o plan / Workaround or plan |
|---|---|---|
| Asignación de páginas con `mmap` a nivel de nodo individual | Cada nodo de árbol y secuencia utiliza una llamada al sistema `mmap` del kernel de Linux | Es la solución idiomática pura en Assembly sin libc para garantizar memoria dinámica arbitraria sin límites fijos ni dependencias externas. |
| Dependencia de la ABI de llamadas al sistema de Linux x86-64 | El binario es exclusivo para Linux x86-64 | Es el entorno oficial de ejecución de este monorepo para Assembly x86-64. |

---

## 📝 Notas de implementación / Implementation Notes

### 🔁 Recursión y acotación de pila / Recursion and stack bounds
Assembly x86-64 con NASM no aplica optimización de llamadas terminales (*Tail Call Optimization - TCO*) automática. En `quick_sort`, la implementación mitiga esto de forma algorítmica: compara las dimensiones de las particiones resultantes (`p - low` vs `high - p - 1`), realiza la llamada recursiva exclusivamente sobre la mitad estrictamente menor y transforma la llamada sobre la partición mayor en una iteración directa sobre el bucle `quick_help`. Esto garantiza que la pila de ejecución permanezca acotada a $O(\log n)$ niveles incluso ante particiones desfavorables.

### 📦 Gestión de memoria y propiedad / Memory management and ownership
- **Quick Sort y Heap Sort:** Operan *in-place*. Reciben el puntero al descriptor `Sequence` en `rdi` y devuelven el mismo puntero en `rax` con los enteros reordenados.
- **Merge Sort:** Preserva la secuencia original. Asigna con `mmap` un búfer que contiene el descriptor `Sequence` seguido de sus elementos, copia los datos, crea un búfer de fusión temporal de $O(n)$ bytes, ejecuta la mezcla y libera el búfer temporal con `munmap` antes de retornar la nueva secuencia.
- **Red-Black Tree Sort:** Construye un árbol LLRB asignando nodos de 40 bytes (`RedBlackNode`: 5 qwords para key, count, color, left, right). Al finalizar, genera la nueva secuencia mediante `rb_to_sequence` y destruye limpiamente todos los nodos del árbol mediante `rb_free` recorriéndolos en post-order con `munmap`.

### 🛡️ Verificación estricta de invariantes (Vía B)
El ejecutable de pruebas no confía en un booleano interno del módulo. La lógica de auditoría reside íntegramente en `test/tree_tests.asm` y `test/heap_tests.asm`, consumiendo las funciones de inspección de `src/inspect.asm`. Tras cada inserción en el árbol, la suite verifica recursivamente:
1. Orden estricto ABB con cotas de ancestros (`min < key < max`).
2. Color negro en la raíz.
3. Ausencia de enlaces rojos consecutivos (si un nodo es rojo, sus hijos no son rojos).
4. Ausencia de enlaces rojos inclinados a la derecha (`!is_red(right)` o bien `is_red(left)`).
5. Misma altura negra en todas las ramas hasta las hojas `NIL`.
6. Conservación exacta de frecuencias (la suma de `count` equivale a la cantidad de inserciones).

### 🌐 Otras implementaciones / Other implementations

Este proyecto también está implementado en otros lenguajes. Explora el [repositorio principal](https://github.com/yorche3/programming_languages) para consultar las demás versiones.

This project is also implemented in other languages. Explore the [main repository](https://github.com/yorche3/programming_languages) to see all the versions.

---

## 🔍 Checklist de validación / Validation checklist

- [x] La suite nativa se ejecutó y su salida real está copiada en este README.
- [x] _Algoritmos y operaciones_ incluye explicación teórica (idea, invariantes, terminación, coste) y ejemplo razonado para cada algoritmo.
- [x] Cada caso de la especificación tiene su fila en _Cobertura de pruebas_.
- [x] Cada desviación del pseudocódigo o de la ubicación esperada está en _Adaptaciones idiomáticas_.
- [x] Cada operación con fallo posible está en _Indicadores de fallo_ y _Algoritmos y operaciones_.
- [x] No hay rutas absolutas del autor, credenciales ni salidas inventadas.
- [x] Los enlaces relativos resuelven dentro del repositorio y el documento es bilingüe.
- [x] Ninguna sección repite en bloque lo que ya dice la especificación.

---

## 📚 Referencias / References

| Tipo / Kind | Referencia / Reference |
|---|---|
| Especificación / Specification | [`08_Efficient_Sort.md`](https://yorche3.github.io/programming_languages/core/algorithms/08_Efficient_Sort/) |
| Primera base del lenguaje / First language reference | `data_structures_basics` — [`../data_structures_basics/README.md`](../data_structures_basics/README.md) |
| Segunda base del lenguaje / Second language reference | `numbers` — [`../../foundations/numbers/README.md`](../../foundations/numbers/README.md) |
| Guía de inicialización / Initialisation guide | [`core/00_Project_Initialization_Guide.md`](https://yorche3.github.io/programming_languages/core/00_Project_Initialization_Guide/) |
| Adaptaciones idiomáticas / Idiomatic adaptations | [`AGENT_Template.md`](https://yorche3.github.io/programming_languages/AGENT_Template/) |
| Validación de la documentación / Documentation validation | [`WORKFLOW.md`](https://yorche3.github.io/programming_languages/WORKFLOW/) |
| Documentación oficial del lenguaje / Language official docs | [NASM Manual](https://www.nasm.us/xdoc/2.16.01/html/nasmdoc0.html) · [Linux Syscalls (x86-64)](https://man7.org/linux/man-pages/man2/syscalls.2.html) |

---

*[← Volver al Roadmap](https://yorche3.github.io/programming_languages/ROADMAP/)*

*🌐 [github.com/yorche3/programming_languages](https://github.com/yorche3/programming_languages) · [GitHub Pages](https://yorche3.github.io/programming_languages/)*

# MyP Compiler

A compiler for **MyP**, a Pascal-inspired imperative language, developed for the Compilation Project at **ENSEIRB-MATMECA – Bordeaux INP (2026–2027)**.

The compiler translates MyP source code into **P-Code** (a stack-machine assembly emulated through C macros). The generated C file is then compiled with GCC into a native executable.

## Implemented Features

| Phase | Topic | Status |
|-------|-------|--------|
| I | Arithmetic expressions | Done |
| II | Types and conversions | Done |
| III | Global variables | Done |
| IV | Conditionals and loops | Done |
| V | Sub-blocks and local variables | Done |
| VI | Functions | Done |
| VII | Nested functions (bonus) | Not implemented |

### Phase I – Arithmetic Expressions
- Integer (`NUM`) and floating-point (`DEC`) constants.
- Operators `+`, `-`, `*`, `/`, unary minus, and parentheses, with correct precedence.
- Boolean operators `&&`, `||`, `!` and comparisons `<`, `>`, `=`, `!=` (booleans are `int` values).

### Phase II – Type Management and Conversions
- Type checking on every expression (`int`, `float`).
- Mixed `int`/`float` operations: the integer operand is automatically converted with `I2F`.
- Invalid operand types are rejected at compile time.

### Phase III – Global Variables
- Typed declarations (`x : int;`) with automatic initialization to `0` / `0.0`.
- Symbol table storing each variable's type, stack offset, and block depth.
- Assignment type checking: an `int` receiving a `float` is an error, while a `float` receiving an `int` is converted.
- Use of an undeclared variable is an error.

### Phase IV – Conditionals and Loops
- `if (cond) inst [else inst]` and `while (cond) inst`.
- Unique labels generated for each conditional and loop.
- Conditions must be of type `int`.
- The dangling-`else` ambiguity is resolved by attaching `else` to the nearest `if`.

### Phase V – Sub-blocks
- Nested `var ... begin ... end;` blocks with their own local variables.
- Block entry and exit are handled with `SAVEBP` / `RESTOREBP`.
- Local symbols are removed from the symbol table when the block ends.
- Access to variables of enclosing blocks by following the chain of saved base pointers.

### Phase VI – Functions
- Function definitions (`function name (a:int, b:int) : int`) with typed parameters.
- Parameters stored at negative offsets from `BP`, return value in a reserved slot.
- Assigning to the function name sets its return value.
- Calls, including nested calls such as `f(g(x), y)`, with checks on the number and the types of arguments.
- Recursion (for example `fact`).

## Technologies

- **C**: compiler implementation
- **Flex**: lexical analysis
- **Bison**: syntax analysis and code generation (syntax-directed translation)
- **P-Code**: target stack machine (`src/PCode/PCode.h`, `PCode.c`)
- **GCC**: compilation of the generated P-Code

## Project Structure

```text
myp-compiler/
├── Makefile                  # Top-level build: builds src/ and copies ./myp
├── src/
│   ├── myp.l                 # Flex lexer
│   ├── myp.y                 # Bison grammar and code generation
│   ├── Table_des_symboles.c/h  # Symbol table (types, offsets, depth, functions)
│   ├── Table_des_chaines.c/h   # String table for identifiers
│   ├── PCode/                # P-Code definition and runtime (PCode.h, PCode.c)
│   └── run                   # Helper script: ./run <name> compiles <name>.myp
├── test/                     # MyP examples (exN.M.myp) and generated P-Code
└── README.md
```

## Requirements

- `gcc`
- `flex`
- `bison`
- `make`

## Build

```bash
make          # builds src/ and copies the compiler to ./myp
make clean    # removes generated files
```

## Usage

The compiler reads MyP source from **standard input** and writes the generated P-Code (a C file) to **standard output**.

1. Translate a MyP program into P-Code:

   ```bash
   ./myp < test/ex6.3.myp > ex6.3_pcode.c
   ```

2. Compile the generated file with the P-Code runtime:

   ```bash
   gcc -I src/PCode -o ex6.3 ex6.3_pcode.c src/PCode/PCode.c
   ```

3. Run it. The program's result (the value of the last expression of the main block) is returned as the **exit code**:

   ```bash
   ./ex6.3 ; echo $?     # prints 3
   ```

## MyP Example

```pascal
program exemple;
{Recursive function}
function
  fact (x:int) : int
  begin
   if (x < 1) fact := 1
        else fact := (x * fact(x-1));
  end;
begin
  fact (3);
end.
```

Comments are written between `{` and `}`. Every instruction ends with `;`.

## Tests

The `test/` directory contains one example per feature, grouped by phase:

| Files | Phase |
|-------|-------|
| `ex1.*` | I – Expressions |
| `ex2.*` | II – Types and conversions |
| `ex3.*` | III – Global variables |
| `ex4.*` | IV – Conditionals and loops |
| `ex5.*` | V – Sub-blocks |
| `ex6.*` | VI – Functions |

Each `exN.M.myp` source comes with its generated `exN.M.pcode` output. To run all examples:

```bash
for f in test/*.myp; do
  ./myp < "$f" > /tmp/out.c && gcc -I src/PCode -o /tmp/out /tmp/out.c src/PCode/PCode.c && timeout 3 /tmp/out
  echo "$f -> exit code $?"
done
```

Some examples are intentional special cases:

- `ex3.3` and `ex3.5` must be **rejected by the compiler** (assigning a `float` to an `int`, and using an undeclared variable).
- `ex4.2` contains a loop that never terminates (`x` is never modified), so it runs until stopped. Hence the `timeout` above.
- `ex5.4` checks variable shadowing: the inner `x` hides the outer one, and the outer value (`0`) is restored after the block.

## Known Limitations

- Phase VII (nested functions) is not implemented.
- Functions return `int` or `float` only; at most 10 parameters per function.
- Errors stop the compilation at the first problem and are reported on `stderr`.
- The P-Code stack has a fixed size (`SIZE` in `PCode.h`).

## Academic Context

**Institution:** ENSEIRB-MATMECA – Bordeaux INP
**Academic Year:** 2026–2027
**Project:** Compilation – MyP to P-Code Compiler

---

*This project is progressively developed through the implementation of the different compiler phases.*

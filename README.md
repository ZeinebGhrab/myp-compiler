<div align="center">

# 🧮 MyP Compiler

**A compiler for MyP, a Pascal-inspired imperative language —
Flex/Bison front end, typed code generation, and a P-Code stack machine target.**

[![C](https://img.shields.io/badge/C-Compiler%20Implementation-A8B9CC?logo=c&logoColor=white)]()
[![Flex](https://img.shields.io/badge/Flex-Lexical%20Analysis-4B8BBE)]()
[![Bison](https://img.shields.io/badge/Bison-Syntax%20Analysis-8E44AD)]()
[![P-Code](https://img.shields.io/badge/P--Code-Stack%20Machine-orange)]()
[![GCC](https://img.shields.io/badge/GCC-Native%20Build-FFC107?logo=gnu&logoColor=black)]()
[![Make](https://img.shields.io/badge/Make-Build%20System-6D00CC)]()
[![Phases](https://img.shields.io/badge/phases-I%20→%20VI%20done-brightgreen.svg)]()
[![ENSEIRB](https://img.shields.io/badge/ENSEIRB--MATMECA-Bordeaux%20INP-003A70)]()

</div>

---

> This README describes **only what is actually implemented and functional today**, with a clear
> explanation of how each piece works. Unimplemented pieces are listed separately in [§3](#3-whats-not-implemented-yet),
> without ever being presented as operational.

## 📑 Table of contents

- [1. Overview](#1-overview)
  - [1.1 What this compiler does](#11-what-this-compiler-does)
  - [1.2 End-to-end compilation flow](#12-end-to-end-compilation-flow)
- [2. Implemented features](#2-implemented-features)
- [3. What's not implemented yet](#3-whats-not-implemented-yet)
- [4. Quick start](#4-quick-start)
- [5. MyP example](#5-myp-example)
- [6. Tests](#6-tests)
- [7. Project structure](#7-project-structure)
- [8. Technologies](#8-technologies)
- [9. Academic context](#9-academic-context)

---

## 1. Overview

### 1.1 What this compiler does

MyP is a small Pascal-inspired language with typed variables (`int`, `float`), arithmetic and boolean expressions, conditionals, loops, sub-blocks and functions. The compiler translates MyP source code into **P-Code**, a stack-machine assembly emulated through C macros (`src/PCode/PCode.h`). The generated C file is then compiled with GCC into a native executable.

### 1.2 End-to-end compilation flow

```text
 prog.myp ──► Flex (myp.l) ──► Bison (myp.y) ──► P-Code (C file) ──► GCC + PCode.c ──► executable
              tokens           parsing, type       printed on           stack machine
                               checking, code      stdout               runtime
                               generation
```

- The compiler reads MyP source from **standard input** and writes P-Code to **standard output**.
- Code is generated while parsing (syntax-directed translation): each grammar action prints the matching P-Code instructions.
- The symbol table (`Table_des_symboles.c`) tracks each variable's type, stack offset and block depth.
- The result of a program (the value of the last expression of the main block) is returned as the **exit code**.

---

## 2. Implemented features

| Phase | Topic | Status |
|-------|-------|--------|
| I | Arithmetic expressions | ✅ Done |
| II | Types and conversions | ✅ Done |
| III | Global variables | ✅ Done |
| IV | Conditionals and loops | ✅ Done |
| V | Sub-blocks and local variables | ✅ Done |
| VI | Functions | ✅ Done |
| VII | Nested functions (bonus) | ❌ Not implemented |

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

---

## 3. What's not implemented yet

- **Phase VII (nested functions)** is not implemented.
- Functions return `int` or `float` only, with at most 10 parameters.
- Errors stop the compilation at the first problem and are reported on `stderr`.
- The P-Code stack has a fixed size (`SIZE` in `PCode.h`).

---

## 4. Quick start

### Requirements

- `gcc`
- `flex`
- `bison`
- `make`

### Build

```bash
make          # builds src/ and copies the compiler to ./myp
make clean    # removes generated files
```

### Compile and run a MyP program

1. Translate a MyP program into P-Code:

   ```bash
   ./myp < test/ex6.3.myp > ex6.3_pcode.c
   ```

2. Compile the generated file with the P-Code runtime:

   ```bash
   gcc -I src/PCode -o ex6.3 ex6.3_pcode.c src/PCode/PCode.c
   ```

3. Run it. The program's result is returned as the **exit code**:

   ```bash
   ./ex6.3 ; echo $?     # prints 3
   ```

---

## 5. MyP example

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

---

## 6. Tests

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

---

## 7. Project structure

```text
myp-compiler/
├── Makefile                    # Top-level build: builds src/ and copies ./myp
├── src/
│   ├── myp.l                   # Flex lexer
│   ├── myp.y                   # Bison grammar and code generation
│   ├── Table_des_symboles.c/h  # Symbol table (types, offsets, depth, functions)
│   ├── Table_des_chaines.c/h   # String table for identifiers
│   ├── PCode/                  # P-Code definition and runtime (PCode.h, PCode.c)
│   └── run                     # Helper script: ./run <name> compiles <name>.myp
├── test/                       # MyP examples (exN.M.myp) and generated P-Code
└── README.md
```

---

## 8. Technologies

- **C**: compiler implementation
- **Flex**: lexical analysis
- **Bison**: syntax analysis and code generation (syntax-directed translation)
- **P-Code**: target stack machine (`src/PCode/PCode.h`, `PCode.c`)
- **GCC**: compilation of the generated P-Code

---

## 9. Academic context

- **Institution:** ENSEIRB-MATMECA – Bordeaux INP 
- **Academic Year:** 2026–2027 
- **Project:** Compilation – MyP to P-Code Compiler

---

*This project is progressively developed through the implementation of the different compiler phases.*
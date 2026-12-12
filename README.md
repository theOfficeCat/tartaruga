# Tartaruga core

Subset muy subsetero de RV32I

## Instrucciones soportadas

### Aritmetico-logicas

- ADD
- SUB
- SLL
- SRL
- SRA
- AND
- OR
- XOR
- SLT
- SLTU
- ADDI
- SLLI
- SRLI
- SRAI
- ANDI
- ORI
- XORI
- SLTI
- SLTIU
- AUIPC
- LUI
- MUL, MULH, MULHSU, MULHU (Zmmul)

### Flow control

- JAL
- JALR
- BEQ
- BNE
- BLT
- BGE
- BLTU
- BGEU

### Memory

- LB, LBU
- LH, LHU
- LW
- SB
- SH
- SW

Los accesos de byte admiten cualquier alineación. Los de media palabra
requieren alineación a 2 bytes; los de palabra, a 4 bytes.

`FENCE` y `FENCE.I` esperan a que terminen las operaciones anteriores,
incluidas las escrituras pendientes en memoria. `FENCE.I` también invalida
la caché de instrucciones y vuelve a buscar desde la instrucción siguiente.

## Excepciones y registros de control

El core arranca en modo máquina. Implementa las seis instrucciones Zicsr,
`MRET`, `ECALL`, `EBREAK` y `WFI` (sin espera). Las excepciones síncronas se
toman en orden: `mepc`, `mcause` y `mtval` registran la excepción, y el
procesador salta a `mtvec` en modo directo. La instrucción que falla no
escribe en el banco de registros ni en memoria.

Los CSR con estado son `mstatus` (MIE/MPIE), `mtvec`, `mscratch`, `mepc`,
`mcause` y `mtval`. `misa`, `mstatush`, `mie`, `mip` y los CSR de
identificación exponen valores fijos. No hay interrupciones, otros modos de
privilegio, contadores ni PMP.

## Ejecutar cosas

### Compilar el core

```
make all
```


### Ejecutar binarios

Compila el programa como un ELF de RV32. El simulador empieza a ejecutar
en la dirección de entrada del ELF. Por ejemplo, con el código en la dirección `0`:

```sh
riscv64-unknown-elf-gcc -march=rv32im -mabi=ilp32 -nostdlib -Wl,-Ttext=0 test.S -o test.elf
make run RUN_ARGS=test.elf
```

El programa indica éxito escribiendo `1` en `0x40000000`, o fallo escribiendo `2`.

### Ejecutar ISA tests

```
cd riscv-tests
autoconf
./configure --prefix=$RISCV/target
make isa
cd ..
./run_isa_tests.sh
```

### Ejecutar pruebas arquitecturales ACT4

Se necesita `mise`, un compilador `riscv64-unknown-elf-gcc` con soporte RV32 y
`sail_riscv_sim` **0.17.1** en el `PATH`. Desde la raíz de Tartaruga:

```sh
git submodule update --init riscv-arch-test
make all
cd riscv-arch-test
mise trust
mise exec -- uv sync --locked
make testgen EXTENSIONS=I,Zmmul,Zicsr,Zifencei
mise exec -- uv run act config/cores/tartaruga/test_config.yaml -e I,Zmmul,Zicsr,Zifencei,Tartaruga
mise exec -- uv run python run_tests.py "$(cat config/cores/tartaruga/run_cmd.txt)" work/tartaruga/elfs --timeout 30
```

ACT4 usa Sail para generar los resultados esperados y ejecuta los ELF
autocomprobables en el simulador RTL. La configuración prueba el subconjunto
implementado. Incluye seis pruebas Zicsr y dos pruebas propias de modo máquina
para los CSR, las excepciones y `MRET`, además de las pruebas de `FENCE` y
`FENCE.I` y las cuatro instrucciones Zmmul. Excluye la batería privilegiada
genérica. El resumen se guarda en
`riscv-arch-test/work/tartaruga/summary.log`.

## Cosas pendientes de hacer

### Simulator

- Generar dumps de texto con el desensamblado de las instrucciones

### Verificacion

- Testbenches de modulos
- Entorno de testing del core

## Assembler

```
riscv64-unknown-elf-as -march=rv32i
```

## Instructions information

[https://msyksphinz-self.github.io/riscv-isadoc/html/rvi.html#sw](https://msyksphinz-self.github.io/riscv-isadoc/html/rvi.html#sw)

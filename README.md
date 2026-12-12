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
- MUL (4 ciclos)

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

- LW
- SW

## Tratamiento de instruccion ilegal

Por ahora sera una NOP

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

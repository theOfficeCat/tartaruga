TOP       := tb_dcache
OBJ_DIR   := obj_dir
EXE       := $(OBJ_DIR)/V$(TOP)

VERILATOR := verilator

SV_SRCS := \
	../../../includes/tartaruga_pkg.sv \
	../../../includes/riscv_pkg.sv \
	../dcache.sv \
	tb_dcache.sv

VERILATOR_FLAGS := \
	--binary \
	--sv \
	--timing \
	--trace \
	--trace-fst \
	--trace-structs \
	--trace-depth 99 \
	--Wno-UNUSEDPARAM \
	--Wno-INITIALDLY \
	-DTB \
	--top-module $(TOP)

all: run

$(EXE): Makefile $(SV_SRCS)
	$(VERILATOR) $(VERILATOR_FLAGS) --Mdir "$(OBJ_DIR)" $(SV_SRCS)
	@test -x "$(EXE)" && touch "$(EXE)"

run: $(EXE)
	"$(abspath $(EXE))"

clean:
	rm -rf -- "$(OBJ_DIR)"
	rm -f -- wave.fst

.PHONY: all run clean

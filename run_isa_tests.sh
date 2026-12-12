#!/bin/bash

rm -rf assembled_tests
mkdir assembled_tests

cp riscv-tests/isa/rv32ui-p* assembled_tests || exit 1
cp riscv-tests/isa/rv32um-p* assembled_tests || exit 1
rm assembled_tests/*.dump
rm assembled_tests/*.commit
rm assembled_tests/*.kanata

rm -rf to_run
mkdir to_run

unsupported=( "fence_i" "lb" "lbu" "lh" "lhu" "ld_st" "st_ld" "ma_data" "sb" "sh" "mulh" "mulhu" "mulhsu" "div" "divu" "rem" "remu" )

failed_tests=()  # array para guardar los fallidos

for test in assembled_tests/rv32u*-p-*;
do
    supported=1
    for unsup in "${unsupported[@]}";
    do
        if [[ ${test##*-p-} == "$unsup" ]]; then
            supported=0
            break
        fi
    done

    if [ $supported -eq 1 ]; then
        tmp_file=$(mktemp)
        if ./run_tartaruga.sh "$test" > "$tmp_file" 2> /dev/null &&
           grep -q "^Execution succeeded$" "$tmp_file"; then
            echo "✅ test $test succeeded"
        else
            echo "❌ test $test failed"
            failed_tests+=("$test")
        fi

        rm -f "$tmp_file"
    fi
done

# Reporte final
total_failed=${#failed_tests[@]}
echo
echo "==============================="
echo "Total failed tests: $total_failed"
if [ "$total_failed" -gt 0 ]; then
    echo "Failed test list:"
    for f in "${failed_tests[@]}"; do
        echo "  - $f"
    done
fi
echo "==============================="

if [ "$total_failed" -gt 0 ]; then
    exit 1
fi

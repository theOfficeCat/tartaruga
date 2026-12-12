#!/bin/bash

rm -rf assembled_tests
mkdir assembled_tests

for suite in rv32ui rv32um; do
    test_files=()
    for test in riscv-tests/isa/"$suite"-p-*; do
        if [[ -f $test && ${test##*/} != *.* ]]; then
            test_files+=("$test")
        fi
    done
    if [ "${#test_files[@]}" -eq 0 ]; then
        echo "No $suite test binaries found in riscv-tests/isa" >&2
        exit 1
    fi
    cp "${test_files[@]}" assembled_tests || exit 1
done

unsupported=( "fence_i" "lb" "lbu" "lh" "lhu" "ld_st" "st_ld" "ma_data" "sb" "sh" "mulh" "mulhu" "mulhsu" "div" "divu" "rem" "remu" )

failed_tests=()  # array para guardar los fallidos
total_run=0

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
        total_run=$((total_run + 1))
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

if [ "$total_run" -eq 0 ]; then
    echo "No supported ISA tests were selected" >&2
    exit 1
fi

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

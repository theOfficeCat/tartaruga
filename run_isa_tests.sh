#!/bin/bash

CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" || exit 1

unsupported=( "fence_i" "lb" "lbu" "lh" "lhu" "ld_st" "st_ld" "ma_data" "sb" "sh" "mulh" "mulhu" "mulhsu" "div" "divu" "rem" "remu" )
test_files=()
for suite in rv32ui rv32um; do
    before=${#test_files[@]}
    for test in riscv-tests/isa/"$suite"-p-*; do
        if [[ ! -f $test || ${test##*/} == *.* ]]; then
            continue
        fi
        for unsup in "${unsupported[@]}"; do
            if [[ ${test##*-p-} == "$unsup" ]]; then
                continue 2
            fi
        done
        test_files+=("$test")
    done
    if [ "${#test_files[@]}" -eq "$before" ]; then
        echo "No supported $suite test binaries found in riscv-tests/isa" >&2
        exit 1
    fi
done

launcher="$PWD/run_tartaruga.sh"
run_dir=$(mktemp -d) || exit 1
trap 'rm -rf -- "$run_dir"' EXIT

failed_tests=()  # array para guardar los fallidos
test_timeout=${ISA_TEST_TIMEOUT:-30s}

for test in "${test_files[@]}"; do
    test_name=${test##*/}
    ln -s -- "$PWD/$test" "$run_dir/$test_name" || exit 1
    tmp_file="$run_dir/simulator.log"
    error_file="$run_dir/simulator.err"
    run_status=0
    (cd -- "$run_dir" && GEN_TRACE=0 timeout --kill-after=1s "$test_timeout" "$launcher" "$test_name") > "$tmp_file" 2> "$error_file" ||
        run_status=$?
    if [ "$run_status" -eq 0 ] && grep -q "^Execution succeeded$" "$tmp_file"; then
        echo "✅ test $test succeeded"
    else
        echo "❌ test $test failed"
        if [ "$run_status" -eq 124 ]; then
            echo "   timed out after $test_timeout"
        fi
        if [ -s "$tmp_file" ]; then
            tail -n 10 -- "$tmp_file"
        fi
        if [ -s "$error_file" ]; then
            tail -n 10 -- "$error_file" >&2
        fi
        failed_tests+=("$test")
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

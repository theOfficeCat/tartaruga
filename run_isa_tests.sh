#!/bin/bash

CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" || exit 1

test_files=()
for suite in rv32ui rv32um; do
    suite_has_tests=0
    for test in riscv-tests/isa/"$suite"-p-*; do
        if [[ -f $test && ${test##*/} != *.* ]]; then
            test_files+=("$test")
            suite_has_tests=1
        fi
    done
    if [ "$suite_has_tests" -eq 0 ]; then
        echo "No $suite test binaries found in riscv-tests/isa" >&2
        exit 1
    fi
done

launcher="$PWD/run_tartaruga.sh"
run_dir=$(mktemp -d) || exit 1
trap 'rm -rf -- "$run_dir"' EXIT

unsupported=( "fence_i" "lb" "lbu" "lh" "lhu" "ld_st" "st_ld" "ma_data" "sb" "sh" "mulh" "mulhu" "mulhsu" "div" "divu" "rem" "remu" )

failed_tests=()  # array para guardar los fallidos
total_run=0
test_timeout=${ISA_TEST_TIMEOUT:-30s}

for test in "${test_files[@]}";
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
        test_name=${test##*/}
        ln -s -- "$PWD/$test" "$run_dir/$test_name" || exit 1
        tmp_file="$run_dir/simulator.log"
        error_file="$run_dir/simulator.err"
        run_status=0
        (cd -- "$run_dir" && timeout --kill-after=1s "$test_timeout" "$launcher" "$test_name") > "$tmp_file" 2> "$error_file" ||
            run_status=$?
        if [ "$run_status" -eq 0 ] && grep -q "^Execution succeeded$" "$tmp_file"; then
            echo "✅ test $test succeeded"
        else
            echo "❌ test $test failed"
            if [ "$run_status" -eq 124 ]; then
                echo "   timed out after $test_timeout"
            fi
            if [ -s "$error_file" ]; then
                tail -n 10 -- "$error_file" >&2
            fi
            failed_tests+=("$test")
        fi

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

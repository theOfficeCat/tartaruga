#!/bin/bash

if [ $# -eq 0 ]; then
    echo "Usage: $0 <path_to_program>"
    exit 1
fi

script_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || exit 1
BINARY="$script_dir/obj_dir/Vtop"

# Ejecutar el binario con el argumento
GEN_TRACE="${GEN_TRACE:-1}" "$BINARY" "$1"

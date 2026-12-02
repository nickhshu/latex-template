#!/usr/bin/env bash

# Flatten `default.tex` into a single file `flat.tex` and formats it.

# Requires latexpand and latexindent (both included in TeX Live).

# Usage: flatten.sh [-i INPUT] [-o OUTPUT] [-c CONFIG]
#
# - `INPUT` is the file to flatten. Defaults to `default.tex` in the same
#   directory as this script).
# - `OUTPUT` is the file to generate, which will be overwritten if it already
#   exists. Defaults to `flat.tex` in the same directory as this script.
# - `CONFIG` is the latexindent settings file. Defaults to`.latexindent.yaml`
#   in the parent directory of this script.
#
# Relative paths are resolved against the current working directory.

set -euo pipefail

usage() {
    echo "usage: $0 [-i INPUT] [-o OUTPUT] [-c CONFIG]" >&2
    exit 2
}

# Get the absolute version of a path
abs_path() {
    case $1 in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s\n' "$PWD/$1" ;;
    esac
}

# Parse command-line arguments and set defaults
script_dir=$(cd "$(dirname "$0")" && pwd)

input=$script_dir/default.tex
output=$script_dir/flat.tex
config=$script_dir/../.latexindent.yaml

while getopts 'i:o:c:' opt; do
    case $opt in
    i) input=$OPTARG ;;
    o) output=$OPTARG ;;
    c) config=$OPTARG ;;
    *) usage ;;
    esac
done
shift $((OPTIND - 1))
if (($# > 0)); then
    usage
fi

input=$(abs_path "$input")
output=$(abs_path "$output")
config=$(abs_path "$config")

# Check that the files exist
for file in "$input" "$config"; do
    if [[ ! -f $file ]]; then
        echo "error: $file not found" >&2
        exit 1
    fi
done

# latexpand resolves `\subimport` paths relative to the working directory, so
# `cd` to the input file's directory
cd "$(dirname "$input")"

# Create a temporary directory. We will write the flattened file to that
# directory so that latexindent can read it.
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

# Flatten the input file using latexpand and print it to a temporary file
latexpand --fatal --empty-comments "$input" |
    sed -E -e '/^[[:space:]]*%[[:space:]]*$/d' -e 's/[[:space:]]+$//' |
    cat -s |
    sed '/./,$!d' \
        >"$tmpdir/minimal.tex"
# - `--empty-comments` keeps the `%` at line ends.
# - The first `sed` deletes lines containing only `%` and trailing whitespace.
# - `cat -s` squeezes runs of blank lines into one.
# - The last `sed` deletes leading blank lines.

# Format the temporary file using latexindent and write it to the output file
latexindent -s -g /dev/null -l="$config" -o="$output" "$tmpdir/minimal.tex"
# - `-s` suppresses terminal output.
# - `-g /dev/null` prevents latexindent from creating `indent.log`.
# - `-o` writes the result to the output  file.

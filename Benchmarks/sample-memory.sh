#!/bin/zsh
set -eu
set -o pipefail

binary="$1"
root="$2"
trials="$3"
repeats="$4"
cases="$5"
storage="$(mktemp -d "$root/fixtures.XXXXXXXX")"
printf 'entries_per_variety\treadings_per_variety\tselections_per_reading\ttrial\tfile_bytes\toperation\tcalls\tms_per_call\trss_before_bytes\trss_after_bytes\tpeak_before_bytes\tpeak_after_bytes\tconsumed_count\n'
for spec in ${(s:,:)cases}; do
    fields=(${(s/:/)spec})
    if [[ "${#fields}" != 3 || "${fields[1]}" != <3-> || "${fields[2]}" != <3-> || "${fields[3]}" != <1-4> ]]; then
        print -u2 "Invalid workload $spec. Expected entries:readings:selections."
        exit 2
    fi
    entries="${fields[1]}"
    readings="${fields[2]}"
    selections="${fields[3]}"
    file="$storage/$entries-$readings-$selections.json"
    for (( trial = 0; trial <= trials; trial++ )); do
        mode=sample
        if (( trial == 0 )); then mode=validate; fi
        construction="$("$binary" construct "$file" "$entries" "$readings" "$selections" "$repeats" "$mode")"
        bytes="$(stat -f %z "$file")"
        prefix="$entries"$'\t'"$readings"$'\t'"$selections"$'\t'"$trial"$'\t'"$bytes"$'\t'
        printf '%s\n' "$construction" | awk -v prefix="$prefix" '{print prefix $0}'
        "$binary" operate "$file" "$entries" "$readings" "$selections" "$repeats" "$mode" | awk -v prefix="$prefix" '{print prefix $0}'
    done
done

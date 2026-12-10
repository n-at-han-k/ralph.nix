#!/usr/bin/env bash

if [ ! -x "${1:-}" ]; then
  exit 1
fi

plan_complete="$1"
failed=0
tmp=$(mktemp -d)

check() {
  name="$1"
  expected="$2"
  shift 2
  printf '%s\n' "$@" > "$tmp/plan.md"
  "$plan_complete" "$tmp/plan.md"
  got=$?
  if [ "$got" != "$expected" ]; then
    echo "FAIL: $name want=$expected got=$got"
    failed=1
  fi
}

check "all-done" 0 '- [x] a' '- [x] b'
check "all-done-uppercase" 0 '- [X] a'
check "mixed-case-done" 0 '- [x] a' '- [X] b' '  - [x] nested'
check "open-and-done" 1 '- [ ] a' '- [x] b'
check "only-open" 1 '- [ ] a' '- [ ] b'
check "no-checkboxes" 1 '- plain bullet'
check "empty" 1

"$plan_complete" "$tmp/missing.md"
got=$?
if [ "$got" != "1" ]; then
  echo "FAIL: missing-file want=1 got=$got"
  failed=1
fi

"$plan_complete"
got=$?
if [ "$got" != "1" ]; then
  echo "FAIL: no-arg want=1 got=$got"
  failed=1
fi

rm -rf "$tmp"

if [ "$failed" -ne 0 ]; then
  exit 1
fi

echo "plan-complete tests passed"

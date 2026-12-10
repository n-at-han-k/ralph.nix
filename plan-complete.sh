#!/usr/bin/env bash

if [ ! -f "${1:-}" ]; then
  exit 1
fi

checkboxes=$(grep -Eo -- '- \[[ xX]\]' "$1" | tr 'X' 'x' | sort -u)

if [ "$checkboxes" = '- [x]' ]; then
  exit 0
fi

exit 1

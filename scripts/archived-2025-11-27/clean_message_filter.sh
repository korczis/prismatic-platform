#!/bin/bash
set -Eeuo pipefail

# ARCHER SUPREME Message Filter - Clean ASCII escape sequences
# This script removes ANSI escape sequences from commit messages

# Read the commit message from stdin
message=$(cat)

# Clean ANSI escape sequences step by step
# Remove common ANSI color codes like [38;2;248;248;242m
cleaned=$(echo "$message" | sed -E 's/\x1b\[[0-9;]*[mGKH]//g')

# Remove specific patterns like [38;2;nnn;nnn;nnnm and [0m
cleaned=$(echo "$cleaned" | sed -E 's/\[38;2;[0-9]+;[0-9]+;[0-9]+m//g')
cleaned=$(echo "$cleaned" | sed -E 's/\[0m//g')

# Remove any remaining control characters except newlines
cleaned=$(echo "$cleaned" | tr -d '\000-\010\013\014\016-\037\177')

# Remove excessive whitespace while preserving intentional formatting
cleaned=$(echo "$cleaned" | sed -E 's/[[:space:]]+/ /g' | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')

# Output the cleaned message
echo "$cleaned"
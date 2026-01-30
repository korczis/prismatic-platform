#!/bin/bash
set -Eeuo pipefail

# ARCHER SUPREME Git Message Cleaner
# Strips ASCII escape sequences and color codes from commit messages

# Get the current commit message
current_message=$(git log --format=%B -n 1 HEAD)

# Clean the message by removing ANSI escape sequences
clean_message=$(echo "$current_message" | sed -E 's/\x1b\[[0-9;]*[mGKH]//g' | sed -E 's/\[38;2;[0-9;]*m//g' | sed -E 's/\[0m//g')

# Remove any remaining control characters
clean_message=$(echo "$clean_message" | tr -d '\033' | tr -d '\x00-\x1f\x7f')

# Update the commit message
git commit --amend -m "$clean_message"

echo "Cleaned commit message: $clean_message"
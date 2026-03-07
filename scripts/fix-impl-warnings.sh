#!/bin/bash
set -euo pipefail
# Script to remove redundant @impl true annotations from trait files
# These cause "redefining @impl attribute" warnings

set -Eeuo pipefail

TRAITS_DIR="apps/prismatic_traits/lib/prismatic_traits"
FIXED_COUNT=0

# Find all .ex files in the traits directory (excluding trait_behaviour.ex)
for file in $(find "$TRAITS_DIR" -name "*.ex" -type f ! -name "trait_behaviour.ex"); do
    # Check if this file uses TraitBehaviour and has @impl true before overridden functions
    if grep -q "use PrismaticTraits.TraitBehaviour" "$file"; then
        # Create a temporary file for modifications
        tmpfile=$(mktemp)
        modified=false

        # Process the file line by line
        # We need to remove @impl true lines that come before def prompt_instructions or def handle_event
        # when they are override implementations (not the first definition in the file)

        # Use awk to remove @impl true that appears before prompt_instructions or handle_event
        # but only after the use PrismaticTraits.TraitBehaviour line
        awk '
        BEGIN { after_use = 0; prev_line = ""; hold_impl = 0 }
        /use PrismaticTraits.TraitBehaviour/ { after_use = 1 }
        {
            if (after_use == 1) {
                if (/^[[:space:]]*@impl true[[:space:]]*$/) {
                    # Hold this line, check if next is an override function
                    hold_impl = 1
                    prev_line = $0
                    next
                }
                if (hold_impl == 1) {
                    hold_impl = 0
                    # Check if this is an override function (prompt_instructions or handle_event)
                    if (/^[[:space:]]*def (prompt_instructions|handle_event)/) {
                        # Skip the @impl true line, print current line
                        print $0
                    } else {
                        # Print both the held @impl line and current line
                        print prev_line
                        print $0
                    }
                    next
                }
            }
            print $0
        }
        ' "$file" > "$tmpfile"

        # Check if file was modified
        if ! diff -q "$file" "$tmpfile" > /dev/null 2>&1; then
            mv "$tmpfile" "$file"
            FIXED_COUNT=$((FIXED_COUNT + 1))
            echo "Fixed: $file"
        else
            rm "$tmpfile"
        fi
    fi
done

echo ""
echo "Fixed $FIXED_COUNT files"
echo ""
echo "Verifying compilation..."
mix compile 2>&1 | grep -c "redefining @" || echo "0 warnings"

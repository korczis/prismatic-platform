#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# Session 8: Analyze multi-alias patterns to classify Pattern A vs Pattern B

echo "=== Session 8: Multi-Alias Pattern Analysis ==="
echo ""

# Extract unique file:line combinations
awk '{print $2}' /tmp/session8-all-warnings.txt | sort | uniq -c | sort -rn > /tmp/session8-locations.txt

echo "Locations with multiple unused aliases (Pattern A or B candidates):"
grep -v "^ *1 " /tmp/session8-locations.txt

echo ""
echo "=== Detailed Analysis ==="
echo ""

# For each location with multiple warnings, check the source
> /tmp/session8-pattern-a.txt
> /tmp/session8-pattern-b.txt

while read count location; do
  if [ "$count" -gt 1 ]; then
    # Extract file and line
    file=$(echo "$location" | cut -d: -f1)
    line=$(echo "$location" | cut -d: -f2)

    # Read the source line
    source_line=$(sed -n "${line}p" "$file" 2>/dev/null)

    # Count total aliases on that line
    total_aliases=$(echo "$source_line" | grep -o ',' | wc -l)
    total_aliases=$((total_aliases + 1))

    # Get list of unused aliases at this location
    unused=$(grep "$location" /tmp/session8-all-warnings.txt | awk -F'|' '{print $2}' | tr '\n' ',' | sed 's/,$//')

    echo "Location: $location"
    echo "Source: $source_line"
    echo "Total aliases: $total_aliases, Unused: $count"
    echo "Unused list: $unused"
    echo ""

    # Classify as Pattern A or B
    if [ "$count" -eq "$total_aliases" ]; then
      echo "PATTERN B: All aliases unused - can remove entire line"
      echo "$location | $count/$total_aliases | $source_line" >> /tmp/session8-pattern-b.txt
    else
      echo "PATTERN A: Partial removal needed - surgical extraction"
      echo "$location | $count/$total_aliases | $source_line" >> /tmp/session8-pattern-a.txt
    fi
    echo "---"
  fi
done < /tmp/session8-locations.txt

echo ""
echo "=== Classification Summary ==="
echo ""
echo "Pattern A (Partial Removal) - $(wc -l < /tmp/session8-pattern-a.txt) locations"
echo "Pattern B (Full Removal) - $(wc -l < /tmp/session8-pattern-b.txt) locations"
echo ""
echo "Files generated:"
echo "  - /tmp/session8-pattern-a.txt"
echo "  - /tmp/session8-pattern-b.txt"
echo "  - /tmp/session8-locations.txt"

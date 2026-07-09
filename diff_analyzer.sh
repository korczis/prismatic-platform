#!/bin/bash
# diff_analyzer.sh — Phase 2 Merge Diff Analysis
# Computes line-count diffs for 83 command↔skill pairs
# Classifies as AUTO (<50 lines) vs MANUAL (>=50 lines)

set -euo pipefail

COMMANDS_DIR=".claude/commands"
SKILLS_DIR=".claude/skills"
OUTPUT_CSV="command_skill_diff_analysis.csv"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}Phase 2 Diff Analysis: Commands ↔ Skills${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""

# Initialize CSV
echo "command_name,cmd_body_lines,skill_body_lines,diff_lines,category,recommendation,status" > "$OUTPUT_CSV"

AUTO_COUNT=0
MANUAL_COUNT=0
UNPAIRED=0
ERROR_COUNT=0

# Extract body from a file (lines after second --- separator)
extract_body_lines() {
    local file="$1"
    if [ ! -f "$file" ]; then
        echo "0"
        return
    fi

    # Find second --- separator
    local second_sep=$(awk '/^---$/ {count++; if (count==2) {print NR; exit}}' "$file" 2>/dev/null)
    if [ -z "$second_sep" ]; then
        echo "0"
        return
    fi

    # Count lines after separator
    tail -n +$((second_sep + 1)) "$file" 2>/dev/null | wc -l | tr -d ' '
}

# Process each .md file in commands/
for cmd_file in "$COMMANDS_DIR"/*.md; do
    [ -f "$cmd_file" ] || continue

    # Skip JSON, README, and .cmd.md symlinks
    case "$(basename "$cmd_file")" in
        README.md|*.json|*.cmd.md) continue ;;
    esac

    cmd_name=$(basename "$cmd_file" .md)
    skill_file="$SKILLS_DIR/$cmd_name/SKILL.md"

    # Get body line counts
    cmd_lines=$(extract_body_lines "$cmd_file")

    if [ ! -f "$skill_file" ]; then
        echo "$cmd_name,$cmd_lines,N/A,N/A,UNPAIRED,DELETE .md,UNPAIRED" >> "$OUTPUT_CSV"
        ((UNPAIRED++))
        continue
    fi

    skill_lines=$(extract_body_lines "$skill_file")

    # Check for parse errors
    if [ "$cmd_lines" = "0" ] && [ "$skill_lines" = "0" ]; then
        echo "$cmd_name,$cmd_lines,$skill_lines,0,ERROR,MANUAL REVIEW,PARSE_ERROR" >> "$OUTPUT_CSV"
        ((ERROR_COUNT++))
        continue
    fi

    # Compute diff
    diff_lines=$((cmd_lines > skill_lines ? cmd_lines - skill_lines : skill_lines - cmd_lines))

    # Classify
    if [ "$diff_lines" -lt 50 ]; then
        category="AUTO"
        if [ "$cmd_lines" -gt "$skill_lines" ]; then
            recommendation="BACKPORT_MERGE"
        else
            recommendation="KEEP_SKILL"
        fi
        ((AUTO_COUNT++))
        status="✅"
    else
        category="MANUAL"
        if [ "$cmd_lines" -gt "$((skill_lines * 2))" ]; then
            recommendation="SIGNIFICANT_CONTENT_LOSS_RISK"
        else
            recommendation="MANUAL_MERGE_REVIEW"
        fi
        ((MANUAL_COUNT++))
        status="⚠️"
    fi

    echo "$cmd_name,$cmd_lines,$skill_lines,$diff_lines,$category,$recommendation,$status" >> "$OUTPUT_CSV"

    # Print progress
    if [ $((AUTO_COUNT + MANUAL_COUNT + UNPAIRED + ERROR_COUNT)) -eq 1 ] || [ $((((AUTO_COUNT + MANUAL_COUNT + UNPAIRED + ERROR_COUNT)) % 10)) -eq 0 ]; then
        printf "."
    fi
done

echo ""
echo ""
echo -e "${GREEN}✅ Analysis complete!${NC}"
echo ""
echo "Summary:"
echo "  AUTO pairs (< 50 line diff):   $AUTO_COUNT"
echo "  MANUAL pairs (>= 50 line diff): $MANUAL_COUNT"
echo "  Unpaired (no SKILL.md):         $UNPAIRED"
echo "  Parse errors:                   $ERROR_COUNT"
echo "  Total processed:                $((AUTO_COUNT + MANUAL_COUNT + UNPAIRED + ERROR_COUNT))"
echo ""
echo "Output CSV: $OUTPUT_CSV"
echo ""
echo "Top 10 largest diffs (MANUAL review candidates):"
echo ""
tail -n +2 "$OUTPUT_CSV" | grep "MANUAL" | sort -t, -k4 -rn | head -10 | while IFS=, read cmd cmd_l skill_l diff cat rec stat; do
    printf "  %-30s cmd: %4d  skill: %4d  diff: %4d\n" "$cmd" "$cmd_l" "$skill_l" "$diff"
done
echo ""
echo "AUTO merge candidates:"
echo ""
tail -n +2 "$OUTPUT_CSV" | grep "AUTO" | sort -t, -k4 -rn | while IFS=, read cmd cmd_l skill_l diff cat rec stat; do
    printf "  %-30s cmd: %4d  skill: %4d  diff: %4d  → %s\n" "$cmd" "$cmd_l" "$skill_l" "$diff" "$rec"
done

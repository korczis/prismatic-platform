#!/bin/bash
set -euo pipefail

cd .claude/commands

{
    echo "command_name,cmd_body_lines,skill_body_lines,diff_lines,category"

    for f in *.md; do
        case "$f" in
            *.cmd.md|README.md) continue ;;
        esac

        cmd_name="${f%.md}"

        # Skip if no SKILL.md exists
        if [ ! -f "../skills/$cmd_name/SKILL.md" ]; then
            continue
        fi

        # Count lines after second --- in both files
        cmd_lines=$(tail -n +$(awk '/^---$/ {c++; if(c==2){print NR+1; exit}}' "$f") "$f" 2>/dev/null | wc -l | tr -d ' ')
        skill_lines=$(tail -n +$(awk '/^---$/ {c++; if(c==2){print NR+1; exit}}' "../skills/$cmd_name/SKILL.md") "../skills/$cmd_name/SKILL.md" 2>/dev/null | wc -l | tr -d ' ')

        diff=$((cmd_lines > skill_lines ? cmd_lines - skill_lines : skill_lines - cmd_lines))

        if [ "$diff" -lt 50 ]; then
            category="AUTO"
        else
            category="MANUAL"
        fi

        echo "$cmd_name,$cmd_lines,$skill_lines,$diff,$category"
    done
} > ../analysis.csv

echo "Done. Results:"
wc -l ../analysis.csv
echo ""
echo "Sample AUTO:"
grep ",AUTO" ../analysis.csv | head -3
echo ""
echo "Sample MANUAL:"
grep ",MANUAL" ../analysis.csv | head -5 | sort -t, -k4 -rn

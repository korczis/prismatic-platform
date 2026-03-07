#!/bin/bash
set -euo pipefail
# Migration Script: Commands to Skills
# Converts .claude/commands/*.md to .claude/skills/<name>/SKILL.md format
# Created: 2026-01-26
# Author: ARCHER SUPREME

set -Eeuo pipefail

COMMANDS_DIR="${1:-.claude/commands}"
SKILLS_DIR="${2:-.claude/skills}"
AIAD_COMMANDS_DIR="${3:-.aiad/commands}"

# Counters
MIGRATED=0
SKIPPED=0
ERRORS=0

# Temp file for tracking processed skills
PROCESSED_FILE=$(mktemp)
trap "rm -f $PROCESSED_FILE" EXIT

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "========================================"
echo "Commands to Skills Migration"
echo "========================================"
echo "Source: $COMMANDS_DIR"
echo "Target: $SKILLS_DIR"
echo "AIAD Source: $AIAD_COMMANDS_DIR"
echo "========================================"
echo ""

# Create skills directory if it doesn't exist
mkdir -p "$SKILLS_DIR"

# Function to check if skill was already processed
is_processed() {
    grep -q "^$1$" "$PROCESSED_FILE" 2>/dev/null
}

# Function to mark skill as processed
mark_processed() {
    echo "$1" >> "$PROCESSED_FILE"
}

# Function to extract skill name from filename
get_skill_name() {
    local filename="$1"
    # Remove .cmd.md or .md extension
    local name="${filename%.cmd.md}"
    name="${name%.md}"
    echo "$name"
}

# Function to extract description from file content
extract_description() {
    local file="$1"
    local description=""

    # Try to extract from YAML frontmatter first
    if head -1 "$file" | grep -q "^---"; then
        description=$(sed -n '/^---$/,/^---$/p' "$file" | grep "^description:" | sed 's/^description: *//' | head -1)
    fi

    # If no frontmatter description, try to get from Purpose section
    if [ -z "$description" ]; then
        description=$(grep -A2 "^## Purpose" "$file" 2>/dev/null | tail -1 | head -c 200)
    fi

    # If still no description, try to get from first paragraph after title
    if [ -z "$description" ]; then
        description=$(grep -v "^#" "$file" | grep -v "^---" | grep -v "^\*\*" | grep -v "^|" | grep -v "^$" | head -1 | head -c 200)
    fi

    # If still no description, use default
    if [ -z "$description" ]; then
        description="Claude Code skill for this command"
    fi

    # Clean up the description - remove markdown, quotes, etc.
    description=$(echo "$description" | sed 's/[*`]//g' | tr -d '\n' | head -c 200)

    echo "$description"
}

# Function to create SKILL.md with frontmatter
create_skill() {
    local skill_name="$1"
    local source_file="$2"
    local actual_file="$3"

    local skill_dir="$SKILLS_DIR/$skill_name"
    local skill_file="$skill_dir/SKILL.md"

    # Create skill directory
    mkdir -p "$skill_dir"

    # Extract description
    local description
    description=$(extract_description "$actual_file")

    # Check if content already has frontmatter
    if head -1 "$actual_file" | grep -q "^---"; then
        # Content has frontmatter, check if it has name field
        if sed -n '/^---$/,/^---$/p' "$actual_file" | grep -q "^name:"; then
            # Already has name, just copy content
            cp "$actual_file" "$skill_file"
        else
            # Add name to existing frontmatter
            {
                echo "---"
                echo "name: $skill_name"
                sed -n '2,/^---$/p' "$actual_file"
                sed '1,/^---$/d' "$actual_file" | sed '1,/^---$/d'
            } > "$skill_file"
        fi
    else
        # No frontmatter, add new one
        {
            echo "---"
            echo "name: $skill_name"
            echo "description: $description"
            echo "---"
            echo ""
            cat "$actual_file"
        } > "$skill_file"
    fi

    echo -e "${GREEN}[MIGRATED]${NC} $skill_name (from $source_file)"
    MIGRATED=$((MIGRATED + 1))
}

# Process regular .md files (non-symlinks)
echo "Processing regular .md files..."
echo "--------------------------------"

for file in "$COMMANDS_DIR"/*.md; do
    [ -e "$file" ] || continue

    filename=$(basename "$file")

    # Skip README.md
    if [ "$filename" = "README.md" ]; then
        echo -e "${YELLOW}[SKIPPED]${NC} README.md (not a command)"
        SKIPPED=$((SKIPPED + 1))
        continue
    fi

    # Skip .json files (matched by *.md but might have been renamed)
    case "$filename" in
        *.json) continue ;;
    esac

    # Skip if it's a symlink
    if [ -L "$file" ]; then
        continue
    fi

    skill_name=$(get_skill_name "$filename")

    # Skip if already processed
    if is_processed "$skill_name"; then
        echo -e "${YELLOW}[SKIPPED]${NC} $skill_name (duplicate)"
        SKIPPED=$((SKIPPED + 1))
        continue
    fi

    # Check file exists and is readable
    if [ ! -r "$file" ]; then
        echo -e "${RED}[ERROR]${NC} Failed to read $file"
        ERRORS=$((ERRORS + 1))
        continue
    fi

    create_skill "$skill_name" "$filename" "$file"
    mark_processed "$skill_name"
done

echo ""
echo "Processing symlinks to AIAD commands..."
echo "----------------------------------------"

# Process symlinks (*.cmd.md files that link to .aiad/commands/)
for file in "$COMMANDS_DIR"/*.cmd.md; do
    [ -e "$file" ] || continue

    filename=$(basename "$file")

    skill_name=$(get_skill_name "$filename")

    # Skip if already processed (regular .md version takes precedence)
    if is_processed "$skill_name"; then
        echo -e "${YELLOW}[SKIPPED]${NC} $skill_name (has .md version)"
        SKIPPED=$((SKIPPED + 1))
        continue
    fi

    # Determine the actual file to read
    if [ -L "$file" ]; then
        # It's a symlink - follow it
        target=$(readlink "$file")

        # Resolve relative path
        if [[ "$target" == ../* ]]; then
            actual_file="$COMMANDS_DIR/$target"
        else
            actual_file="$target"
        fi
    else
        # Regular .cmd.md file
        actual_file="$file"
    fi

    # Check file exists and is readable
    if [ ! -r "$actual_file" ]; then
        echo -e "${RED}[ERROR]${NC} Failed to read target of $file -> $actual_file"
        ERRORS=$((ERRORS + 1))
        continue
    fi

    create_skill "$skill_name" "$filename" "$actual_file"
    mark_processed "$skill_name"
done

echo ""
echo "========================================"
echo "Migration Complete!"
echo "========================================"
echo -e "Migrated: ${GREEN}$MIGRATED${NC}"
echo -e "Skipped:  ${YELLOW}$SKIPPED${NC}"
echo -e "Errors:   ${RED}$ERRORS${NC}"
echo "========================================"
echo ""
echo "Skills directory: $SKILLS_DIR"
echo ""

# List created skills
echo "Created skills:"
echo "---------------"
ls -1 "$SKILLS_DIR" 2>/dev/null | sort | while read skill; do
    if [ -d "$SKILLS_DIR/$skill" ]; then
        echo "  - $skill"
    fi
done

exit 0

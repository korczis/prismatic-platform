#!/bin/bash
set -euo pipefail
#
# Project Synapse: Universal AI Context Sync
#
# This script generates a context.json file for a specified AI tool,
# providing a dynamic map of the Prismatic Platform project.
# It is designed to be extensible for multiple AI providers.
#

set -euo pipefail

# --- Configuration ---
TARGET_AI=$1
PROJECT_ROOT=$(pwd)
MCP_WEBHOOK_URL=${MCP_WEBHOOK_URL:-"http://localhost:4000/webhooks/mcp/context-sync"}


# --- Validation ---
if [ -z "$TARGET_AI" ]; then
    echo "❌ Error: No target AI specified."
    echo "Usage: $0 [gemini|claude]"
    exit 1
fi

OUTPUT_DIR=".$TARGET_AI"
OUTPUT_FILE="$OUTPUT_DIR/context.json"

if [ ! -d "$OUTPUT_DIR" ]; then
    echo "❌ Error: Target directory '$OUTPUT_DIR' does not exist."
    echo "Please create it first."
    exit 1
fi


# --- Data Gathering ---
echo "---"
echo "🚀 Generating context for '$TARGET_AI'..."
echo "Output file: $OUTPUT_FILE"

PROJECT_NAME=$(awk -F'# ' '/^# Prismatic Platform/ {print $2}' README.md | head -n 1)
PROJECT_DESC=$(awk '/^### Enterprise-Grade AI-Orchestrated Development & Intelligence Platform/ {print substr($0, 5)}' README.md | head -n 1)
LAST_UPDATED=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

echo "Project Name: $PROJECT_NAME"
echo "Description: $PROJECT_DESC"
echo "---"


# --- JSON Generation ---
# Using a template and cat to create the JSON file.
cat > "$OUTPUT_FILE" << EOF
{
  "projectName": "$PROJECT_NAME",
  "description": "$PROJECT_DESC",
  "lastUpdated": "$LAST_UPDATED",
  "syncedFor": "$TARGET_AI",
  "knowledgeSources": [
    "README.md",
    ".claude/KNOWLEDGE_INDEX.md",
    "BUSINESS_VALUE_SUMMARY.md",
    "INTENT.md",
    "GLOSSARY.md",
    "docs/architecture/README.md"
  ],
  "registries": {
    "agents": ".claude/AGENT_REGISTRY.md",
    "commands": ".claude/COMMAND_REGISTRY.md",
    "aiad_manifest": ".aiad/manifest.toml"
  },
  "entrypoints": {
    "task_runner": "justfile",
    "main_api": "apps/prismatic/lib/prismatic/application.ex",
    "web_ui": "apps/prismatic_web/lib/prismatic_web/application.ex"
  }
}
EOF

echo "✅ Successfully generated context file for '$TARGET_AI'."


# --- MCP Notification (Pillar 4) ---
# Notify the running platform of context updates via webhook.
# Silently fails if the server is not running (expected in CI/offline).
curl -sf -X POST \
  -H "Content-Type: application/json" \
  -d "{\"event\":\"ai_context_updated\",\"target\":\"$TARGET_AI\",\"timestamp\":\"$LAST_UPDATED\"}" \
  "$MCP_WEBHOOK_URL" \
  -o /dev/null 2>/dev/null && echo "✅ MCP notification sent." || :

echo "---"

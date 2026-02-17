#!/bin/bash
#
# Project Synapse: Universal AI Context Sync
#
# This script generates a context.json file for a specified AI tool,
# providing a dynamic map of the Prismatic Platform project.
# It is designed to be extensible for multiple AI providers.
#

set -e

# --- Configuration ---
TARGET_AI=$1
PROJECT_ROOT=$(pwd)
# IMPORTANT: This is a placeholder. Replace with the actual MCP endpoint.
MCP_WEBHOOK_URL=${MCP_WEBHOOK_URL:-"MCP_WEBHOOK_URL_PLACEHOLDER"}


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
if [ "$MCP_WEBHOOK_URL" != "MCP_WEBHOOK_URL_PLACEHOLDER" ] && [ -n "$MCP_WEBHOOK_URL" ]; then
    echo "🔗 Notifying MCP server of context update..."
    
    # Using curl to send a POST request with a simple JSON payload.
    # The payload informs the MCP server which context was updated.
    curl -s -X POST \
      -H "Content-Type: application/json" \
      -d "{\"event\":\"ai_context_updated\",\"target\":\"$TARGET_AI\",\"timestamp\":\"$LAST_UPDATED\"}" \
      "$MCP_WEBHOOK_URL" \
      -o /dev/null -w "MCP Notification Status: %{http_code}\n" || echo "⚠️  curl command failed. Is it installed?"
      
    echo "✅ MCP notification sent."
else
    echo "⚠️  MCP webhook URL not configured. Skipping notification."
fi

echo "---"

#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

# MCP stdio proxy - Bridges stdio to HTTP JSON-RPC endpoint
# Usage: Called by Claude Desktop/Kilocode as MCP server

# Configuration
MCP_ENDPOINT="${MCP_ENDPOINT:-http://localhost:4000/api/mcp/jsonrpc}"
CONTENT_TYPE="Content-Type: application/json"

# Read from stdin and forward to HTTP endpoint
while IFS= read -r line || [[ -n "$line" ]]; do
    # Skip empty lines
    if [ -z "$line" ]; then
        continue
    fi

    # Forward JSON-RPC request to HTTP endpoint and output response
    response=$(curl -s -X POST \
        -H "$CONTENT_TYPE" \
        -d "$line" \
        "$MCP_ENDPOINT")

    # Output response to stdout
    echo "$response"
done

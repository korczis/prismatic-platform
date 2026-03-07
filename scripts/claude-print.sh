#!/usr/bin/env bash
set -euo pipefail
# Claude Print Mode Wrapper
# Workaround for TTY/raw mode issues in interactive mode
# Usage: claude-print "your prompt here"

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default options
OUTPUT_FORMAT="text"
MODEL=""
CONTINUE_SESSION=""
EXTRA_ARGS=""

usage() {
    echo -e "${BLUE}Claude Print Mode Wrapper${NC}"
    echo ""
    echo "Usage: claude-print [options] \"prompt\""
    echo ""
    echo "Options:"
    echo "  -j, --json         Output in JSON format"
    echo "  -s, --stream       Stream JSON output"
    echo "  -c, --continue     Continue last session"
    echo "  -m, --model MODEL  Use specific model (sonnet, opus, haiku)"
    echo "  -h, --help         Show this help"
    echo ""
    echo "Examples:"
    echo "  claude-print \"Explain this code\""
    echo "  claude-print -c \"Continue our discussion\""
    echo "  claude-print -m opus \"Complex analysis task\""
    echo "  cat file.py | claude-print \"Review this code\""
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -j|--json)
            OUTPUT_FORMAT="json"
            shift
            ;;
        -s|--stream)
            OUTPUT_FORMAT="stream-json"
            shift
            ;;
        -c|--continue)
            CONTINUE_SESSION="--continue"
            shift
            ;;
        -m|--model)
            MODEL="--model $2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            PROMPT="$1"
            shift
            ;;
    esac
done

if [[ -z "${PROMPT:-}" ]]; then
    # Check if there's piped input
    if [[ -t 0 ]]; then
        echo -e "${RED}Error: No prompt provided${NC}"
        usage
        exit 1
    fi
fi

# Build command
CMD="claude --print --output-format ${OUTPUT_FORMAT}"

if [[ -n "${MODEL}" ]]; then
    CMD="${CMD} ${MODEL}"
fi

if [[ -n "${CONTINUE_SESSION}" ]]; then
    CMD="${CMD} ${CONTINUE_SESSION}"
fi

# Execute
if [[ -n "${PROMPT:-}" ]]; then
    ${CMD} "${PROMPT}"
else
    # Pipe mode - read from stdin
    ${CMD}
fi

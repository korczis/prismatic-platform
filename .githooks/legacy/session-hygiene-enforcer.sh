#!/usr/bin/env bash
set -euo pipefail

# SESSION HYGIENE ENFORCER v1.0
# Automatic session compression enforcement for PLAT-103
# Classification: COSMIC CLEARANCE - ABSOLUTE ENFORCEMENT v6.0
# Authority: ARCHER SUPREME Session Management Protocol

set -euo pipefail

echo "🗜️  SESSION HYGIENE ENFORCER v1.0"
echo "Classification: COSMIC CLEARANCE"
echo "Enforcement: AUTOMATIC COMPRESSION"
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration - Thresholds
SESSION_DIR=".claude/session-context"
ARCHIVE_DIR=".claude/session-context/archive"
COMPRESSED_DIR=".claude/session-context/compressed"
SIZE_THRESHOLD_KB=100        # Compress sessions larger than 100KB
WARN_THRESHOLD_KB=75         # Warn for sessions approaching threshold
MAX_ACTIVE_SESSIONS=50       # Maximum active sessions before archival
SESSION_AGE_DAYS=30          # Archive sessions older than 30 days
TOTAL_DIR_SIZE_MB=50         # Warning threshold for total directory size

# Track violations and stats
total_violations=0
sessions_to_compress=0
sessions_to_archive=0
total_sessions=0
total_size_bytes=0

# ===========================================================================
# Utility Functions
# ===========================================================================

# Convert bytes to human readable
human_readable_size() {
    local bytes=$1
    if [ "$bytes" -lt 1024 ]; then
        echo "${bytes}B"
    elif [ "$bytes" -lt 1048576 ]; then
        echo "$((bytes / 1024))KB"
    else
        echo "$((bytes / 1048576))MB"
    fi
}

# Get file size in bytes
get_file_size() {
    local file="$1"
    if [[ "$OSTYPE" == "darwin"* ]]; then
        stat -f%z "$file" 2>/dev/null || echo "0"
    else
        stat --printf="%s" "$file" 2>/dev/null || echo "0"
    fi
}

# Get file age in days
get_file_age_days() {
    local file="$1"
    if [[ "$OSTYPE" == "darwin"* ]]; then
        local mtime=$(stat -f%m "$file" 2>/dev/null || echo "0")
    else
        local mtime=$(stat --printf="%Y" "$file" 2>/dev/null || echo "0")
    fi
    local now=$(date +%s)
    local age_seconds=$((now - mtime))
    echo $((age_seconds / 86400))
}

# Ensure directories exist
ensure_directories() {
    mkdir -p "$ARCHIVE_DIR" 2>/dev/null || true
    mkdir -p "$COMPRESSED_DIR" 2>/dev/null || true
    mkdir -p "${SESSION_DIR}/ir" 2>/dev/null || true
    mkdir -p "${SESSION_DIR}/pvm" 2>/dev/null || true
}

# ===========================================================================
# Check Functions
# ===========================================================================

check_session_sizes() {
    echo -e "${BLUE}🔍 Checking session file sizes...${NC}"

    if [ ! -d "$SESSION_DIR" ]; then
        echo -e "${YELLOW}⚠️  Session directory not found: $SESSION_DIR${NC}"
        return 0
    fi

    local large_sessions=()
    local warning_sessions=()

    while IFS= read -r -d '' file; do
        if [[ "$file" == *".md" ]] && [[ ! "$file" == *"/archive/"* ]] && [[ ! "$file" == *"/compressed/"* ]]; then
            local size_bytes=$(get_file_size "$file")
            local size_kb=$((size_bytes / 1024))
            total_sessions=$((total_sessions + 1))
            total_size_bytes=$((total_size_bytes + size_bytes))

            if [ "$size_kb" -gt "$SIZE_THRESHOLD_KB" ]; then
                large_sessions+=("$file:$size_kb")
                sessions_to_compress=$((sessions_to_compress + 1))
            elif [ "$size_kb" -gt "$WARN_THRESHOLD_KB" ]; then
                warning_sessions+=("$file:$size_kb")
            fi
        fi
    done < <(find "$SESSION_DIR" -maxdepth 1 -type f -name "*.md" -print0 2>/dev/null)

    # Report large sessions that need compression
    if [ ${#large_sessions[@]} -gt 0 ]; then
        echo -e "${RED}❌ LARGE SESSIONS REQUIRING COMPRESSION:${NC}"
        for entry in "${large_sessions[@]}"; do
            local file="${entry%:*}"
            local size="${entry#*:}"
            local basename=$(basename "$file")
            echo -e "   ${YELLOW}→${NC} $basename (${size}KB) - exceeds ${SIZE_THRESHOLD_KB}KB"
        done
        total_violations=$((total_violations + ${#large_sessions[@]}))
    fi

    # Report warning sessions
    if [ ${#warning_sessions[@]} -gt 0 ]; then
        echo -e "${YELLOW}⚠️  SESSIONS APPROACHING THRESHOLD:${NC}"
        for entry in "${warning_sessions[@]}"; do
            local file="${entry%:*}"
            local size="${entry#*:}"
            local basename=$(basename "$file")
            echo -e "   ${CYAN}→${NC} $basename (${size}KB)"
        done
    fi

    if [ ${#large_sessions[@]} -eq 0 ] && [ ${#warning_sessions[@]} -eq 0 ]; then
        echo -e "${GREEN}✅ All session files within size limits${NC}"
    fi
}

check_session_age() {
    echo -e "${BLUE}🔍 Checking session file ages...${NC}"

    if [ ! -d "$SESSION_DIR" ]; then
        return 0
    fi

    local old_sessions=()

    while IFS= read -r -d '' file; do
        if [[ "$file" == *".md" ]] && [[ ! "$file" == *"/archive/"* ]] && [[ ! "$file" == *"/compressed/"* ]]; then
            local age_days=$(get_file_age_days "$file")

            if [ "$age_days" -gt "$SESSION_AGE_DAYS" ]; then
                old_sessions+=("$file:$age_days")
                sessions_to_archive=$((sessions_to_archive + 1))
            fi
        fi
    done < <(find "$SESSION_DIR" -maxdepth 1 -type f -name "*.md" -print0 2>/dev/null)

    if [ ${#old_sessions[@]} -gt 0 ]; then
        echo -e "${YELLOW}⚠️  OLD SESSIONS FOR ARCHIVAL:${NC}"
        for entry in "${old_sessions[@]}"; do
            local file="${entry%:*}"
            local age="${entry#*:}"
            local basename=$(basename "$file")
            echo -e "   ${CYAN}→${NC} $basename (${age} days old)"
        done
    else
        echo -e "${GREEN}✅ No sessions require archival${NC}"
    fi
}

check_session_count() {
    echo -e "${BLUE}🔍 Checking active session count...${NC}"

    if [ ! -d "$SESSION_DIR" ]; then
        return 0
    fi

    local session_count=$(find "$SESSION_DIR" -maxdepth 1 -type f -name "*.md" 2>/dev/null | wc -l | tr -d ' ')

    if [ "$session_count" -gt "$MAX_ACTIVE_SESSIONS" ]; then
        echo -e "${RED}❌ TOO MANY ACTIVE SESSIONS: $session_count (max: $MAX_ACTIVE_SESSIONS)${NC}"
        echo -e "${CYAN}   💡 Archive old sessions to reduce count${NC}"
        total_violations=$((total_violations + 1))
    else
        echo -e "${GREEN}✅ Session count within limits: $session_count/$MAX_ACTIVE_SESSIONS${NC}"
    fi
}

check_total_size() {
    echo -e "${BLUE}🔍 Checking total session directory size...${NC}"

    if [ ! -d "$SESSION_DIR" ]; then
        return 0
    fi

    local total_kb
    if [[ "$OSTYPE" == "darwin"* ]]; then
        total_kb=$(du -sk "$SESSION_DIR" 2>/dev/null | cut -f1)
    else
        total_kb=$(du -sk "$SESSION_DIR" 2>/dev/null | cut -f1)
    fi

    local total_mb=$((total_kb / 1024))

    if [ "$total_mb" -gt "$TOTAL_DIR_SIZE_MB" ]; then
        echo -e "${RED}❌ SESSION DIRECTORY TOO LARGE: ${total_mb}MB (threshold: ${TOTAL_DIR_SIZE_MB}MB)${NC}"
        echo -e "${CYAN}   💡 Run session compression and archival${NC}"
        total_violations=$((total_violations + 1))
    else
        echo -e "${GREEN}✅ Directory size within limits: ${total_mb}MB/${TOTAL_DIR_SIZE_MB}MB${NC}"
    fi
}

check_archive_integrity() {
    echo -e "${BLUE}🔍 Checking archive integrity...${NC}"

    if [ ! -d "$ARCHIVE_DIR" ]; then
        echo -e "${GREEN}✅ No archive directory yet (will be created on first archive)${NC}"
        return 0
    fi

    local archive_count=$(find "$ARCHIVE_DIR" -type f -name "*.md" -o -name "*.gz" 2>/dev/null | wc -l | tr -d ' ')
    local compressed_count=$(find "$COMPRESSED_DIR" -type f 2>/dev/null | wc -l | tr -d ' ')

    echo -e "${GREEN}✅ Archive status: $archive_count archived, $compressed_count compressed${NC}"
}

# ===========================================================================
# Auto-Compression Functions
# ===========================================================================

auto_compress_session() {
    local file="$1"
    local basename=$(basename "$file")
    local name="${basename%.md}"

    # Check if compressor is available
    if command -v mix &> /dev/null; then
        echo -e "${BLUE}🗜️  Compressing: $basename${NC}"

        # Use the Elixir compressor if available
        local result=$(mix run -e "
            content = File.read!(\"$file\")
            case PrismaticClaude.SessionContext.Compressor.compress(content) do
              {:ok, compressed, meta} ->
                compressed_path = \"${COMPRESSED_DIR}/${name}-compressed.md\"
                File.write!(compressed_path, compressed)
                IO.puts(\"OK:\#{meta.compression_ratio}\")
              {:error, reason} ->
                IO.puts(\"ERROR:\#{inspect(reason)}\")
            end
        " 2>/dev/null || echo "UNAVAILABLE")

        if [[ "$result" == OK:* ]]; then
            local ratio="${result#OK:}"
            echo -e "${GREEN}   ✅ Compressed with ${ratio}:1 ratio${NC}"
            return 0
        elif [[ "$result" == "UNAVAILABLE" ]]; then
            # Fallback: basic compression with gzip
            echo -e "${YELLOW}   ⚠️  Elixir compressor unavailable, using gzip fallback${NC}"
            gzip -c "$file" > "${COMPRESSED_DIR}/${name}.md.gz"
            echo -e "${GREEN}   ✅ Gzip compressed${NC}"
            return 0
        else
            echo -e "${RED}   ❌ Compression failed: $result${NC}"
            return 1
        fi
    else
        # Fallback: basic compression
        echo -e "${YELLOW}   ⚠️  Mix unavailable, using gzip${NC}"
        gzip -c "$file" > "${COMPRESSED_DIR}/${name}.md.gz"
        echo -e "${GREEN}   ✅ Gzip compressed${NC}"
        return 0
    fi
}

auto_archive_session() {
    local file="$1"
    local basename=$(basename "$file")

    ensure_directories

    # Extract date from filename for organization
    local date_prefix=$(echo "$basename" | grep -oE '^[0-9]{4}-[0-9]{2}-[0-9]{2}' || echo "unknown")
    local year_month="${date_prefix:0:7}"

    if [ "$year_month" != "unknown" ]; then
        mkdir -p "${ARCHIVE_DIR}/${year_month}" 2>/dev/null || true
        mv "$file" "${ARCHIVE_DIR}/${year_month}/"
        echo -e "${GREEN}✅ Archived: $basename → archive/${year_month}/${NC}"
    else
        mv "$file" "${ARCHIVE_DIR}/"
        echo -e "${GREEN}✅ Archived: $basename${NC}"
    fi
}

# ===========================================================================
# Main Analysis
# ===========================================================================

echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}📊 SESSION HYGIENE ANALYSIS${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

ensure_directories

check_session_sizes
echo ""
check_session_age
echo ""
check_session_count
echo ""
check_total_size
echo ""
check_archive_integrity

# ===========================================================================
# Summary
# ===========================================================================

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}📊 SESSION HYGIENE SUMMARY${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "${BLUE}📈 Statistics:${NC}"
echo -e "   Total sessions: $total_sessions"
echo -e "   Total size: $(human_readable_size $total_size_bytes)"
echo -e "   Sessions to compress: $sessions_to_compress"
echo -e "   Sessions to archive: $sessions_to_archive"
echo -e "   Total violations: $total_violations"
echo ""

# Auto-fix mode (when --auto-fix is passed)
if [[ "${1:-}" == "--auto-fix" ]] && [ "$sessions_to_compress" -gt 0 ]; then
    echo -e "${BLUE}🔧 AUTO-FIX MODE: Compressing large sessions...${NC}"
    echo ""

    while IFS= read -r -d '' file; do
        if [[ "$file" == *".md" ]] && [[ ! "$file" == *"/archive/"* ]] && [[ ! "$file" == *"/compressed/"* ]]; then
            local size_kb=$(($(get_file_size "$file") / 1024))

            if [ "$size_kb" -gt "$SIZE_THRESHOLD_KB" ]; then
                auto_compress_session "$file"
            fi
        fi
    done < <(find "$SESSION_DIR" -maxdepth 1 -type f -name "*.md" -print0 2>/dev/null)

    echo ""
    echo -e "${GREEN}✅ Auto-compression complete${NC}"
fi

# Decision logic
if [ "$total_violations" -gt 0 ]; then
    echo -e "${RED}🚨 SESSION HYGIENE ISSUES DETECTED${NC}"
    echo ""
    echo -e "${YELLOW}🔧 Recommended Actions:${NC}"

    if [ "$sessions_to_compress" -gt 0 ]; then
        echo -e "${YELLOW}   1. Compress large sessions:${NC}"
        echo -e "${CYAN}      ./githooks/session-hygiene-enforcer.sh --auto-fix${NC}"
        echo -e "${CYAN}      OR: mix session.compress <file>${NC}"
    fi

    if [ "$sessions_to_archive" -gt 0 ]; then
        echo -e "${YELLOW}   2. Archive old sessions:${NC}"
        echo -e "${CYAN}      mix session.archive --older-than ${SESSION_AGE_DAYS}${NC}"
    fi

    echo ""

    # In strict mode, exit with error
    if [[ "${STRICT_MODE:-false}" == "true" ]]; then
        echo -e "${RED}🔒 COMMIT BLOCKED - Fix session hygiene issues${NC}"
        exit 1
    else
        echo -e "${YELLOW}⚠️  WARNING MODE - Commit allowed, but please address issues${NC}"
        exit 0
    fi
else
    echo -e "${GREEN}✅ SESSION HYGIENE CHECK PASSED${NC}"
    echo -e "${GREEN}   All sessions within size and age limits${NC}"
    exit 0
fi

#!/bin/bash
set -euo pipefail
# Index GitHub Gists into Meilisearch
# Version: 2.0.0 - Hash-based deterministic IDs
#
# ID GENERATION STRATEGY:
# =======================
# Uses SHA256 hash of (gist_id + filename) for deterministic, predictable IDs.
# Benefits:
# - Idempotent: Re-indexing updates existing documents instead of creating duplicates
# - Predictable: Same input always produces same ID
# - Collision-free: SHA256 provides sufficient uniqueness
# - URL-safe: Base64url encoding (alphanumeric + hyphen + underscore)
#
# ID Format: sha256_base64url(gist_id:filename)[:32]
# Example: "a1b2c3d4:config.nix" -> "Xk9mP2qR..."

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
GISTS_DIR="$PROJECT_ROOT/garden/gists"
GISTS_JSON="$PROJECT_ROOT/garden/.gists.json"
MEILISEARCH_URL="${MEILISEARCH_URL:-http://localhost:7700}"
INDEX_NAME="gists"
BATCH_SIZE=50

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
RED='\033[0;31m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Generate deterministic hash-based ID
# Args: gist_id, filename
generate_doc_id() {
    local gist_id="$1"
    local filename="$2"
    # SHA256 hash, base64url encode, take first 32 chars
    echo -n "${gist_id}:${filename}" | openssl dgst -sha256 -binary | base64 | tr '+/' '-_' | tr -d '=' | head -c 32
}

# Create index with settings
create_index() {
    log_info "Creating/updating Meilisearch index: $INDEX_NAME"

    # Create index (idempotent)
    curl -s -X POST "$MEILISEARCH_URL/indexes" \
        -H 'Content-Type: application/json' \
        --data "{\"uid\": \"$INDEX_NAME\", \"primaryKey\": \"id\"}" > /dev/null 2>&1 || true

    # Configure searchable attributes
    # Structure: meta_* fields for metadata, body for content
    # Maximum metadata for rich filtering and faceting
    curl -s -X PATCH "$MEILISEARCH_URL/indexes/$INDEX_NAME/settings" \
        -H 'Content-Type: application/json' \
        --data '{
            "searchableAttributes": [
                "meta_description",
                "meta_filename",
                "body",
                "meta_language",
                "meta_gist_id",
                "meta_owner"
            ],
            "filterableAttributes": [
                "meta_language",
                "meta_language_api",
                "meta_file_type",
                "meta_extension",
                "meta_owner",
                "meta_public",
                "meta_gist_id"
            ],
            "sortableAttributes": [
                "meta_filename",
                "meta_indexed_at",
                "meta_created_at",
                "meta_updated_at",
                "meta_file_size",
                "meta_line_count",
                "meta_code_lines"
            ],
            "displayedAttributes": [
                "id",
                "meta_gist_id",
                "meta_filename",
                "meta_extension",
                "meta_description",
                "meta_language",
                "meta_language_api",
                "meta_file_type",
                "meta_mime_type",
                "meta_url",
                "meta_raw_url",
                "meta_owner",
                "meta_public",
                "meta_created_at",
                "meta_updated_at",
                "meta_indexed_at",
                "meta_file_size",
                "meta_line_count",
                "meta_code_lines",
                "meta_comment_lines",
                "meta_blank_lines",
                "meta_comments_count",
                "body"
            ],
            "rankingRules": [
                "words",
                "typo",
                "proximity",
                "attribute",
                "sort",
                "exactness"
            ],
            "faceting": {
                "maxValuesPerFacet": 100
            }
        }' > /dev/null

    log_success "Index configured"
}

# Detect language from extension
detect_language() {
    local filename="$1"
    local extension="${filename##*.}"

    case "$extension" in
        ex|exs) echo "elixir" ;;
        rb) echo "ruby" ;;
        py) echo "python" ;;
        js) echo "javascript" ;;
        ts) echo "typescript" ;;
        rs) echo "rust" ;;
        go) echo "go" ;;
        sh|bash) echo "shell" ;;
        md) echo "markdown" ;;
        json) echo "json" ;;
        yaml|yml) echo "yaml" ;;
        sql) echo "sql" ;;
        html|htm) echo "html" ;;
        css) echo "css" ;;
        c|h) echo "c" ;;
        cpp|hpp|cc) echo "cpp" ;;
        swift) echo "swift" ;;
        nix) echo "nix" ;;
        hs) echo "haskell" ;;
        pl) echo "prolog" ;;
        erl|hrl) echo "erlang" ;;
        toml) echo "toml" ;;
        xml) echo "xml" ;;
        *) echo "text" ;;
    esac
}

# Index all gists using Python for proper JSON handling
index_gists() {
    log_info "Indexing gists from $GISTS_DIR"
    log_info "Using hash-based deterministic IDs (idempotent)"

    # Use Python for reliable JSON handling
    python3 << 'PYTHON_SCRIPT'
import os
import sys
import json
import hashlib
import base64
import urllib.request
from datetime import datetime

GISTS_DIR = os.environ.get('GISTS_DIR', 'garden/gists')
GISTS_JSON = os.environ.get('GISTS_JSON', 'garden/.gists.json')
MEILISEARCH_URL = os.environ.get('MEILISEARCH_URL', 'http://localhost:7700')
INDEX_NAME = os.environ.get('INDEX_NAME', 'gists')
BATCH_SIZE = int(os.environ.get('BATCH_SIZE', '50'))

def generate_doc_id(gist_id, filename):
    """Generate deterministic hash-based ID from gist_id and filename."""
    key = f"{gist_id}:{filename}"
    hash_bytes = hashlib.sha256(key.encode()).digest()
    # URL-safe base64, first 32 chars
    b64 = base64.urlsafe_b64encode(hash_bytes).decode().rstrip('=')
    return b64[:32]

def detect_language(filename):
    """Detect programming language from file extension."""
    ext = filename.rsplit('.', 1)[-1].lower() if '.' in filename else ''
    lang_map = {
        'ex': 'elixir', 'exs': 'elixir',
        'rb': 'ruby',
        'py': 'python',
        'js': 'javascript', 'jsx': 'javascript',
        'ts': 'typescript', 'tsx': 'typescript',
        'rs': 'rust',
        'go': 'go',
        'sh': 'shell', 'bash': 'shell', 'zsh': 'shell',
        'md': 'markdown',
        'json': 'json',
        'yaml': 'yaml', 'yml': 'yaml',
        'sql': 'sql',
        'html': 'html', 'htm': 'html',
        'css': 'css',
        'c': 'c', 'h': 'c',
        'cpp': 'cpp', 'hpp': 'cpp', 'cc': 'cpp',
        'swift': 'swift',
        'nix': 'nix',
        'hs': 'haskell',
        'pl': 'prolog',
        'erl': 'erlang', 'hrl': 'erlang',
        'toml': 'toml',
        'xml': 'xml',
    }
    return lang_map.get(ext, 'text')

def load_gists_metadata():
    """Load gists metadata from JSON file."""
    try:
        with open(GISTS_JSON, 'r') as f:
            gists = json.load(f)
            return {g['id']: g for g in gists}
    except Exception as e:
        print(f"Warning: Could not load gists metadata: {e}", file=sys.stderr)
        return {}

def detect_file_type(filename, language):
    """Categorize file into broader type categories."""
    type_map = {
        'code': ['elixir', 'ruby', 'python', 'javascript', 'typescript', 'rust', 'go', 'c', 'cpp', 'swift', 'haskell', 'erlang'],
        'config': ['json', 'yaml', 'toml', 'xml', 'nix'],
        'docs': ['markdown'],
        'shell': ['shell'],
        'data': ['sql'],
        'web': ['html', 'css'],
    }
    for ftype, langs in type_map.items():
        if language in langs:
            return ftype
    return 'other'

def extract_code_metrics(content, language):
    """Extract code metrics from content."""
    lines = content.split('\n')
    line_count = len(lines)
    non_empty_lines = len([l for l in lines if l.strip()])
    comment_lines = 0

    # Language-specific comment detection
    comment_prefixes = {
        'python': '#', 'ruby': '#', 'shell': '#', 'elixir': '#',
        'javascript': '//', 'typescript': '//', 'rust': '//', 'go': '//', 'c': '//', 'cpp': '//',
        'haskell': '--', 'sql': '--',
    }
    prefix = comment_prefixes.get(language, '#')
    comment_lines = len([l for l in lines if l.strip().startswith(prefix)])

    return {
        'line_count': line_count,
        'non_empty_lines': non_empty_lines,
        'comment_lines': comment_lines,
        'code_lines': non_empty_lines - comment_lines,
        'blank_lines': line_count - non_empty_lines,
    }

def index_batch(documents, batch_num):
    """Send a batch of documents to Meilisearch."""
    url = f"{MEILISEARCH_URL}/indexes/{INDEX_NAME}/documents"
    data = json.dumps(documents).encode('utf-8')

    req = urllib.request.Request(url, data=data, method='POST')
    req.add_header('Content-Type', 'application/json')

    try:
        with urllib.request.urlopen(req) as response:
            result = json.loads(response.read().decode())
            task_uid = result.get('taskUid', 'unknown')
            print(f"  Batch {batch_num}: {len(documents)} docs -> task {task_uid}")
            return True
    except Exception as e:
        print(f"  Batch {batch_num} FAILED: {e}", file=sys.stderr)
        return False

def validate_batch_completion():
    """Wait for all tasks to complete and validate."""
    url = f"{MEILISEARCH_URL}/tasks?indexUids={INDEX_NAME}&statuses=processing,enqueued"

    import time
    max_wait = 30  # seconds
    waited = 0

    while waited < max_wait:
        try:
            req = urllib.request.Request(url)
            with urllib.request.urlopen(req) as response:
                result = json.loads(response.read().decode())
                pending = len(result.get('results', []))
                if pending == 0:
                    return True
                print(f"  Waiting for {pending} tasks to complete...")
                time.sleep(1)
                waited += 1
        except:
            time.sleep(1)
            waited += 1

    return False

def main():
    metadata = load_gists_metadata()
    documents = []
    processed = 0
    errors = 0

    if not os.path.isdir(GISTS_DIR):
        print(f"Error: Gists directory not found: {GISTS_DIR}", file=sys.stderr)
        sys.exit(1)

    print(f"Scanning {GISTS_DIR}...")

    for gist_id in os.listdir(GISTS_DIR):
        gist_dir = os.path.join(GISTS_DIR, gist_id)
        if not os.path.isdir(gist_dir):
            continue

        # Get metadata from gist JSON
        meta = metadata.get(gist_id, {})
        description = meta.get('description') or 'No description'
        html_url = meta.get('html_url', f'https://gist.github.com/{gist_id}')

        # Extract additional gist-level metadata
        owner = meta.get('owner', {})
        owner_login = owner.get('login', 'unknown') if owner else 'unknown'
        is_public = meta.get('public', True)
        created_at = meta.get('created_at', '')
        updated_at = meta.get('updated_at', '')
        comments_count = meta.get('comments', 0)
        gist_files = meta.get('files', {})

        # Process each file in gist
        for filename in os.listdir(gist_dir):
            filepath = os.path.join(gist_dir, filename)

            # Skip directories and .git
            if not os.path.isfile(filepath) or filename == '.git':
                continue

            try:
                # Generate deterministic ID
                doc_id = generate_doc_id(gist_id, filename)

                # Get file stats
                file_stat = os.stat(filepath)
                file_size = file_stat.st_size

                # Read content (limit to 15KB for search)
                with open(filepath, 'r', errors='replace') as f:
                    content = f.read(15000)

                # Detect language and file type
                language = detect_language(filename)
                file_type = detect_file_type(filename, language)

                # Extract file extension
                extension = filename.rsplit('.', 1)[-1].lower() if '.' in filename else ''

                # Get file-specific metadata from gist JSON
                file_meta = gist_files.get(filename, {})
                raw_url = file_meta.get('raw_url', '')
                file_type_from_api = file_meta.get('type', '')
                file_language_from_api = file_meta.get('language', '')

                # Extract code metrics
                metrics = extract_code_metrics(content, language)

                # Structure: meta_* fields for metadata, body for content
                # Maximum metadata extraction for rich search
                doc = {
                    'id': doc_id,

                    # Core identification
                    'meta_gist_id': gist_id,
                    'meta_filename': filename,
                    'meta_extension': extension,

                    # Content metadata
                    'meta_description': description,
                    'meta_language': language,
                    'meta_language_api': file_language_from_api or language,
                    'meta_file_type': file_type,
                    'meta_mime_type': file_type_from_api,

                    # URLs
                    'meta_url': html_url,
                    'meta_raw_url': raw_url,

                    # Owner/visibility
                    'meta_owner': owner_login,
                    'meta_public': is_public,

                    # Timestamps
                    'meta_created_at': created_at,
                    'meta_updated_at': updated_at,
                    'meta_indexed_at': datetime.now().isoformat() + 'Z',

                    # File metrics
                    'meta_file_size': file_size,
                    'meta_line_count': metrics['line_count'],
                    'meta_code_lines': metrics['code_lines'],
                    'meta_comment_lines': metrics['comment_lines'],
                    'meta_blank_lines': metrics['blank_lines'],

                    # Gist-level metrics
                    'meta_comments_count': comments_count,

                    # Body field (content)
                    'body': content
                }

                documents.append(doc)
                processed += 1

                print(f"\r  [{processed}] {gist_id[:8]}.../{filename[:30]}                    ", end='')

            except Exception as e:
                errors += 1
                print(f"\n  Error processing {gist_id}/{filename}: {e}", file=sys.stderr)

    print(f"\n\nPrepared {len(documents)} documents ({errors} errors)")

    if not documents:
        print("No documents to index")
        return

    # Index in batches
    print(f"Indexing in batches of {BATCH_SIZE}...")
    batch_num = 0
    success_count = 0

    for i in range(0, len(documents), BATCH_SIZE):
        batch = documents[i:i+BATCH_SIZE]
        batch_num += 1

        if index_batch(batch, batch_num):
            success_count += len(batch)

    # Validate completion
    print("Validating batch completion...")
    if validate_batch_completion():
        print(f"\n✓ Successfully indexed {success_count} documents in {batch_num} batches")
    else:
        print(f"\n⚠ Indexed {success_count} documents, some tasks may still be processing")

    # Show stats
    try:
        req = urllib.request.Request(f"{MEILISEARCH_URL}/indexes/{INDEX_NAME}/stats")
        with urllib.request.urlopen(req) as response:
            stats = json.loads(response.read().decode())
            print(f"\nIndex stats:")
            print(f"  Documents: {stats.get('numberOfDocuments', 0)}")
            print(f"  Size: {stats.get('rawDocumentDbSize', 0) / 1024:.1f} KB")
    except:
        pass

if __name__ == '__main__':
    main()
PYTHON_SCRIPT
}

# Show stats
show_stats() {
    log_info "Index statistics:"
    curl -s "$MEILISEARCH_URL/indexes/$INDEX_NAME/stats" | python3 -m json.tool
}

# Main
main() {
    log_info "==========================================="
    log_info "Gists -> Meilisearch Indexer v2.0"
    log_info "Hash-based deterministic IDs (idempotent)"
    log_info "==========================================="

    # Export env vars for Python
    export GISTS_DIR GISTS_JSON MEILISEARCH_URL INDEX_NAME BATCH_SIZE

    # Check Meilisearch
    if ! curl -s "$MEILISEARCH_URL/health" > /dev/null 2>&1; then
        log_error "Meilisearch not running at $MEILISEARCH_URL"
        exit 1
    fi
    log_success "Meilisearch is running"

    create_index
    index_gists

    log_info "==========================================="
    log_success "Indexing complete!"
    log_info "Search: curl '$MEILISEARCH_URL/indexes/$INDEX_NAME/search' -d '{\"q\": \"your query\"}'"
    log_info "==========================================="
}

main "$@"

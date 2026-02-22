# Garden Search Tooling Guide

**Version**: 2.0.0
**Last Updated**: 2025-12-15
**Status**: Production Ready

---

## Overview

This guide documents the Meilisearch-based search infrastructure for the Garden ecosystem, enabling full-text search across gists and repositories.

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    GARDEN SEARCH SYSTEM                      │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐      │
│  │   GitHub    │    │   GitLab    │    │    Local    │      │
│  │   Gists     │    │    Repos    │    │    Files    │      │
│  └──────┬──────┘    └──────┬──────┘    └──────┬──────┘      │
│         │                  │                  │              │
│         └──────────────────┼──────────────────┘              │
│                           ▼                                  │
│              ┌─────────────────────┐                        │
│              │  Indexer Scripts    │                        │
│              │  (Hash-based IDs)   │                        │
│              └──────────┬──────────┘                        │
│                         ▼                                    │
│              ┌─────────────────────┐                        │
│              │    Meilisearch      │                        │
│              │   (localhost:7700)  │                        │
│              └──────────┬──────────┘                        │
│                         ▼                                    │
│              ┌─────────────────────┐                        │
│              │   Search API/CLI    │                        │
│              └─────────────────────┘                        │
│                                                               │
└─────────────────────────────────────────────────────────────┘
```

## ID Generation Strategy

### Hash-Based Deterministic IDs

All documents use SHA256 hash-based IDs for:
- **Idempotency**: Re-indexing updates existing documents, no duplicates
- **Predictability**: Same input always produces same ID
- **Collision-free**: SHA256 provides sufficient uniqueness
- **URL-safe**: Base64url encoding (alphanumeric + hyphen + underscore)

```python
def generate_doc_id(gist_id, filename):
    """Generate deterministic hash-based ID."""
    key = f"{gist_id}:{filename}"
    hash_bytes = hashlib.sha256(key.encode()).digest()
    b64 = base64.urlsafe_b64encode(hash_bytes).decode().rstrip('=')
    return b64[:32]
```

**Example:**
- Input: `"a1b2c3d4:config.nix"`
- Output: `"Xk9mP2qRsT1uV2wX3yZ4aB5c"`

## Document Schema

### Meta/Body Separation

Documents use `meta_*` prefix for metadata and `body` for content:

```json
{
  "id": "hash-based-32-char-id",

  // Core identification
  "meta_gist_id": "original-gist-id",
  "meta_filename": "file.ex",
  "meta_extension": "ex",

  // Content metadata
  "meta_description": "Gist description",
  "meta_language": "elixir",
  "meta_language_api": "Elixir",
  "meta_file_type": "code",
  "meta_mime_type": "text/x-elixir",

  // URLs
  "meta_url": "https://gist.github.com/...",
  "meta_raw_url": "https://gist.githubusercontent.com/...",

  // Owner/visibility
  "meta_owner": "korczis",
  "meta_public": true,

  // Timestamps
  "meta_created_at": "2021-05-01T15:27:14Z",
  "meta_updated_at": "2021-05-01T15:27:14Z",
  "meta_indexed_at": "2025-12-15T05:23:23Z",

  // File metrics
  "meta_file_size": 3956,
  "meta_line_count": 142,
  "meta_code_lines": 59,
  "meta_comment_lines": 57,
  "meta_blank_lines": 26,
  "meta_comments_count": 0,

  // Body (content)
  "body": "file content..."
}
```

### Metadata Fields

| Field | Type | Description |
|-------|------|-------------|
| `id` | string | Hash-based deterministic ID (32 chars) |
| `meta_gist_id` | string | Original GitHub gist ID |
| `meta_filename` | string | File name |
| `meta_extension` | string | File extension |
| `meta_description` | string | Gist description |
| `meta_language` | string | Detected programming language |
| `meta_language_api` | string | GitHub API detected language |
| `meta_file_type` | string | Broader category (code/config/docs/shell/data/web/other) |
| `meta_mime_type` | string | MIME type from API |
| `meta_url` | string | Gist URL |
| `meta_raw_url` | string | Raw file URL |
| `meta_owner` | string | GitHub username |
| `meta_public` | boolean | Public visibility |
| `meta_created_at` | string | Creation timestamp (ISO 8601) |
| `meta_updated_at` | string | Last update timestamp |
| `meta_indexed_at` | string | Indexing timestamp |
| `meta_file_size` | integer | File size in bytes |
| `meta_line_count` | integer | Total line count |
| `meta_code_lines` | integer | Non-comment code lines |
| `meta_comment_lines` | integer | Comment lines |
| `meta_blank_lines` | integer | Blank lines |
| `meta_comments_count` | integer | Gist comment count |
| `body` | string | File content (max 15KB) |

## Index Configuration

### Searchable Attributes (Priority Order)

1. `meta_description` - Gist description
2. `meta_filename` - File name
3. `body` - File content
4. `meta_language` - Programming language
5. `meta_gist_id` - Gist ID
6. `meta_owner` - Owner username

### Filterable Attributes

- `meta_language` - Filter by detected language
- `meta_language_api` - Filter by API language
- `meta_file_type` - Filter by file category
- `meta_extension` - Filter by extension
- `meta_owner` - Filter by owner
- `meta_public` - Filter by visibility
- `meta_gist_id` - Filter by specific gist

### Sortable Attributes

- `meta_filename` - Sort alphabetically
- `meta_indexed_at` - Sort by index time
- `meta_created_at` - Sort by creation time
- `meta_updated_at` - Sort by update time
- `meta_file_size` - Sort by file size
- `meta_line_count` - Sort by lines
- `meta_code_lines` - Sort by code lines

## Usage

### Starting Meilisearch

```bash
brew services start meilisearch
# or
meilisearch --db-path /tmp/meilisearch
```

### Indexing Gists

```bash
./scripts/index-gists-meilisearch.sh
```

### Search Examples

**Basic search:**
```bash
curl -s -X POST 'http://localhost:7700/indexes/gists/search' \
  -H 'Content-Type: application/json' \
  --data '{"q": "elixir"}' | jq '.hits'
```

**Filter by language:**
```bash
curl -s -X POST 'http://localhost:7700/indexes/gists/search' \
  -H 'Content-Type: application/json' \
  --data '{"q": "stream", "filter": "meta_language = elixir"}' | jq '.hits'
```

**Filter by file type:**
```bash
curl -s -X POST 'http://localhost:7700/indexes/gists/search' \
  -H 'Content-Type: application/json' \
  --data '{"q": "*", "filter": "meta_file_type = code"}' | jq '.hits'
```

**Sort by file size:**
```bash
curl -s -X POST 'http://localhost:7700/indexes/gists/search' \
  -H 'Content-Type: application/json' \
  --data '{"q": "*", "sort": ["meta_file_size:desc"]}' | jq '.hits'
```

**Faceted search:**
```bash
curl -s -X POST 'http://localhost:7700/indexes/gists/search' \
  -H 'Content-Type: application/json' \
  --data '{"q": "*", "facets": ["meta_language", "meta_file_type"]}' | jq '.facetDistribution'
```

**Multiple filters:**
```bash
curl -s -X POST 'http://localhost:7700/indexes/gists/search' \
  -H 'Content-Type: application/json' \
  --data '{
    "q": "api",
    "filter": "meta_language = javascript AND meta_file_type = code",
    "sort": ["meta_line_count:desc"],
    "limit": 10
  }' | jq '.hits'
```

### Statistics

```bash
curl -s 'http://localhost:7700/indexes/gists/stats' | jq .
```

## File Type Categories

| Category | Languages |
|----------|-----------|
| `code` | elixir, ruby, python, javascript, typescript, rust, go, c, cpp, swift, haskell, erlang |
| `config` | json, yaml, toml, xml, nix |
| `docs` | markdown |
| `shell` | shell |
| `data` | sql |
| `web` | html, css |
| `other` | text, other |

## Language Detection

Languages detected from file extensions:

| Extension | Language |
|-----------|----------|
| `.ex`, `.exs` | elixir |
| `.rb` | ruby |
| `.py` | python |
| `.js`, `.jsx` | javascript |
| `.ts`, `.tsx` | typescript |
| `.rs` | rust |
| `.go` | go |
| `.sh`, `.bash`, `.zsh` | shell |
| `.md` | markdown |
| `.json` | json |
| `.yaml`, `.yml` | yaml |
| `.sql` | sql |
| `.html`, `.htm` | html |
| `.css` | css |
| `.c`, `.h` | c |
| `.cpp`, `.hpp`, `.cc` | cpp |
| `.swift` | swift |
| `.nix` | nix |
| `.hs` | haskell |
| `.erl`, `.hrl` | erlang |

## Extending to Repositories

The same pattern can be used to index GitHub/GitLab repositories:

```bash
# Create similar script for repositories
./scripts/index-repos-meilisearch.sh
```

Schema additions for repositories:
- `meta_repo_name` - Repository name
- `meta_repo_path` - File path within repo
- `meta_stars` - Star count
- `meta_forks` - Fork count
- `meta_branch` - Branch name
- `meta_commit_sha` - Commit hash

## Integration with AIAD

### Agent Access

Agents can use Meilisearch for code search:

```elixir
# In agent context
{:ok, results} = MeilisearchClient.search("gists", %{
  q: "elixir stream",
  filter: "meta_language = elixir",
  limit: 10
})
```

### Slash Command

```bash
/garden-search "elixir genserver" --lang=elixir --type=code
```

## Current Statistics (2025-12-15)

- **Indexed Documents**: 149
- **Index Size**: ~1.2 MB
- **Languages**: 15 unique
- **File Types**: 7 categories
- **Extensions**: 23 unique
- **Owner**: korczis

---

**Maintained by**: Garden Meta-Orchestrator + Claude Opus 4.5
**Classification**: AIAD Infrastructure Documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

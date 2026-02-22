# AIAD Auto-Detection Specification

**Version**: 1.0.0
**Status**: Implementation Ready
**Last Updated**: 2025-11-11

---

## Overview

The AIAD auto-detection system enables host tools (Claude Code, Zed, Aide) to automatically discover and load `.aiad/` directories without explicit configuration.

**Key Principles**:
- ✅ **Zero Configuration** - Works out of the box
- ✅ **Fast Detection** - < 1ms detection time
- ✅ **Silent Fallback** - No errors if `.aiad/` not present
- ✅ **Multi-Tool Support** - Works with all host tools
- ✅ **Project Root Detection** - Finds `.aiad/` in project root

---

## Detection Algorithm

### Phase 1: Project Root Discovery

**Goal**: Find the project root directory containing `.aiad/`

```
1. Start from current working directory (CWD)
2. Check for .aiad/ directory in CWD
3. If found → Success (CWD is project root)
4. If not found → Walk up directory tree
5. Check each parent directory for:
   - .aiad/ directory
   - .git/ directory (git root marker)
   - manifest file in .aiad/ subdirectory
6. Stop at first match or filesystem root
7. Return project root path or nil
```

**Termination Conditions**:
- ✅ Found `.aiad/` with valid manifest → Success
- ✅ Found `.git/` with `.aiad/` sibling → Success
- ⏭️ Reached filesystem root (/, C:\) → Not found
- ⏭️ Reached user home directory → Not found (safety)

---

## Detection Markers

### Primary Markers (Strong Signals)

**1. `.aiad/` Directory**
- Must exist in project root
- Must be readable directory
- Triggers immediate detection

**2. Manifest File**
- `manifest.toml` (preferred)
- `manifest.yaml` or `manifest.yml`
- `manifest.json`
- Must be parseable

### Secondary Markers (Project Root Hints)

**1. Git Repository**
- `.git/` directory present
- Indicates project root boundary
- Check for `.aiad/` sibling

**2. Package Files**
- `package.json` (Node.js)
- `Cargo.toml` (Rust)
- `mix.exs` (Elixir)
- `go.mod` (Go)
- `pom.xml` (Java)
- Not required, but helpful hints

---

## Detection Modes

### Mode 1: Explicit Path (Highest Priority)

**Trigger**: User provides explicit path

```elixir
AIAD.Bootstrap.run(base_path: "/path/to/.aiad")
```

**Behavior**:
- Use exact path provided
- No auto-detection needed
- Fail if path invalid

---

### Mode 2: Environment Variable (High Priority)

**Trigger**: `AIAD_BASE_PATH` environment variable set

```bash
export AIAD_BASE_PATH="/home/user/project/.aiad"
```

**Behavior**:
- Read from environment variable
- Validate path exists
- Fallback to auto-detection if invalid

---

### Mode 3: Current Directory (Medium Priority)

**Trigger**: No explicit path, check CWD first

```elixir
AIAD.Bootstrap.run()  # No base_path specified
```

**Algorithm**:
```
1. Get current working directory (File.cwd!())
2. Check for .aiad/ subdirectory
3. If exists and valid → Use CWD
4. Otherwise → Fall through to Mode 4
```

---

### Mode 4: Parent Directory Walk (Low Priority)

**Trigger**: CWD check failed, walk up tree

**Algorithm**:
```
current = File.cwd!()
max_depth = 10  # Safety limit

loop (max_depth iterations):
  1. Check current/.aiad/ directory
  2. If found with manifest → Return current
  3. Check for .git/ directory
     - If found → Check sibling .aiad/
     - If sibling exists → Return current
  4. Get parent directory
  5. If parent == current → Reached root, exit
  6. If parent == user_home → Safety stop, exit
  7. current = parent
  8. Continue loop

Return nil (not found)
```

**Safety Guards**:
- Maximum 10 directory levels
- Stop at user home directory
- Stop at filesystem root
- Prevent infinite loops

---

## Detection Performance

### Performance Targets

| Operation | Target | Maximum |
|-----------|--------|---------|
| Single directory check | < 0.1ms | 1ms |
| Parent walk (5 levels) | < 0.5ms | 5ms |
| Full detection (10 levels) | < 1ms | 10ms |

### Optimization Techniques

**1. Early Exit**
- Stop immediately when `.aiad/` found
- Don't check manifest until needed
- Cache detection results

**2. Minimal File I/O**
- Only check directory existence
- Defer manifest validation
- Use lightweight stat calls

**3. Caching**
- Cache project root for session
- Invalidate on directory change
- TTL: 60 seconds

---

## Detection API

### Public Functions

```elixir
defmodule AIAD.Detection do
  @moduledoc """
  Auto-detection for .aiad/ directories in project roots.
  """

  @doc """
  Detect project root containing .aiad/ directory.

  ## Options

    * `:start_path` - Starting directory (default: CWD)
    * `:max_depth` - Maximum parent levels (default: 10)
    * `:cache` - Enable caching (default: true)

  ## Returns

    * `{:ok, path}` - Project root found
    * `{:error, :not_found}` - No .aiad/ directory found

  ## Examples

      {:ok, "/home/user/project"} = AIAD.Detection.detect()
      {:ok, "/home/user/project"} = AIAD.Detection.detect(start_path: "/home/user/project/src")
      {:error, :not_found} = AIAD.Detection.detect(start_path: "/tmp")
  """
  @spec detect(keyword()) :: {:ok, String.t()} | {:error, :not_found}
  def detect(opts \\ [])

  @doc """
  Check if a directory contains a valid .aiad/ setup.

  ## Returns

    * `true` - Directory has .aiad/ with manifest
    * `false` - No .aiad/ or invalid

  ## Examples

      true = AIAD.Detection.valid_aiad?("/home/user/project")
      false = AIAD.Detection.valid_aiad?("/tmp")
  """
  @spec valid_aiad?(String.t()) :: boolean()
  def valid_aiad?(path)

  @doc """
  Find project root using multiple heuristics.

  ## Returns

    * `{:ok, path}` - Project root found
    * `{:error, :not_found}` - No project root detected

  ## Examples

      {:ok, "/home/user/project"} = AIAD.Detection.find_project_root()
  """
  @spec find_project_root(keyword()) :: {:ok, String.t()} | {:error, :not_found}
  def find_project_root(opts \\ [])

  @doc """
  Clear detection cache.

  ## Examples

      :ok = AIAD.Detection.clear_cache()
  """
  @spec clear_cache() :: :ok
  def clear_cache()

  @doc """
  Get detection statistics.

  ## Returns

    Map with detection stats:
    - `cache_hits`: Number of cache hits
    - `cache_misses`: Number of cache misses
    - `detections`: Total detections performed
    - `avg_depth`: Average directory walk depth

  ## Examples

      %{cache_hits: 42, cache_misses: 8, detections: 50, avg_depth: 3.2} = AIAD.Detection.stats()
  """
  @spec stats() :: map()
  def stats()
end
```

---

## Integration Points

### Claude Code Integration

**Trigger**: On project opened or CLAUDE.md loaded

```markdown
<!-- In CLAUDE.md -->
<!-- AIAD Bootstrap: Auto -->
<!-- Automatically detects and loads .aiad/ directory -->
```

**Implementation**:
```elixir
# When project opens
case AIAD.Detection.detect() do
  {:ok, project_root} ->
    base_path = Path.join(project_root, ".aiad")
    AIAD.Bootstrap.run(base_path: base_path)
  {:error, :not_found} ->
    # Silent - no .aiad/ directory present
    :ok
end
```

---

### Zed Integration

**Trigger**: On project opened

```json
// .zed/settings.json
{
  "aiad": {
    "auto_detect": true,
    "base_path": null  // Auto-detect if null
  }
}
```

**Implementation**:
```elixir
# In Zed extension startup
def init_aiad(project_path) do
  case AIAD.Detection.detect(start_path: project_path) do
    {:ok, root} -> load_aiad(root)
    {:error, :not_found} -> :skip
  end
end
```

---

### Aide Integration

**Trigger**: On workspace opened

```yaml
# .aide/config.yaml
aiad:
  auto_detect: true
  search_paths:
    - "."
    - ".."
```

**Implementation**:
```elixir
# In Aide initialization
for search_path <- config.search_paths do
  case AIAD.Detection.detect(start_path: search_path) do
    {:ok, root} -> load_aiad(root); break
    {:error, :not_found} -> continue
  end
end
```

---

## Environment Variables

```bash
# Explicit base path (highest priority)
export AIAD_BASE_PATH="/home/user/project/.aiad"

# Disable auto-detection
export AIAD_AUTO_DETECT=false

# Maximum search depth
export AIAD_MAX_DEPTH=15

# Enable detection debug logging
export AIAD_DETECTION_DEBUG=true
```

---

## Error Handling

### Silent Failures (Expected)

**Scenario**: No `.aiad/` directory found
- **Behavior**: Return `{:error, :not_found}`
- **Logging**: Debug level only
- **User Impact**: None (graceful degradation)

**Scenario**: Multiple `.aiad/` directories in tree
- **Behavior**: Use closest to CWD (first found)
- **Logging**: Debug (report which one used)
- **User Impact**: None (predictable behavior)

---

### Warnings (Inform User)

**Scenario**: `.aiad/` exists but no manifest
- **Behavior**: Warn and skip
- **Logging**: Warn level
- **User Impact**: User sees warning in logs

**Scenario**: Manifest exists but invalid format
- **Behavior**: Warn and skip
- **Logging**: Warn level
- **User Impact**: User sees parsing error

---

### Errors (Block Operation)

**Scenario**: Permission denied reading `.aiad/`
- **Behavior**: Return error
- **Logging**: Error level
- **User Impact**: Bootstrap fails, user informed

**Scenario**: Circular symlinks detected
- **Behavior**: Return error after max depth
- **Logging**: Error level
- **User Impact**: Bootstrap fails with explanation

---

## Caching Strategy

### Cache Structure

```elixir
# ETS table: :aiad_detection_cache
# Format: {key, value, inserted_at}

# Key types:
{:project_root, start_path} => project_root_path
{:valid_aiad, path} => true | false
{:stats} => %{cache_hits: n, cache_misses: m, ...}
```

### Cache Invalidation

**Triggers**:
- 60 seconds TTL (default)
- Directory change detected
- Manual clear via `clear_cache()`
- Environment variable change

**Validation**:
```elixir
# Check if cached entry still valid
def valid_cache_entry?({key, value, inserted_at}) do
  age = System.monotonic_time(:second) - inserted_at
  age < 60  # 60 second TTL
end
```

---

## Testing

### Test Cases

**T1: Project Root Detection**
```
Given: CWD = /home/user/project/src
When: detect()
Then: Returns {:ok, "/home/user/project"}
```

**T2: No .aiad/ Directory**
```
Given: No .aiad/ in tree
When: detect()
Then: Returns {:error, :not_found}
```

**T3: Multiple .aiad/ Directories**
```
Given: /home/user/project/.aiad AND /home/.aiad
When: detect(start_path: "/home/user/project/src")
Then: Returns {:ok, "/home/user/project"} (closest)
```

**T4: Explicit Path Override**
```
Given: AIAD_BASE_PATH="/explicit/path"
When: detect()
Then: Uses explicit path, no auto-detection
```

**T5: Cache Hit**
```
Given: detect() called once (cache warmed)
When: detect() called again
Then: Returns cached result (< 0.1ms)
```

**T6: Git Root Detection**
```
Given: /home/user/project/.git exists
And: /home/user/project/.aiad exists
When: detect(start_path: "/home/user/project/src")
Then: Returns {:ok, "/home/user/project"}
```

---

## Security Considerations

### Path Traversal Prevention

**Risk**: Malicious paths like `../../etc`
**Mitigation**:
- Canonicalize all paths (`Path.expand/1`)
- Verify paths are within safe boundaries
- Never follow symlinks outside project

### Permission Checks

**Risk**: Accessing restricted directories
**Mitigation**:
- Check read permissions before accessing
- Fail gracefully on permission denied
- Log security-relevant errors

### Filesystem Limits

**Risk**: Infinite loops or excessive I/O
**Mitigation**:
- Maximum depth limit (10 levels)
- Timeout for detection (10ms max)
- Stop at user home directory

---

## Performance Benchmarks

### Target Performance

```
Benchmark: Auto-Detection Performance
Environment: macOS, SSD, typical project structure

┌─────────────────────────────────────────────┬──────────────┐
│ Operation                                   │ Duration     │
├─────────────────────────────────────────────┼──────────────┤
│ Single directory check (File.dir?)          │ 0.02ms       │
│ Parent walk (3 levels)                      │ 0.15ms       │
│ Parent walk (5 levels)                      │ 0.25ms       │
│ Parent walk (10 levels, not found)          │ 0.50ms       │
│ Cache hit                                   │ 0.001ms      │
│ Full detection (found at level 3)           │ 0.20ms       │
└─────────────────────────────────────────────┴──────────────┘

Result: All within target (< 1ms)
```

---

## Future Enhancements

- [ ] **Workspace Detection** - Support multi-root workspaces
- [ ] **Remote Filesystems** - Handle network drives gracefully
- [ ] **Watch Mode** - Detect `.aiad/` changes in real-time
- [ ] **Monorepo Support** - Multiple `.aiad/` directories
- [ ] **Custom Markers** - User-defined detection markers

---

## References

- [sequence.md](sequence.md) - Bootstrap sequence specification
- [hooks.md](hooks.md) - Startup hooks
- [checks.md](checks.md) - Preflight checks
- [SPEC.md](../SPEC.md) - Complete AIAD specification

---

**Status**: Implementation Ready
**Next**: Implement `AIAD.Detection` module

*Last Updated: 2025-11-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# Indexer Architecture

**Version**: 1.0.0
**Status**: Design Complete
**Last Updated**: 2025-11-11

---

## Overview

The **AIAD Indexer** is responsible for:
1. **Parsing** markdown files with embedded machine-readable specs
2. **Extracting** YAML/TOML code blocks
3. **Validating** against JSON schemas
4. **Building** registry.jsonl files with stable sorting
5. **Generating** deterministic cache keys

---

## Architecture

### Component Flow

```
┌──────────────┐
│ *.agent.md   │
│ *.cmd.md     │──► Parser ──► Extractor ──► Validator ──► Builder ──► registry.jsonl
│ *.pipe.md    │
└──────────────┘
       │
       ├─► Front-matter Parser (YAML/TOML)
       └─► Code Block Extractor (```agent-spec, etc.)
```

### Components

#### 1. Parser

**Responsibility**: Read markdown files and extract structured data

**Inputs**:
- Markdown files (`.agent.md`, `.cmd.md`, `.pipe.md`)

**Outputs**:
- Parsed document structure
- Front-matter metadata (if present)
- Code blocks with language tags

**Algorithm**:
```elixir
def parse(markdown_content) do
  lines = String.split(markdown_content, "\n")

  {front_matter, rest} = extract_front_matter(lines)
  code_blocks = extract_code_blocks(rest)

  %{
    front_matter: front_matter,
    code_blocks: code_blocks,
    content: rest
  }
end
```

#### 2. Extractor

**Responsibility**: Extract machine-readable specs from code blocks

**Inputs**:
- Parsed document with code blocks

**Outputs**:
- Extracted YAML/TOML specs
- Spec type (`agent-spec`, `command-spec`, `pipeline-spec`)

**Algorithm**:
```elixir
def extract_specs(parsed_doc) do
  parsed_doc.code_blocks
  |> Enum.filter(&is_spec_block?/1)
  |> Enum.map(&parse_spec_block/1)
end

defp is_spec_block?({language, _content}) do
  language in ["agent-spec", "command-spec", "pipeline-spec"]
end

defp parse_spec_block({"agent-spec yaml", content}) do
  {:ok, spec} = YamlElixir.read_from_string(content)
  {:agent_spec, spec}
end
```

#### 3. Validator

**Responsibility**: Validate specs against JSON schemas

**Inputs**:
- Extracted specs
- JSON schema files

**Outputs**:
- Validated specs
- Validation errors (if any)

**Algorithm**:
```elixir
def validate(spec, schema_path) do
  schema = File.read!(schema_path) |> Jason.decode!()

  case JsonXema.validate(schema, spec) do
    :ok -> {:ok, spec}
    {:error, errors} -> {:error, format_errors(errors)}
  end
end
```

#### 4. Builder

**Responsibility**: Build registry.jsonl with stable sorting

**Inputs**:
- Validated specs
- Source file paths

**Outputs**:
- registry.jsonl file (one JSON object per line)

**Algorithm**:
```elixir
def build_registry(specs, output_path) do
  entries = specs
  |> Enum.map(&to_registry_entry/1)
  |> Enum.sort_by(&sort_key/1)  # Stable sorting

  lines = Enum.map(entries, &Jason.encode!/1)
  File.write!(output_path, Enum.join(lines, "\n"))
end

defp sort_key(entry) do
  {entry["id"], entry["version"]}
end
```

#### 5. Cache Key Generator

**Responsibility**: Generate deterministic cache keys for invalidation

**Inputs**:
- Registry content
- Source file mtimes

**Outputs**:
- SHA256 hash for cache key

**Algorithm**:
```elixir
def generate_cache_key(registry_content, file_mtimes) do
  content_hash = :crypto.hash(:sha256, registry_content)
  mtime_hash = :crypto.hash(:sha256, inspect(file_mtimes))

  :crypto.hash(:sha256, content_hash <> mtime_hash)
  |> Base.encode16(case: :lower)
end
```

---

## Data Structures

### Parsed Document

```elixir
%{
  front_matter: %{...},  # Optional YAML/TOML front-matter
  code_blocks: [
    {"agent-spec yaml", "id: \"estimator.v1\"\n..."},
    {"bash", "#!/bin/bash\n..."}
  ],
  content: "Markdown content..."
}
```

### Registry Entry

```elixir
%{
  "id" => "estimator.v1",
  "version" => "1.0.0",
  "type" => "agent",
  "source" => ".aiad/agents/estimator.agent.md",
  "spec" => %{...},
  "cache_key" => "abc123...",
  "indexed_at" => "2025-11-11T12:00:00Z"
}
```

### Registry File (registry.jsonl)

```jsonl
{"id":"estimator.v1","version":"1.0.0",...}
{"id":"planner.v1","version":"1.0.0",...}
```

---

## Sorting Algorithm

### Stable Sort Requirements

1. **By ID** (ascending, lexicographic)
2. **By Version** (descending, semver)
3. **Deterministic** (same input → same order)

### Implementation

```elixir
def stable_sort(entries) do
  Enum.sort_by(entries, fn entry ->
    {
      entry["id"],
      version_tuple(entry["version"])
    }
  end)
end

defp version_tuple(version_string) do
  [major, minor, patch] = String.split(version_string, ".")
  {-String.to_integer(major), -String.to_integer(minor), -String.to_integer(patch)}
end
```

**Explanation**: Negative values ensure descending order for versions.

---

## Error Handling

### Parse Errors

```elixir
{:error, %{
  type: :parse_error,
  file: ".aiad/agents/invalid.agent.md",
  line: 15,
  message: "Unterminated code block"
}}
```

### Validation Errors

```elixir
{:error, %{
  type: :validation_error,
  file: ".aiad/agents/bad.agent.md",
  spec_type: "agent-spec",
  errors: [
    %{path: ["id"], message: "Required field missing"}
  ]
}}
```

### File System Errors

```elixir
{:error, %{
  type: :file_error,
  file: ".aiad/agents/missing.agent.md",
  reason: :enoent
}}
```

---

## Performance Considerations

### Incremental Indexing

**Problem**: Re-indexing all files is slow for large repos

**Solution**: Track file mtimes and only re-index changed files

```elixir
def incremental_index(files, cache) do
  changed_files = files
  |> Enum.filter(&file_changed?(&1, cache))

  unchanged_entries = cache.entries
  |> Enum.reject(&source_in_changed?(&1, changed_files))

  new_entries = changed_files
  |> Enum.map(&parse_and_validate/1)

  merge_entries(unchanged_entries, new_entries)
end
```

### Parallel Processing

**Problem**: Sequential processing is slow

**Solution**: Use `Task.async_stream/3` for parallel file processing

```elixir
def parallel_index(files) do
  files
  |> Task.async_stream(&parse_and_validate/1, max_concurrency: 8)
  |> Enum.map(fn {:ok, result} -> result end)
end
```

---

## Testing Strategy

### Unit Tests

1. **Parser Tests**
   - Parse valid markdown
   - Handle malformed markdown
   - Extract front-matter correctly

2. **Extractor Tests**
   - Extract agent-spec blocks
   - Extract command-spec blocks
   - Ignore non-spec blocks

3. **Validator Tests**
   - Validate valid specs
   - Reject invalid specs
   - Provide clear error messages

4. **Builder Tests**
   - Build registry with stable sort
   - Handle empty input
   - Overwrite existing registry

### Integration Tests

1. **End-to-End**
   - Index all sample files
   - Verify registry.jsonl format
   - Check determinism (10 runs)

2. **Golden File Tests**
   - Compare output to golden registry
   - Detect unintended changes

---

## CLI Interface

### Commands

```bash
# Index all entities
aiad index

# Index specific type
aiad index agents
aiad index commands
aiad index pipelines

# Force rebuild (ignore cache)
aiad index --force

# Verbose output
aiad index --verbose

# Dry run (don't write)
aiad index --dry-run
```

### Output Format

```
Indexing .aiad/...

✓ Parsed 2 agent files
✓ Parsed 2 command files
✓ Parsed 1 pipeline file
✓ Validated 5 specs
✓ Built registry.jsonl

Summary:
  Agents: 2
  Commands: 2
  Pipelines: 1
  Errors: 0
  Duration: 150ms
```

---

## File Locations

```
lib/
└── aiad/
    ├── indexer.ex              # Main indexer module
    ├── parser.ex               # Markdown parser
    ├── extractor.ex            # Spec extractor
    ├── validator.ex            # Schema validator
    ├── builder.ex              # Registry builder
    └── cache_key.ex            # Cache key generator

test/
└── aiad/
    ├── indexer_test.exs
    ├── parser_test.exs
    ├── extractor_test.exs
    ├── validator_test.exs
    └── builder_test.exs

.aiad/
├── agents/registry.jsonl       # Auto-generated
├── commands/registry.jsonl
└── pipelines/registry.jsonl
```

---

## Dependencies

### Elixir Libraries

- **yaml_elixir** - YAML parsing
- **toml** - TOML parsing
- **jason** - JSON encoding/decoding
- **ex_json_schema** or **json_xema** - JSON Schema validation

### Installation

```elixir
# mix.exs
defp deps do
  [
    {:yaml_elixir, "~> 2.9"},
    {:toml, "~> 0.7"},
    {:jason, "~> 1.4"},
    {:json_xema, "~> 0.6"}
  ]
end
```

---

## Determinism Verification

### Test

```elixir
test "indexer is deterministic" do
  # Run indexer 10 times
  results = for _ <- 1..10 do
    Indexer.run()
    File.read!(".aiad/agents/registry.jsonl")
  end

  # All results should be identical
  assert Enum.uniq(results) |> length() == 1
end
```

---

## Next Steps

1. Implement `AIAD.Indexer` module
2. Implement `AIAD.Parser` module
3. Implement `AIAD.Extractor` module
4. Implement `AIAD.Validator` module
5. Implement `AIAD.Builder` module
6. Write unit tests
7. Write integration tests
8. Create golden test fixtures

---

**End of Architecture Document**

*Version: 1.0.0*
*Status: Design Complete*
*Ready for Implementation*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

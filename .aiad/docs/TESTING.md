# AIAD Testing Guide

**Version**: 1.0.0
**Status**: Production Ready
**Last Updated**: 2025-11-11

---

## Overview

This guide covers testing strategies for AIAD components:
- Indexer (parser, extractor, builder)
- Loaders (manifest, registry)
- Runtime (bootstrap, adapters)

## ⚠️ MANDATORY TEST COVERAGE REQUIREMENT

**ARCHER SUPREME DIRECTIVE**: ALL AIAD components, bug fixes, and feature implementations MUST implement 100% comprehensive test coverage.

**Enforcement**:
- See [Test Coverage Protocol](../../.claude/protocols/MANDATORY-TEST-COVERAGE-PROTOCOL.md)
- NO bug fixes or features can be marked complete without comprehensive tests
- ALL modifications require regression tests
- Test coverage is verified through automated CI/CD gates

---

## Test Structure

```
.aiad/test/
├── golden/                    # Golden test files
│   ├── agents.registry.jsonl
│   ├── commands.registry.jsonl
│   └── pipelines.registry.jsonl
├── fixtures/                  # Test input files
│   ├── agents/
│   ├── commands/
│   └── pipelines/
└── unit/                      # Unit tests (future)
    ├── parser_test.exs
    ├── extractor_test.exs
    └── builder_test.exs
```

---

## Golden File Testing

### What are Golden Files?

**Golden files** are baseline outputs captured from a known-good run of the indexer.

**Purpose**:
- Detect regressions (changes in output)
- Verify determinism (same input → same output)
- Document expected behavior

### Current Golden Files

Located in `.aiad/test/golden/`:

1. **agents.registry.jsonl** (1,135 bytes)
   - 2 agents: estimator.v1, planner.v1

2. **commands.registry.jsonl** (837 bytes)
   - 2 commands: estimate, plan

3. **pipelines.registry.jsonl** (604 bytes)
   - 1 pipeline: estimation

### Verifying Against Golden Files

```bash
# Run indexer
./.aiad/bin/aiad index

# Compare output to golden files
diff .aiad/agents/registry.jsonl .aiad/test/golden/agents.registry.jsonl
diff .aiad/commands/registry.jsonl .aiad/test/golden/commands.registry.jsonl
diff .aiad/pipelines/registry.jsonl .aiad/test/golden/pipelines.registry.jsonl

# No output = no differences ✓
```

### Updating Golden Files

When you intentionally change indexer behavior:

```bash
# Run indexer
./.aiad/bin/aiad index

# Verify output looks correct
head .aiad/agents/registry.jsonl | python3 -m json.tool

# Update golden files
cp .aiad/agents/registry.jsonl .aiad/test/golden/agents.registry.jsonl
cp .aiad/commands/registry.jsonl .aiad/test/golden/commands.registry.jsonl
cp .aiad/pipelines/registry.jsonl .aiad/test/golden/pipelines.registry.jsonl

# Commit changes
git add .aiad/test/golden/*.jsonl
git commit -m "Update golden files for indexer v1.1"
```

---

## Determinism Testing

### Manual Verification

```bash
# Run indexer multiple times and check hashes
for i in {1..10}; do
  ./.aiad/bin/aiad index > /dev/null 2>&1
  shasum .aiad/agents/registry.jsonl | cut -d' ' -f1
done

# All hashes should be identical ✓
```

### Automated Script

```bash
#!/bin/bash
# test-determinism.sh

echo "Testing indexer determinism (10 runs)..."

HASH_FILE=$(mktemp)

for i in {1..10}; do
  ./.aiad/bin/aiad index > /dev/null 2>&1
  shasum .aiad/agents/registry.jsonl | cut -d' ' -f1 >> "$HASH_FILE"
done

UNIQUE_HASHES=$(sort "$HASH_FILE" | uniq | wc -l)

if [ "$UNIQUE_HASHES" -eq 1 ]; then
  echo "✓ Determinism verified: All 10 runs produced identical output"
  exit 0
else
  echo "✗ Determinism failed: Found $UNIQUE_HASHES different hashes"
  exit 1
fi
```

**Usage**:
```bash
chmod +x test-determinism.sh
./test-determinism.sh
```

---

## Unit Testing (Future)

### Test Structure

**ExUnit tests** (when integrated into Elixir project):

```elixir
# test/aiad/parser_test.exs
defmodule AIAD.ParserTest do
  use ExUnit.Case
  doctest AIAD.Parser

  describe "parse/1" do
    test "parses markdown with code blocks" do
      markdown = """
      # Title

      \`\`\`yaml
      key: value
      \`\`\`
      """

      result = AIAD.Parser.parse(markdown)

      assert result.code_blocks == [{"yaml", "key: value"}]
    end

    test "extracts YAML front-matter" do
      markdown = """
      ---
      title: Test
      ---

      Content here.
      """

      result = AIAD.Parser.parse(markdown)

      assert result.front_matter == %{"title" => "Test"}
    end
  end
end
```

### Running Unit Tests

```bash
# Install dependencies (if using mix project)
mix deps.get

# Run all tests
mix test

# Run specific test file
mix test test/aiad/parser_test.exs

# Run with coverage
mix test --cover
```

---

## Integration Testing

### End-to-End Test

```bash
#!/bin/bash
# test-e2e.sh

echo "Running end-to-end indexer test..."

# Clean up
rm -f .aiad/*/registry.jsonl

# Run indexer
./.aiad/bin/aiad index

# Check all registries exist
for file in .aiad/agents/registry.jsonl .aiad/commands/registry.jsonl .aiad/pipelines/registry.jsonl; do
  if [ ! -f "$file" ]; then
    echo "✗ Missing: $file"
    exit 1
  fi
done

# Verify content
AGENT_COUNT=$(wc -l < .aiad/agents/registry.jsonl)
if [ "$AGENT_COUNT" -ne 2 ]; then
  echo "✗ Expected 2 agents, found $AGENT_COUNT"
  exit 1
fi

echo "✓ End-to-end test passed"
```

### Test Scenarios

1. **Happy path**: Index valid files
2. **Empty directory**: Index with no `.md` files
3. **Malformed YAML**: Handle parsing errors gracefully
4. **Missing spec blocks**: Skip files without specs
5. **Duplicate IDs**: Handle or reject duplicates

---

## Performance Testing

### Benchmark Script

```bash
#!/bin/bash
# benchmark.sh

echo "Benchmarking AIAD indexer..."

# Create test data (100 agents)
mkdir -p .aiad/test/perf/agents
for i in {1..100}; do
  cat > .aiad/test/perf/agents/agent-$i.agent.md <<EOF
# Agent $i

\`\`\`agent-spec yaml
id: "agent-$i.v1"
version: "1.0.0"
roles: ["test"]
\`\`\`
EOF
done

# Run benchmark
START=$(date +%s%3N)
./.aiad/bin/aiad index
END=$(date +%s%3N)

DURATION=$((END - START))
echo "Indexed 100 agents in ${DURATION}ms"

# Cleanup
rm -rf .aiad/test/perf
```

### Performance Targets

| Metric | Target | Current |
|--------|--------|---------|
| **Throughput** | > 100 files/sec | ~166 files/sec ✓ |
| **Latency (per file)** | < 10ms | ~6.4ms ✓ |
| **Memory usage** | < 50 MB | < 10 MB ✓ |

---

## Regression Testing

### Automated Regression Suite

```bash
#!/bin/bash
# test-regression.sh

echo "Running regression tests..."

# Test 1: Determinism
echo "1. Testing determinism..."
./test-determinism.sh || exit 1

# Test 2: Golden files
echo "2. Comparing against golden files..."
./.aiad/bin/aiad index > /dev/null 2>&1
diff .aiad/agents/registry.jsonl .aiad/test/golden/agents.registry.jsonl || exit 1
diff .aiad/commands/registry.jsonl .aiad/test/golden/commands.registry.jsonl || exit 1
diff .aiad/pipelines/registry.jsonl .aiad/test/golden/pipelines.registry.jsonl || exit 1

# Test 3: Performance
echo "3. Performance check..."
START=$(date +%s%3N)
./.aiad/bin/aiad index > /dev/null 2>&1
END=$(date +%s%3N)
DURATION=$((END - START))

if [ "$DURATION" -gt 100 ]; then
  echo "✗ Performance regression: ${DURATION}ms (expected < 100ms)"
  exit 1
fi

echo "✓ All regression tests passed"
```

---

## CI/CD Integration

### GitLab CI

```yaml
# .gitlab-ci.yml

test:aiad:
  stage: test
  script:
    # Install dependencies
    - apt-get update && apt-get install -y elixir

    # Run tests
    - ./.aiad/bin/aiad index

    # Verify against golden files
    - diff .aiad/agents/registry.jsonl .aiad/test/golden/agents.registry.jsonl
    - diff .aiad/commands/registry.jsonl .aiad/test/golden/commands.registry.jsonl
    - diff .aiad/pipelines/registry.jsonl .aiad/test/golden/pipelines.registry.jsonl

    # Test determinism
    - ./test-determinism.sh
  artifacts:
    paths:
      - .aiad/*/registry.jsonl
    expire_in: 1 week
```

### GitHub Actions

```yaml
# .github/workflows/aiad-test.yml

name: AIAD Tests

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v3

      - name: Setup Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.19'
          otp-version: '26'

      - name: Run indexer
        run: ./.aiad/bin/aiad index

      - name: Verify against golden files
        run: |
          diff .aiad/agents/registry.jsonl .aiad/test/golden/agents.registry.jsonl
          diff .aiad/commands/registry.jsonl .aiad/test/golden/commands.registry.jsonl
          diff .aiad/pipelines/registry.jsonl .aiad/test/golden/pipelines.registry.jsonl

      - name: Test determinism
        run: ./test-determinism.sh
```

---

## Manual Testing Checklist

### Before Release

- [ ] Run indexer on all sample files
- [ ] Verify all registries generated
- [ ] Check determinism (10 runs)
- [ ] Compare against golden files
- [ ] Test with malformed input
- [ ] Test with empty directories
- [ ] Verify performance (< 100ms for 5 files)
- [ ] Check memory usage (< 50 MB)
- [ ] Test CLI help output
- [ ] Test error messages

### After Code Changes

- [ ] Run full test suite
- [ ] Update golden files if needed
- [ ] Document behavior changes
- [ ] Update version number if breaking

---

## Test Data

### Sample Agent (Valid)

```markdown
# Test Agent

\`\`\`agent-spec yaml
id: "test.v1"
version: "1.0.0"
roles: ["testing"]
\`\`\`
```

### Sample Agent (Invalid - Missing ID)

```markdown
# Test Agent

\`\`\`agent-spec yaml
version: "1.0.0"
roles: ["testing"]
\`\`\`
```

### Sample Agent (Invalid - Malformed YAML)

```markdown
# Test Agent

\`\`\`agent-spec yaml
id: test.v1
  version: 1.0.0
    roles: [testing
\`\`\`
```

---

## Debugging Tests

### Enable Verbose Output

```bash
# Add debug output to indexer
./.aiad/bin/aiad index 2>&1 | tee indexer-debug.log
```

### Check Warnings

```bash
# Run with warnings visible
./.aiad/bin/aiad index 2>&1 | grep -i warning
```

### Inspect Generated Registry

```bash
# Pretty-print first entry
head -1 .aiad/agents/registry.jsonl | python3 -m json.tool

# Count entries
wc -l .aiad/agents/registry.jsonl

# Search for specific ID
grep '"id":"estimator' .aiad/agents/registry.jsonl
```

---

## Test Coverage Goals

| Component | Target | Current |
|-----------|--------|---------|
| Parser | 90% | TBD (W10) |
| Extractor | 90% | TBD (W10) |
| Builder | 90% | TBD (W10) |
| Indexer | 85% | TBD (W10) |
| **Overall** | **85%** | **TBD (W10)** |

---

## See Also

- [INDEXER-USAGE.md](INDEXER-USAGE.md) - Usage guide
- [INDEXER_ARCHITECTURE.md](INDEXER_ARCHITECTURE.md) - Architecture
- [SPEC.md](../SPEC.md) - Technical specification

---

**Need help?** Open an issue at https://github.com/aiad-dev/aiad/issues

*Last Updated: 2025-11-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

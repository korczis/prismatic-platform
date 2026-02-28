# Language-Specific Best Practices

**Version**: 1.0.0
**Last Updated**: 2025-11-11
**Status**: Production Ready

---

## 🎯 Overview

The `.aiad/languages/` directory contains language-specific best practices, quality gates, and enforcement tooling for polyglot projects.

### Philosophy

- **Consistency**: Enforce best practices across all languages
- **Automation**: Quality gates automated via pre-commit hooks and CI/CD
- **Education**: Comprehensive antipattern documentation with examples
- **Enforcement**: Blocking checks prevent bad code from entering codebase

---

## 📚 Supported Languages

| Language   | Status | Best Practices | Antipatterns | Quality Gates | Tools |
|-----------|--------|----------------|--------------|---------------|-------|
| **Elixir** | ✅ Complete | [docs](./elixir/best-practices.md) | [atoms](./elixir/antipatterns/atoms.md), [timing](./elixir/antipatterns/timing.md), [guards](./elixir/antipatterns/guards.md) | [gates](./elixir/quality-gates.md) | Credo, Dialyzer, Mix |
| **Python** | ✅ Complete | [docs](./python/best-practices.md) | [mutable-defaults](./python/antipatterns/mutable-defaults.md) | Coming soon | Pylint, Black, mypy |
| **JavaScript** | 🚧 Planned | Coming soon | Coming soon | Coming soon | ESLint, Prettier |
| **TypeScript** | 🚧 Planned | Coming soon | Coming soon | Coming soon | TSLint, Prettier |
| **Rust** | 🚧 Planned | Coming soon | Coming soon | Coming soon | Clippy, rustfmt |

---

## 🏗️ Directory Structure

```
.aiad/languages/
├── README.md                   # This file
├── elixir/
│   ├── best-practices.md       # Core Elixir guidelines
│   ├── quality-gates.md        # Automated enforcement
│   ├── patterns/               # Recommended patterns
│   │   ├── genserver.md
│   │   ├── supervision.md
│   │   └── testing.md
│   ├── antipatterns/           # What to avoid
│   │   ├── atoms.md            # String.to_atom dangers
│   │   ├── timing.md           # Process.sleep issues
│   │   └── guards.md           # Guard function limits
│   └── tools/                  # Language-specific configs
│       ├── credo.exs
│       ├── formatter.exs
│       └── dialyzer.exs
├── python/
│   ├── best-practices.md
│   ├── quality-gates.md
│   ├── patterns/
│   ├── antipatterns/
│   │   └── mutable-defaults.md
│   └── tools/
│       ├── pylintrc
│       ├── pyproject.toml
│       └── mypy.ini
├── javascript/
│   └── [Coming soon]
├── typescript/
│   └── [Coming soon]
└── rust/
    └── [Coming soon]
```

---

## 🚀 Quick Start

### For Elixir Projects

```bash
# Read best practices
cat .aiad/languages/elixir/best-practices.md

# Run quality gates
mix quality.gates

# Review antipatterns
ls .aiad/languages/elixir/antipatterns/
```

### For Python Projects

```bash
# Read best practices
cat .aiad/languages/python/best-practices.md

# Run quality checks (manual for now)
black --check .
pylint **/*.py
mypy .
pytest --cov
```

### For All Languages

```bash
# Universal tooling (see .aiad/tools/)
./.aiad/tools/lint-all.sh
./.aiad/tools/format-all.sh
./.aiad/tools/check-best-practices.sh
```

---

## 📋 Common Sections

Each language directory contains:

### 1. best-practices.md
**Purpose**: Comprehensive guide to language-specific best practices

**Contents**:
- Core principles
- Quality gates checklist
- Architecture patterns
- Testing standards
- Documentation standards
- Performance guidelines
- Security best practices

### 2. quality-gates.md
**Purpose**: Automated enforcement configuration

**Contents**:
- Gate levels (pre-commit, CI, merge)
- Required checks
- Configuration examples
- Violation response protocol
- Quality score calculation

### 3. patterns/
**Purpose**: Recommended design patterns

**Examples**:
- GenServer (Elixir)
- Factory pattern (Python)
- Observer pattern (JavaScript)
- Builder pattern (Rust)

### 4. antipatterns/
**Purpose**: Common mistakes and how to fix them

**Examples**:
- Memory leaks (String.to_atom in Elixir)
- Mutable defaults (Python)
- Callback hell (JavaScript)
- Lifetime hell (Rust)

### 5. tools/
**Purpose**: Language-specific tool configurations

**Examples**:
- Linter configs (.credo.exs, pylintrc, .eslintrc)
- Formatter configs (.formatter.exs, pyproject.toml)
- Type checker configs (dialyzer.exs, mypy.ini)

---

## 🔧 Integration with AIAD

### Automatic Loading

AIAD automatically loads language best practices on startup:

```bash
# Index AIAD entities (includes language metadata)
./.aiad/bin/aiad index

# Output includes language registry
✓ Indexed 5 language(s)
  - Elixir (complete)
  - Python (complete)
  - JavaScript (planned)
  - TypeScript (planned)
  - Rust (planned)
```

### Command Integration

Language best practices integrate with AIAD commands:

```bash
# Review best practices for current project languages
/best-practices

# Check antipatterns in staged files
/check-antipatterns

# Generate language-specific quality report
/quality-report --language elixir
```

---

## 📊 Quality Metrics

### Per-Language Metrics

Each language tracks:
- **Violation Count**: Current violations by category
- **Quality Score**: 0-100 based on gate pass rate
- **Coverage**: Test coverage percentage
- **Complexity**: Cyclomatic complexity score

### Cross-Language Metrics

Platform-wide tracking:
- **Total Violations**: Sum across all languages
- **Average Quality Score**: Weighted by LOC
- **Language Distribution**: LOC by language
- **Trend Analysis**: Improvement over time

**Dashboard**: `http://localhost:4000/admin/language-metrics`

---

## 🎓 Adding a New Language

### Step 1: Create Directory Structure

```bash
mkdir -p .aiad/languages/{language}/{patterns,antipatterns,tools}
```

### Step 2: Write best-practices.md

Use existing languages as template:
- Core principles
- Quality gates checklist
- Code patterns
- Antipatterns reference
- Testing standards
- Documentation standards

### Step 3: Document Antipatterns

Create `.md` files in `antipatterns/`:
- Severity level
- Category
- The problem (with code example)
- The solution (with code example)
- Detection method
- Examples
- Related resources

### Step 4: Add Tool Configurations

Create configs in `tools/`:
- Linter config
- Formatter config
- Type checker config
- Test runner config

### Step 5: Create quality-gates.md

Define:
- Gate levels (pre-commit, CI, merge)
- Required checks
- Configuration examples
- Enforcement rules

### Step 6: Update Registry

Add entry to this README:
- Language name
- Status (planned/in-progress/complete)
- Links to documentation
- Tool list

### Step 7: Test Integration

```bash
# Run indexer
./.aiad/bin/aiad index

# Verify language detected
./.aiad/bin/aiad-doctor

# Test quality gates
./path/to/language/quality-gates-test.sh
```

---

## 🔒 Enforcement

### Pre-Commit Hooks

Each language has pre-commit hooks in `.githooks/`:

```bash
# Install hooks
./scripts/setup-quality-gates.sh

# Hooks check:
# 1. Language-specific violations
# 2. Format compliance
# 3. Lint errors
# 4. Type errors (if applicable)
```

### CI/CD Pipeline

GitLab CI/CD jobs for each language:

```yaml
elixir_quality:
  script:
    - mix quality.gates

python_quality:
  script:
    - black --check .
    - pylint **/*.py
    - mypy .
    - pytest --cov
```

### Merge Gates

All quality gates must pass before merge:
- ✅ Zero warnings
- ✅ All tests pass
- ✅ Lint checks pass
- ✅ Type checks pass
- ✅ Coverage threshold met

**No exceptions** - even with approval

---

## 📖 Further Reading

### General Resources
- [AIAD Specification](../SPEC.md)
- [Quality Gates Documentation](../../.claude/docs/QUALITY_GATES.md)
- [CI/CD Integration](../../.claude/docs/CI-CD-INTEGRATION.md)

### Language-Specific
- [Elixir Best Practices](./elixir/best-practices.md)
- [Python Best Practices](./python/best-practices.md)

---

## 🤝 Contributing

We welcome contributions for:
- New language support
- Additional antipatterns
- Improved tool configurations
- Quality gate enhancements

**Process**:
1. Create language directory structure
2. Write comprehensive documentation
3. Add tool configurations
4. Test integration
5. Submit pull request

---

## 📜 License

Individual language standards may have their own licenses.
AIAD framework is vendor-neutral and open.

---

**Maintained by**: AIAD Language Standards Committee
**Last Updated**: 2025-11-11
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

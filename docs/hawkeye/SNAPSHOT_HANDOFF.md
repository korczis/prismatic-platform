# HAWKEYE Snapshot Handoff Documentation

**Purpose**: Generate shareable source code snapshots for external analysis
**Version**: 1.0
**Last Updated**: 2025-12-21

---

## Overview

The HAWKEYE Snapshot system creates compressed archives of the platform's source code for external analysis, auditing, and review. It automatically excludes build artifacts, secrets, and sensitive data while preserving all essential source code and documentation.

## Use Cases

### External Code Review
- Technical due diligence
- Security audits
- Architecture reviews
- Code quality assessments

### ChatGPT/AI Analysis
- Architectural analysis
- Code pattern detection
- Refactoring recommendations
- Documentation generation

### Compliance & Auditing
- Regulatory compliance reviews
- Open source license auditing
- Code heritage analysis

---

## Quick Start

### Generate Snapshot Locally

```bash
# Generate snapshot in _handoff directory
mix snapshot

# Generate minimal snapshot (source only, no tests)
mix snapshot --minimal

# Generate to custom directory
mix snapshot --output ./external_review

# Verify snapshot integrity
mix snapshot.verify
```

### Extract and Review

```bash
# Navigate to handoff directory
cd _handoff

# Extract the snapshot
unzip hawkeye_source_snapshot_*.zip

# Review system analysis
cat STATE_REPORT.md

# Review archive manifest
cat SNAPSHOT_MANIFEST.md

# Start exploring
ls -la apps/
```

---

## What's Included

### ✅ Source Code
- **Elixir Files**: All `*.ex` and `*.exs` files
- **Phoenix Templates**: All `*.heex` and `*.leex` files
- **Configuration**: `config/`, `mix.exs`, `mix.lock`
- **Frontend Assets**: Source CSS, JS, TS files (not compiled bundles)

### ✅ Documentation
- **Project Docs**: `README.md`, `CLAUDE.md`
- **Architecture**: `docs/` directory
- **Generated Reports**: `STATE_REPORT.md`, `SNAPSHOT_MANIFEST.md`

### ✅ Tests (Optional)
- **Test Files**: Complete test infrastructure
- **Excluded in `--minimal` mode**

## What's Excluded

### ❌ Build Artifacts
- `deps/`, `_build/`, `node_modules/`
- Compiled CSS/JS bundles
- Binary files (`.beam`, `.so`, `.dll`)

### ❌ Secrets & Credentials
- Environment files (`.env*`)
- Production configurations
- API keys and tokens
- Database connection strings

### ❌ Version Control
- `.git/` directory
- Git history and branches

### ❌ Large/Generated Files
- Database files (`.sqlite*`, `.duckdb*`)
- Cache directories
- Log files

---

## Size Management

### Targets
- **Target Size**: <300MB compressed
- **Hard Limit**: <500MB compressed
- **Typical Size**: 10-50MB for source-only snapshots

### Optimization Strategies

```bash
# Ultra-minimal (source code only)
mix snapshot --minimal

# Exclude specific file types
# Edit mix task exclusions if needed

# Verify size compliance
mix snapshot.verify --max-size 200
```

---

## Security & Compliance

### Automatic Secret Exclusion
The system automatically scans for and excludes:
- Environment variables (`.env*`)
- Files containing "secret", "credential", "password"
- Production configuration files
- API keys and tokens

### Manual Security Review
Before sharing snapshots externally:

1. Review `STATE_REPORT.md` secret scan results
2. Verify `mix snapshot.verify` passes
3. Check snapshot size is reasonable
4. Confirm no sensitive data in included files

### Safe for External Distribution
✅ **Approved for**: Technical reviews, audits, ChatGPT analysis
❌ **Not for**: Production deployment, credential sharing

---

## ChatGPT Analysis Workflow

### 1. Generate and Extract Snapshot
```bash
# Create minimal snapshot for AI analysis
mix snapshot --minimal

# Extract locally
cd _handoff
unzip hawkeye_source_snapshot_*.zip
```

### 2. Prepare Analysis Package
```bash
# Essential files for upload
ls -la README.md
ls -la STATE_REPORT.md
ls -la apps/prismatic_web/lib/prismatic_web_web.ex
ls -la apps/prismatic/lib/prismatic/
```

### 3. ChatGPT Prompt Template
```
I'm sharing a Phoenix/Elixir codebase snapshot for analysis.

Context:
- Platform: HAWKEYE Visitor Intelligence
- Architecture: Phoenix umbrella application
- Framework: Phoenix 1.8 + LiveView
- See STATE_REPORT.md for detailed inventory

Please analyze:
1. Overall architecture and design patterns
2. Code quality and Phoenix best practices
3. LiveView implementation patterns
4. Potential improvements or concerns

Key areas of interest:
[Specify your focus areas here]

Files attached: README.md, STATE_REPORT.md, [key source files]
```

---

## CI/CD Integration

### GitLab CI Job
The platform includes a GitLab CI job for automated snapshot generation:

```yaml
hawkeye_snapshot:
  stage: audit
  script:
    - mix snapshot --ci
  artifacts:
    paths:
      - _handoff/hawkeye_source_snapshot_*.zip
      - _handoff/STATE_REPORT.md
      - _handoff/SNAPSHOT_MANIFEST.md
    expire_in: 7 days
  when: manual
```

### Usage in CI
1. Navigate to GitLab CI/CD → Pipelines
2. Find latest pipeline
3. Click "Play" button next to `hawkeye_snapshot` job
4. Download artifacts after job completes

---

## AIAD Integration

### For AI Assistants

When working with AIAD systems, use these commands to generate snapshots after significant changes:

```bash
# After implementing new features
mix snapshot
echo "Snapshot generated for feature review"

# For external handoff
mix snapshot --minimal
mix snapshot.verify
echo "Minimal snapshot ready for external analysis"
```

### AIAD Prompt Template for Engineers

```markdown
I need to generate a HAWKEYE snapshot for [purpose: code review/audit/analysis].

Requirements:
- Target audience: [external auditors/ChatGPT/security team]
- Size constraint: [<300MB/<100MB/minimal]
- Include tests: [yes/no]
- Security level: [standard/high]

Please:
1. Generate appropriate snapshot using mix tasks
2. Verify size and security compliance
3. Create handoff package with documentation
4. Provide sharing instructions for target audience
```

---

## Troubleshooting

### Common Issues

#### "ZIP size exceeds limit"
```bash
# Use minimal mode
mix snapshot --minimal

# Or adjust verification threshold
mix snapshot.verify --max-size 400
```

#### "Prohibited content found"
```bash
# Check what's included
mix snapshot.verify --verbose

# Clean build artifacts
mix clean
rm -rf deps _build node_modules

# Regenerate
mix snapshot
```

#### "Archive not found"
```bash
# Check handoff directory
ls -la _handoff/

# Generate new snapshot
mix snapshot
```

### Size Optimization Tips

1. **Use minimal mode** for external reviews
2. **Clean build artifacts** before generation
3. **Check for large generated files**
4. **Exclude custom patterns** if needed

---

## Development

### Modifying Exclusions
Edit `lib/mix/tasks/hawkeye.snapshot.ex`:

```elixir
@exclusions [
  # Add new exclusion patterns here
  "large_data/",
  "**/*.large_file"
]
```

### Custom Reports
Modify `generate_state_report/4` function to include additional system information.

### Integration Testing
```bash
# Test full workflow
mix snapshot
mix snapshot.verify
ls -la _handoff/
```

---

## Contact & Support

### Questions
- Technical issues: Create issue in project repository
- Process questions: Consult with platform team
- Security concerns: Follow security reporting process

### Documentation Updates
This document should be updated when:
- New exclusion patterns are added
- Size targets change
- New analysis workflows are developed
- Security requirements evolve

---

**Generated by**: HAWKEYE Snapshot System
**Classification**: Internal Development Documentation
**Distribution**: Platform Development Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

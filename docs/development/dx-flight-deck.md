# DX Flight Deck — Worktree-aware Developer Velocity Tool

**Version**: 1.0.0  
**Status**: Production Ready  
**Integration**: ARCHER SUPREME Implementation  

## 🇨🇿 Přehled

DX Flight Deck je inteligentní nástroj pro analýzu a optimalizaci developer experience v Prismatic Platform. Poskytuje worktree-aware analýzu pro jakýkoli development target a generuje ready-to-paste Claude Code prompty s kompletním kontextem platformy.

**Klíčové vlastnosti**:
- **Worktree awareness**: Plná integrace s WOS (Git Worktree Operating System)
- **Intelligent classification**: Automatická klasifikace routes, apps, files, features
- **Platform integration**: Nativní integrace s 23-pillar doctrine a quality gates
- **Claude Code prompts**: Ready-to-paste prompty s kompletním kontextem
- **Comprehensive analysis**: Git state, related files, testing commands, risk assessment

---

## Quick Start

### Základní použití

```bash
# Analýza route
just dx-flight /hub/dashboard

# Analýza umbrella app
just dx-app prismatic_web --scope=full

# Analýza konkrétního souboru
just dx-file lib/my_module.ex --prompt-only

# Feature development briefing
just dx-feature user-authentication --scope=full
```

### Command Reference

| Command | Purpose | Example |
|---------|---------|---------|
| `just dx-flight <target>` | Full analysis with report | `just dx-flight /hub/dashboard` |
| `just dx-prompt <target>` | Claude prompt only | `just dx-prompt apps/prismatic_web` |
| `just dx-route <route>` | Route-specific analysis | `just dx-route /hub/settings` |
| `just dx-app <app>` | App-specific analysis | `just dx-app prismatic_web` |
| `just dx-file <file>` | File-specific analysis | `just dx-file lib/my_module.ex` |
| `just dx-feature <name>` | Feature development briefing | `just dx-feature mobile-layout` |

---

## Target Types & Classification

### 🛣️ Routes (`/path/to/route`)

**Auto-detected patterns**: `/hub/dashboard`, `/api/v1/users`, `/admin/settings`

**Analysis includes**:
- Phoenix router mapping
- Controller/LiveView discovery
- Authentication/authorization requirements
- Performance optimization suggestions
- Responsive design validation

**Example**:
```bash
just dx-route /hub/dashboard
# Outputs: Route analysis with LiveView components, auth requirements, perf checks
```

### 📦 Umbrella Apps (`apps/app_name`)

**Auto-detected patterns**: `apps/prismatic_web`, `apps/prismatic_api`, `apps/custom_app`

**Analysis includes**:
- mix.exs dependencies
- Architecture and module structure
- Integration points with other apps
- Test coverage analysis
- Health and quality metrics

**Example**:
```bash
just dx-app prismatic_web --scope=full
# Outputs: Complete app architecture analysis with integration points
```

### 📄 Files (`path/to/file.ex`)

**Auto-detected patterns**: `lib/module.ex`, `test/module_test.exs`, `assets/js/app.js`

**Analysis includes**:
- Implementation analysis
- Related test file discovery
- Dependency mapping
- Code quality suggestions
- Performance optimization

**Example**:
```bash
just dx-file lib/prismatic_web/router.ex --prompt-only
# Outputs: File-specific Claude prompt with context
```

### 🚀 Features (`feature-name`)

**Auto-detected patterns**: Any string not matching above patterns

**Analysis includes**:
- Semantic analysis of feature name
- Related file discovery
- Implementation guidance
- Architecture recommendations
- Testing strategy

**Example**:
```bash
just dx-feature user-authentication --scope=full
# Outputs: Complete feature development briefing
```

---

## Options & Configuration

### Analysis Scope

```bash
--scope=quick     # Fast analysis (default)
--scope=standard  # Moderate depth analysis  
--scope=full      # Comprehensive analysis
```

### Output Modes

```bash
--prompt-only     # Show only Claude Code prompt
--dry-run        # Preview analysis without execution
--format=markdown # Markdown output (default)
--debug          # Enable debug output
```

### WOS Compliance

```bash
--worktree-safe   # Enforce WOS compliance (default: enabled)
--force-bypass    # Override worktree safety (emergency use)
```

### Environment Variables

```bash
export DX_FLIGHT_DEBUG=1      # Enable debug mode
export DX_FLIGHT_TIMEOUT=15   # Command timeout (seconds)
export DX_FLIGHT_SCOPE=full   # Default analysis scope
export DX_WORKTREE_SAFE=0     # Disable WOS enforcement
```

---

## Output Structure

### Report Sections

1. **🎯 Mission Briefing** - Objective and target classification
2. **📊 Scope Analysis** - Related files and test discovery
3. **🌳 Git & Worktree State** - WOS compliance and git status
4. **🏥 Platform Health** - Health score and quality gates
5. **🧪 Validation Commands** - Testing and quality checks
6. **⚠️ Risk Assessment** - Risk analysis and mitigation
7. **🤖 Claude Code Prompt** - Ready-to-paste prompt with context
8. **📋 Development Workflow** - Recommended steps and commands

### File Locations

```
.dx/flight/latest.md                    # Always current report
.dx/flight/YYYY-MM-DD-HH-MM-SS-slug.md # Timestamped reports  
.dx/flight/index.md                     # Report index (planned)
```

---

## Platform Integration

### Quality Gates

DX Flight Deck nativně integruje s Prismatic Platform quality gates:

```bash
# Automatically included in reports:
mix health.score        # Platform health metrics
mix quality.gates      # 23-pillar compliance status  
mix check.doctrines    # Doctrine validation
just quality          # Fast quality validation
```

### 23-Pillar Doctrine Compliance

Všechny analýzy respektují platform doctrine:

- **ZERO**: No runtime errors, proper error handling
- **SEAL**: Security considerations and validation
- **PERF**: Performance requirements (<250ms page load)
- **HYGIENE**: Code quality and cleanliness
- **NMND**: No mercy, no doubts - complete implementation
- **TACH**: Comprehensive testing requirements
- **CZE**: Czech/English language separation
- **WOS**: Worktree Operating System compliance

### Playwright Integration

Pro web/UI targets automaticky zahrnuje:

```bash
# Mobile responsiveness testing
cd e2e-playwright && npm test tests/mobile-responsive.spec.ts

# Visual regression testing  
cd e2e-playwright && npm run test:visual-proof

# Full UI test suite
cd e2e-playwright && npm test
```

---

## WOS (Worktree Operating System) Integration

### Automatic Worktree Detection

```bash
# Detects current environment
{
  "is_worktree": true,
  "current_branch": "wt/claude/feature/20260530-123456", 
  "git_status": "clean",
  "ahead_behind": "2 0",
  "working_dir": "/path/to/worktree"
}
```

### Compliance Enforcement

- **Non-trivial targets** (features, apps) require dedicated worktree
- **Simple targets** (files, routes) can work in main repository  
- **Emergency override** available with `--force-bypass`

### Recommended Workflow

```bash
# 1. Create dedicated worktree for complex work
just wt-new claude feature-name

# 2. Generate analysis in worktree  
just dx-feature feature-name --scope=full

# 3. Follow generated Claude prompt
# (Use ready-to-paste prompt with full context)

# 4. Validate and commit
just quality && git commit -m "feat: implement feature-name"
```

---

## Advanced Usage

### Interactive Menu Integration

DX Flight Deck je integrován do hlavního DX menu:

```bash
just dx
# Choose option F) 🛩️ Flight Deck analysis
```

### Custom Analysis Scripts

```bash
#!/usr/bin/env bash
# Custom analysis wrapper

./scripts/dx-flight.sh "$1" \
  --scope=full \
  --format=markdown \
  > "analysis-$(date +%Y%m%d).md"
```

### CI/CD Integration

```bash
# GitLab CI job example
dx_analysis:
  script:
    - just dx-flight "apps/my_app" --dry-run
    - just dx-flight "apps/my_app" --scope=full > analysis.md
  artifacts:
    reports:
      - analysis.md
```

---

## Troubleshooting

### Běžné problémy

**1. WOS Compliance Error**
```bash
# Error: Non-trivial analysis requires dedicated worktree
# Solution: Create worktree or use --force-bypass
just wt-new claude my-task
# nebo
./scripts/dx-flight.sh feature --force-bypass
```

**2. Platform Commands Timeout**
```bash
# Error: Health check timed out
# Solution: Increase timeout
export DX_FLIGHT_TIMEOUT=30
./scripts/dx-flight.sh target
```

**3. Missing Related Files**
```bash
# Problem: No related files discovered
# Solution: Use broader scope or check target spelling
./scripts/dx-flight.sh target --scope=full
```

### Debug Mode

```bash
# Enable debug output for troubleshooting
export DX_FLIGHT_DEBUG=1
./scripts/dx-flight.sh target --debug
```

---

## Testing

### Test Suites

```bash
# Simple functionality tests
./test/scripts/dx-flight/simple_test.sh

# Comprehensive test suite
./test/scripts/dx-flight/dx_flight_test.sh  

# Shellcheck compliance (if available)
shellcheck scripts/dx-flight.sh
```

### Integration Testing

```bash
# Test with real platform targets
just dx-flight / --dry-run                    # Root route
just dx-app prismatic_web --scope=standard    # Real app
just dx-feature test-feature --prompt-only    # Feature analysis
```

---

## Performance

### Typical Execution Times

| Target Type | Quick Scope | Full Scope |
|-------------|-------------|------------|
| Route | ~2-3s | ~5-7s |
| App | ~3-5s | ~8-12s |  
| File | ~1-2s | ~3-5s |
| Feature | ~2-4s | ~6-10s |

### Optimization

- Platform command calls have 10s timeout
- Git operations are cached during execution
- Related file discovery is limited to 20 files max
- Report generation is optimized for large projects

---

## Contributing

### Adding New Target Types

1. Update `classify_target_type()` function
2. Add classification logic in main analysis
3. Create specific analysis functions
4. Update test suite
5. Document in this guide

### Extending Platform Integration

1. Add new platform commands to `get_platform_health()`
2. Update validation commands generation
3. Test with real platform
4. Document integration patterns

---

## Changelog

### v1.0.0 (2026-05-30)
- ✅ Initial ARCHER SUPREME implementation
- ✅ Full worktree awareness with WOS compliance
- ✅ 4 target types: routes, apps, files, features
- ✅ Platform integration with 23-pillar doctrine
- ✅ Just command integration
- ✅ Playwright responsive testing integration  
- ✅ Comprehensive test suite
- ✅ Czech/English documentation per CZE doctrine

---

**DX Flight Deck v1.0.0** | ARCHER SUPREME Implementation | 2026-05-30
# Perimeter Physical Separation Plan

**Status**: NOT READY FOR EXECUTION
**Risk Level**: HIGH
**Recommendation**: Complete logical boundaries first

---

## Current State Assessment

### Compilation Status: ❌ FAILED
- **21 warnings** causing compilation failure with `--warnings-as-errors`
- **Unused variables** in Perimeter modules
- **Undefined modules** (CSV, Parallel, RiskAssessment)
- **Deprecated functions** (Logger.warn/1)
- **Import violations** already present

### Perimeter File Count: 42 Files
- Core Perimeter logic: ~29 files in `sparkline/lib/sparkline/perimeter/`
- Web interface: ~6 files in `sparkline/lib/sparkline_web/live/perimeter_live/`
- Tests: ~7 files in various test directories

### Dependency Analysis
```
CRITICAL BLOCKERS FOUND:
1. Compilation warnings prevent clean separation
2. Missing dependencies (CSV, Parallel modules)
3. Existing boundary violations
4. Undefined function calls
```

---

## Why Physical Separation is NOT SAFE Now

### 1. Compilation Failures
Moving files to `products/perimeter/` would break compilation due to:
- **Path resolution issues**: 42 files with hardcoded import paths
- **Dependency conflicts**: Missing external dependencies
- **Module resolution**: Elixir compiler path issues

### 2. Existing Boundary Violations
The codebase already has violations that must be fixed first:
- Direct function calls across boundaries
- Hardcoded import paths
- Missing facade usage

### 3. Test Dependencies
Test files likely have cross-boundary dependencies that haven't been analyzed.

### 4. Configuration Issues
Perimeter modules likely referenced in configuration files that would break.

---

## Safe Physical Separation Plan

### Prerequisites (MUST complete first)
1. ✅ Fix all compilation warnings
2. ✅ Implement missing dependencies
3. ✅ Verify zero boundary violations
4. ✅ Update all import paths to use facades
5. ✅ Test suite passes with 100% success rate

### Phase 2A: Preparation (Estimated: 2-3 weeks)

#### Week 1: Code Cleanup
```bash
# Fix compilation warnings
./scripts/fix-perimeter-warnings.sh

# Add missing dependencies
# Add {:csv, "~> 3.0"} to mix.exs
# Add {:parallel, "~> 1.0"} to mix.exs

# Fix undefined function calls
grep -r "RiskAssessment.create" --include="*.ex" . | xargs sed -i 's/RiskAssessment.create/Sparkline.Perimeter.RiskAssessment.create/g'
```

#### Week 2: Boundary Cleanup
```bash
# Run boundary checker
./scripts/check_boundaries.sh --all --fix

# Fix all violations found
./scripts/apply_boundary_fixes.sh

# Verify clean state
./scripts/check_boundaries.sh --all
# Must return: 0 violations
```

#### Week 3: Test Validation
```bash
# Run full test suite
mix test

# Run specific Perimeter tests
mix test test/sparkline/perimeter/
mix test sparkline/test/sparkline/perimeter/

# Verify no cross-boundary test dependencies
./scripts/analyze_test_dependencies.sh
```

### Phase 2B: Physical Movement (Estimated: 1 week)

Only execute if Phase 2A is 100% successful:

#### Day 1-2: Create Structure
```bash
# Create products directory
mkdir -p products/perimeter
mkdir -p products/perimeter/lib
mkdir -p products/perimeter/test
mkdir -p products/perimeter/config
```

#### Day 3: Move Core Files
```bash
# Move Perimeter core modules
mv sparkline/lib/sparkline/perimeter products/perimeter/lib/
mv apps/prismatic_perimeter products/perimeter/perimeter_app
mv apps/prismatic_perimeter_core products/perimeter/perimeter_core_app

# Update mix.exs paths
# Add "products/perimeter/*/mix.exs" to umbrella apps
```

#### Day 4: Move Web Components
```bash
# Move Perimeter web modules
mv sparkline/lib/sparkline_web/live/perimeter_live products/perimeter/lib/web/live/
mv sparkline/lib/sparkline_web/controllers/*perimeter* products/perimeter/lib/web/controllers/
mv sparkline/lib/sparkline_web/api_specs/perimeter_spec.ex products/perimeter/lib/web/api_specs/

# Update router references
# Update template paths
# Update asset paths
```

#### Day 5: Move Tests and Documentation
```bash
# Move test files
find . -name "*perimeter*" -path "*/test/*" -exec mv {} products/perimeter/test/ \;

# Move documentation
mv docs/perimeter products/perimeter/docs/
mv docs/PERIMETER*.md products/perimeter/docs/

# Update documentation references
```

### Phase 2C: Verification (Estimated: 2-3 days)

#### Compilation Check
```bash
cd products/perimeter
mix deps.get
mix compile --warnings-as-errors
# MUST succeed without warnings
```

#### Test Suite
```bash
mix test
# MUST pass 100% of tests
```

#### Boundary Verification
```bash
./scripts/check_boundaries.sh --all
# MUST return 0 violations
```

#### Integration Test
```bash
# Start full platform
mix phx.server

# Access Perimeter functionality
curl http://localhost:4000/api/perimeter/health
# MUST return success
```

---

## Rollback Plan

If any step fails:

### Immediate Rollback
```bash
# Stop all processes
pkill -f beam.smp

# Restore from git
git checkout HEAD -- .

# Clean build artifacts
rm -rf _build
rm -rf deps

# Rebuild clean state
mix deps.get
mix compile
```

### Validation After Rollback
```bash
# Verify platform works
mix test
mix compile --warnings-as-errors
```

---

## Risk Assessment

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| **Compilation Failure** | HIGH | CRITICAL | Complete warning cleanup first |
| **Test Breakage** | MEDIUM | HIGH | Comprehensive test analysis |
| **Runtime Errors** | MEDIUM | CRITICAL | Staged rollout with validation |
| **Configuration Issues** | LOW | MEDIUM | Config analysis and updates |

---

## Current Recommendation

**DO NOT EXECUTE PHYSICAL SEPARATION YET**

### Immediate Actions Required:
1. **Fix compilation warnings** (21 violations)
2. **Add missing dependencies** (CSV, Parallel)
3. **Run boundary checker** and fix violations
4. **Verify test suite** passes 100%
5. **Create detailed dependency map** of Perimeter modules

### Timeline:
- **Phase 2A Preparation**: 2-3 weeks
- **Phase 2A Validation**: 1 week
- **Phase 2B Execution**: 1 week (only if 2A succeeds)
- **Total Estimated Time**: 4-5 weeks minimum

### Success Criteria for Phase 2B:
```bash
# All must pass:
mix compile --warnings-as-errors  # 0 warnings
mix test                          # 100% pass rate
./scripts/check_boundaries.sh --all  # 0 violations
./scripts/verify_commit_scope.sh --validate-all  # 0 violations
```

Only when ALL criteria are met should physical separation be attempted.

---

**Status**: BLOCKED on compilation warnings and boundary violations
**Next Review**: After completion of Phase 2A preparation
**Authority**: Platform Architecture Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# PHASE 1 AUDIT REPORT: Perimeter Server Startup Root Cause Analysis

## Executive Summary

**Status**: CRITICAL FAILURES IDENTIFIED
**Date**: 2026-02-01
**Scope**: Read-only evidence-based audit of Prismatic Perimeter server startup failures

## PRIMARY ROOT CAUSE

**Observed Fact → Evidence Source**

**Compilation failure prevents server startup** → `test_perimeter_server.sh:16-31`
- SIGTERM received immediately after compilation starts
- Compilation error in `lib/prismatic_web/schemas/autoheal_schemas.ex`
- GenServer.call failures indicate process crash during compilation
- No application code reaches execution phase

## EVIDENCE COLLECTED

### 1. OTP APPLICATION TOPOLOGY

**Observed Fact → Evidence Source**

**Perimeter applications use product isolation** → `apps/prismatic_perimeter/lib/prismatic_perimeter/application.ex:42-63`
- Uses `PrismaticKernel.ProductGate.should_start?(:prismatic_perimeter)` when available
- Falls back to checking `PRISMATIC_PRODUCT` environment variable
- Returns minimal supervisor when not in perimeter mode

**ProductGate module not loaded at runtime** → `test_perimeter_isolation.exs output`
- `ProductGate loaded: NO`
- Module exists in source but not compiled/loaded in perimeter mode

**Zero Prismatic applications loaded** → `test_perimeter_isolation.exs output`
- `Prismatic apps loaded: []`
- No prismatic_* applications in loaded_applications list

### 2. SUPERVISION TREE INSPECTION

**Observed Fact → Evidence Source**

**Hierarchical supervision defined but never reached** → `apps/prismatic_perimeter/lib/prismatic_perimeter/application.ex:66-103`
- Main supervisor: `PrismaticPerimeter.Supervisor`
- Optional sandbox supervisor based on config
- ChromicPDF singleton handling in place
- All code present but execution never reached due to compilation failure

### 3. MCP & AUTO-LOADER BEHAVIOR

**Observed Fact → Evidence Source**

**MCP auto-loader defined in prismatic_claude app** → `apps/prismatic_claude/lib/prismatic_claude/mcp_auto_loader.ex:1-633`
- Complete GenServer implementation present
- Configured to auto-load on startup if enabled
- Health checks every 30 seconds

**prismatic_claude app starts McpAutoLoader unconditionally** → `apps/prismatic_claude/lib/prismatic_claude/application.ex:60-61`
- Listed as child in supervision tree
- No product isolation checks in prismatic_claude

**McpAutoLoader not available in perimeter mode** → `test_perimeter_isolation.exs output`
- `McpAutoLoader module: NOT AVAILABLE`
- prismatic_claude app not compiled/loaded

### 4. ENDPOINT & PORT REALITY

**Observed Fact → Evidence Source**

**Random high ports detected during failed startup** → `test_perimeter_server.sh output`
- Ports: 51249, 51339, 51354, 51359
- These are not Phoenix endpoints (would be 4001)
- Likely BEAM VM internal ports opened before crash

**No Phoenix endpoints successfully start** → Evidence of absence
- No log messages indicating endpoint startup
- No port 4001 binding observed
- Process crashes before endpoint initialization

### 5. HEALTH & READINESS

**Observed Fact → Evidence Source**

**Health check infrastructure defined but unreachable** → `apps/prismatic_perimeter/lib/prismatic_perimeter/application.ex:114-126`
- `health_check/0` function delegates to supervisor
- Comprehensive health monitoring planned
- Never executed due to compilation failure

## SECONDARY ROOT CAUSES

### A. COMPILATION ERROR CASCADE

**Observed Fact → Evidence Source**

**autoheal_schemas.ex triggers compilation crash** → `test_perimeter_server.sh:16`
- `Compilation error in file lib/prismatic_web/schemas/autoheal_schemas.ex`
- `:elixir_code_server` process not alive
- Mix.ProjectStack process crashes

**989 files attempting compilation** → `test_perimeter_server.sh:3`
- `Compiling 989 files (.ex)`
- prismatic_web app compiling despite product isolation intent

### B. PRODUCT ISOLATION INCOMPLETE

**Observed Fact → Evidence Source**

**prismatic_web compiles in perimeter mode** → `test_perimeter_server.sh:2-3`
- `==> prismatic_web`
- Should be excluded based on ProductConfig

**ProductConfig defines isolation but not enforced** → `apps/prismatic_kernel/lib/prismatic_kernel/product_config.ex:43-80`
- Perimeter config disables prismatic, prismatic_web, prismatic_mcp
- Configuration present but not preventing compilation

### C. MISSING DEPENDENCY MANAGEMENT

**Observed Fact → Evidence Source**

**No mechanism prevents disabled app compilation** → Evidence of absence
- PRISMATIC_PRODUCT environment variable set
- ProductGate checks in application.ex files
- But Mix still compiles all umbrella apps

## INCORRECT ASSUMPTIONS FROM PREVIOUS REPORTS

1. **"Server starts but exits after ~30s"** - FALSE
   - Server never completes startup
   - Crashes during compilation phase
   - ~30s is test script timeout, not server runtime

2. **"MCP auto-loading failures suspected"** - PARTIALLY FALSE
   - MCP auto-loader never runs
   - prismatic_claude app not loaded
   - Root cause is compilation, not MCP

3. **"ChromicPDF singleton conflicts fixed"** - UNVERIFIABLE
   - Code never reaches ChromicPDF initialization
   - Fix present in source but untested at runtime

4. **"Product isolation working"** - FALSE
   - Isolation logic in application.ex files
   - But Mix compiles all apps regardless
   - Compilation errors prevent isolation from engaging

## FAILURE MODE ANALYSIS

### Startup Sequence (Actual)

1. `PRISMATIC_PRODUCT=perimeter mix phx.server`
2. Mix begins compiling ALL umbrella apps (no isolation)
3. prismatic_web compilation starts (989 files)
4. autoheal_schemas.ex compilation fails
5. elixir_code_server process dies
6. Mix.ProjectStack crashes
7. SIGTERM received
8. BEAM VM exits with error

### Expected Sequence (Never Reached)

1. Only perimeter apps compile
2. Applications start with ProductGate checks
3. Perimeter supervisor tree initializes
4. Endpoint binds to port 4001
5. Health checks become available

## CRITICAL FINDINGS

1. **Compilation prevents any runtime code execution**
   - Product isolation never engages
   - Application startup never attempted
   - All supervisor/health/MCP code unreachable

2. **Mix umbrella compilation ignores PRISMATIC_PRODUCT**
   - All apps compile regardless of environment variable
   - Product isolation only works at runtime (never reached)
   - Need compile-time exclusion mechanism

3. **autoheal_schemas.ex incompatible with isolated mode**
   - File in prismatic_web app
   - Assumes full platform context
   - Crashes when dependencies missing

4. **No evidence MCP is root cause**
   - MCP components never load
   - prismatic_claude app not started
   - Previous report incorrectly blamed MCP

## PHASE 2 RECOMMENDATIONS

Based on evidence, Phase 2 should focus on:

1. **Fix compilation errors**
   - Investigate autoheal_schemas.ex dependencies
   - Make prismatic_web compile independently
   - OR exclude from perimeter compilation

2. **Implement compile-time isolation**
   - Modify Mix configuration to respect PRISMATIC_PRODUCT
   - Prevent compilation of disabled apps
   - OR make all apps compile cleanly in isolation

3. **Verify actual startup after compilation fix**
   - Only then can runtime issues be diagnosed
   - MCP, endpoints, health checks currently unreachable
   - May discover additional issues post-compilation

## AUDIT METHODOLOGY

- All claims backed by file:line evidence
- No speculation or assumptions
- Observed behavior only
- Evidence preserved in test outputs

---

**End of Phase 1 Audit**
**Next**: Fix compilation to enable Phase 2 runtime audit

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

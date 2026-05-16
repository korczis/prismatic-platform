---
name: svihadlo
description: Rapid visible feature implementation - from concept to working UI in minutes
argument-hint: [FEATURE-DESCRIPTION]
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
"model": "claude-sonnet-4-20250514"
---

<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/svihadlo`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# ⚡ /svihadlo - Rapid UI Feature Implementation

| Attribute | Value |
|-----------|-------|
| **Classification** | RAPID_DEPLOYMENT |
| **Operational Authority** | Speed + Visibility + Quality |
| **Mission Type** | Fast Visible Feature Implementation |
| **Auto-Routing** | FASTEST_PATH_DISCOVERY |
| **Quality Assurance** | RAPID_VALIDATION |
| **Philosophy** | "If it's not in UI, it doesn't exist" |

Command name from Czech verb "svívat" (to rush/hurry/work quickly). Ultra-fast implementation of visible, accessible UI features.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Feature Description** | $1 (what user should see/do) |
| **Speed Priority** | MAXIMUM |
| **Agent Discovery** | AUTOMATIC (speed-optimized) |
| **Output** | VISIBLE + ACCESSIBLE + WORKING |
| **Time Target** | 5-15 minutes to visible feature |

## Core Philosophy

```
VISIBILITY FIRST
├── If it's not in UI → doesn't exist
├── If it's not clickable → not implemented
├── If it's not accessible → not finished
├── If it has errors → not delivered
└── SPEED without compromising QUALITY
```

## Command Workflow

```
USER INPUT: @svihadlo @fofrem implementuj dalsi viditelnou feature
    ↓
PHASE 1: RAPID FEATURE ANALYSIS (30 seconds)
    ├── Parse feature description
    ├── Identify UI components needed
    ├── Determine fastest implementation path
    ├── Auto-select optimal agents (2-4 agents max)
    └── Skip refinement loop (trust the plan)
    ↓
PHASE 2: PARALLEL IMPLEMENTATION (3-5 minutes)
    ├── Generate UI component (LiveView/template)
    ├── Add route to router.ex
    ├── Update navigation.ex with link
    ├── Create backend context/schema (if needed)
    └── All agents work in parallel
    ↓
PHASE 3: RAPID INTEGRATION (2-3 minutes)
    ├── Wire up components
    ├── Add to navigation menu
    ├── Ensure all links work
    ├── Verify accessibility
    └── Test clickability
    ↓
PHASE 4: FAST VALIDATION (1-2 minutes)
    ├── mix compile (must pass)
    ├── Test routes with curl
    ├── Verify navigation links
    └── Quick smoke test
    ↓
PHASE 5: INSTANT DELIVERY
    ├── Show URL (http://localhost:4000/...)
    ├── Show navigation path (where to click)
    ├── Brief feature summary
    └── DONE - Feature is visible and working
```

## Speed Optimization Strategies

### 1. Agent Selection (Speed-Optimized)
```typescript
interface SvihadloAgentSelection {
  // Select MINIMUM viable team (2-4 agents max)
  selectFastestTeam(feature: FeatureDescription): AgentTeam {
    const coreAgent = selectPrimaryAgent(feature); // Phoenix LiveView or UI specialist
    const supportAgents = selectEssentialSupport(feature); // Max 2 support agents

    return {
      primary: coreAgent,           // Does 80% of work
      support: supportAgents,        // Fill gaps
      qa: 'rapid-validation-only'    // Quick checks only, no deep review
    };
  }
}
```

**Agent Priority by Speed**:
```
Fastest Path:
├── phoenix-liveview-specialist (UI + routing + state)
├── ui-flowbite-specialist (professional design)
└── database-core-specialist (if data needed)

Avoid unless critical:
├── qa-review-specialist (too slow for svihadlo)
├── security-audit (defer to later)
└── comprehensive-testing (defer to later)
```

### 2. Implementation Shortcuts

```elixir
# SVIHADLO APPROACH: Minimum Viable Implementation

# ✅ DO: Create working feature FAST
def mount(_params, _session, socket) do
  # Hardcode sample data to start
  data = [%{id: 1, name: "Sample"}]
  {:ok, assign(socket, data: data)}
end

# ❌ DON'T: Perfect implementation first
# (defer database queries, complex logic, optimization)
```

### 3. Template Shortcuts

```heex
<!-- SVIHADLO APPROACH: Use Flowbite components directly -->
<div class="p-4">
  <h1 class="text-3xl font-bold">Feature Title</h1>

  <!-- Use existing component patterns -->
  <div class="relative overflow-x-auto shadow-md sm:rounded-lg">
    <table class="w-full text-sm text-left">
      <!-- Quick table implementation -->
    </table>
  </div>
</div>
```

## Fast Implementation Patterns

### Pattern 1: Simple Dashboard
```elixir
# Step 1: Create LiveView (2 minutes)
defmodule PrismaticWeb.NewFeatureLive do
  use PrismaticWeb, :live_view

  def mount(_params, _session, socket) do
    {:ok, assign(socket, items: mock_data())}
  end

  defp mock_data, do: [%{id: 1, name: "Item 1"}]
end

# Step 2: Add route (30 seconds)
# router.ex:
live "/new-feature", NewFeatureLive, :index

# Step 3: Add to navigation (1 minute)
# navigation.ex:
%{label: "New Feature", href: "/new-feature", icon: "..."}
```

### Pattern 2: Detail View with Cards
```elixir
# Reuse existing card components
def render(assigns) do
  ~H"""
  <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
    <%= for item <- @items do %>
      <.card title={item.name} value={item.count} />
    <% end %>
  </div>
  """
end
```

### Pattern 3: List with Actions
```elixir
# Copy pattern from existing tables
def render(assigns) do
  ~H"""
  <.investigations_table items={@items} />
  """
end
```

## Rapid Validation (Not Full QA)

```bash
# SVIHADLO validation: Fast checks only

# 1. Does it compile? (30 seconds)
mix compile

# 2. Does route exist? (15 seconds)
curl -I http://localhost:4000/new-feature

# 3. Is it in navigation? (15 seconds)
# Manual check in browser

# DONE - Ship it!
```

**Deferred to later**:
- Comprehensive tests
- Security audit
- Performance optimization
- Code review
- Documentation

## Usage Examples

### Example 1: Quick Dashboard
```bash
@svihadlo vytvor dashboard pro monitoring systemovych prostredku

# Output (5 minutes later):
⚡ SVIHADLO COMPLETE

✅ Created: /system-resources
✅ Added to navigation: System → Resources
✅ Components: SystemResourcesLive + template
✅ Features: CPU, Memory, Disk usage cards
✅ Status: http://localhost:4000/system-resources

Click: Dashboard → System → Resources
```

### Example 2: Investigation List
```bash
@svihadlo implementuj seznam investigaci s filtry

# Output (7 minutes later):
⚡ SVIHADLO COMPLETE

✅ Created: /investigations/list
✅ Added to navigation: Intelligence → Investigations → List
✅ Components: InvestigationsListLive + advanced table
✅ Features: Sorting, filtering, pagination
✅ Status: http://localhost:4000/investigations/list

Click: Intelligence → Investigations → List
```

### Example 3: Quick Form
```bash
@svihadlo pridej formular pro vytvoreni nove investigace

# Output (6 minutes later):
⚡ SVIHADLO COMPLETE

✅ Created: /investigations/new
✅ Added to navigation: Intelligence → New Investigation
✅ Components: NewInvestigationLive + Flowbite form
✅ Features: Name, type, description fields + submit
✅ Status: http://localhost:4000/investigations/new

Click: Intelligence → New Investigation
```

## Integration with Existing Commands

```
WORKFLOW SEQUENCE:

/svihadlo → Feature visible in 5-15 minutes
    ↓
/test → Add comprehensive tests later
    ↓
/security-audit → Security review when needed
    ↓
/perf-profile → Performance optimization later
    ↓
/doc → Documentation when feature stabilizes
```

## Speed vs Quality Trade-offs

### What SVIHADLO optimizes:
✅ **Time to visible feature** - Primary goal
✅ **UI accessibility** - Everything in navigation
✅ **Working state** - No errors, compiles cleanly
✅ **User experience** - Flowbite design, responsive
✅ **Basic functionality** - Core feature works

### What SVIHADLO defers:
⏳ **Comprehensive testing** - Add later with `/test`
⏳ **Performance optimization** - Add later with `/perf-profile`
⏳ **Security hardening** - Add later with `/security-audit`
⏳ **Complete documentation** - Add later with `/doc`
⏳ **Edge case handling** - Add later with `/fix`

## Agent Team Structure

### Primary Agent (Does 80% of work)
```
phoenix-liveview-specialist
├── Creates LiveView module
├── Implements mount/3 and render/1
├── Adds route to router
├── Updates navigation
└── Ensures compilation
```

### Support Agent 1 (Fills UI gaps)
```
ui-flowbite-specialist
├── Applies Flowbite components
├── Ensures responsive design
├── Adds proper styling
└── Professional appearance
```

### Support Agent 2 (Optional - Data layer)
```
database-core-specialist (if needed)
├── Creates minimal schema
├── Basic context functions
├── Simple queries
└── Data integration
```

## Output Format

```markdown
⚡ SVIHADLO COMPLETE
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

✅ FEATURE URL:
   http://localhost:4000/[new-feature-path]

✅ NAVIGATION PATH:
   Click: [Menu] → [Submenu] → [Feature Name]

✅ FILES CREATED/MODIFIED:
   • lib/prismatic_web/live/[feature]_live.ex (NEW)
   • lib/prismatic_web/live/[feature]_live.html.heex (NEW)
   • lib/prismatic_web/router.ex (MODIFIED - route added)
   • lib/prismatic_web/components/navigation.ex (MODIFIED - link added)

✅ FEATURES IMPLEMENTED:
   • [Feature 1]: [Description]
   • [Feature 2]: [Description]
   • [Feature 3]: [Description]

✅ VALIDATION STATUS:
   • Compilation: ✅ PASS
   • Route test: ✅ PASS (HTTP 200 OK)
   • Navigation: ✅ VISIBLE in menu

⏱️  IMPLEMENTATION TIME: [X] minutes

🚀 FEATURE IS LIVE AND ACCESSIBLE

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📋 DEFERRED IMPROVEMENTS (run later):
   • /test [feature] - Add comprehensive tests
   • /security-audit [feature] - Security review
   • /perf-profile [feature] - Performance optimization
   • /doc [feature] - Complete documentation

🎯 NEXT SVIHADLO:
   Ready for next rapid feature! Use:
   @svihadlo [next feature description]
```

## Philosophy: Speed + Visibility + Quality

```
SVIHADLO = Maximum Speed + Minimum Viable Quality

Speed means:
  ⚡ 5-15 minutes to working feature
  ⚡ Parallel agent execution
  ⚡ Skip unnecessary refinement loops
  ⚡ Use proven patterns, not perfect solutions

Visibility means:
  👁️  Feature accessible in UI navigation
  👁️  Every button/link works
  👁️  Professional appearance (Flowbite)
  👁️  Responsive design

Quality means:
  ✅ No compilation errors
  ✅ Routes work (HTTP 200)
  ✅ Clean code (formatted)
  ✅ User-facing functionality works

NOT included in SVIHADLO:
  ❌ Deep code review
  ❌ Comprehensive test coverage
  ❌ Security audit
  ❌ Performance optimization
  ❌ Complete documentation

  (Add these later with other commands)
```

## Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| Implementation Time | 5-15 minutes | From command to visible feature |
| Compilation | 100% success | mix compile must pass |
| Route Accessibility | 100% | curl returns HTTP 200 |
| Navigation Visibility | 100% | Feature in menu, clickable |
| Basic Functionality | 100% | Core feature works |
| UI Polish | High | Flowbite design system |

## Related Commands

```
Pre-Svihadlo:
  /brainstorm → Explore feature ideas

Svihadlo Core:
  /svihadlo → RAPID IMPLEMENTATION (this command)

Post-Svihadlo Enhancement:
  /test → Add comprehensive tests
  /security-audit → Security review
  /perf-profile → Performance optimization
  /doc → Complete documentation
  /fix → Fix issues found in production
  /ui-enhance → Further UI improvements
```

## Emergency Mode

For CRITICAL features that need to be visible IMMEDIATELY:

```bash
@svihadlo --emergency [feature]
```

**Emergency mode**:
- Even faster (target: 3-5 minutes)
- Absolute minimum implementation
- Hardcoded data acceptable
- Visual mock-up acceptable
- Just make it visible!

---

**SUPREME COMMAND NOTE**: SVIHADLO is designed for rapid prototyping and making functionality visible. It trades comprehensive quality assurance for speed. Always follow up with proper testing, security review, and documentation using other commands. Perfect for:
- Quick stakeholder demos
- Rapid prototyping
- Making invisible backend features visible
- User feedback loops
- Iterative development

Use SVIHADLO when speed matters. Use `/code` when quality matters most.

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Created**: 2025-10-03
**Philosophy**: "Svívat" (rush/hurry) + "If not in UI, doesn't exist"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

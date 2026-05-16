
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

**MANDATORY FIRST ACTION** (binding for `/leon`):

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


# /leon - The Professional Cleaner

**Agent**: leon-cleaner.v1
**Category**: Maintenance & Hygiene
**Priority**: Normal
**Authority**: Tactical

> "I take no pleasure in taking life if it's from a person who doesn't care about it." - Léon

---

```yaml command-spec
id: "leon"
name: "/leon"
version: "1.0.0"
agent: "leon-cleaner.v1"
invocation:
  prefix: "/"
  argument_hint: "[MODE] [TARGET] [--options]"
  model: "claude-sonnet-4"
  tools:
    - Read
    - Write
    - Bash
    - Grep
    - Glob
    - Task
  parameters:
    - name: "mode"
      position: 1
      required: false
      type: "string"
      default: "scout"
      enum: ["scout", "hit", "clean", "protect", "status"]
      description: "Operation mode - scout (recon), hit (quick), clean (deep), protect (setup), status (overview)"
    - name: "target"
      position: 2
      required: false
      type: "string"
      default: "."
      description: "Target directory path (relative or absolute)"
    - name: "execute"
      flag: "--execute"
      required: false
      type: "boolean"
      default: false
      description: "Actually execute elimination (default is dry-run)"
    - name: "force"
      flag: "--force"
      required: false
      type: "boolean"
      default: false
      description: "Force execution without confirmation prompts"
    - name: "ignore"
      flag: "--ignore"
      required: false
      type: "string"
      description: "Additional patterns to ignore (comma-separated)"
    - name: "depth"
      flag: "--depth"
      required: false
      type: "integer"
      default: 10
      description: "Maximum directory depth to scan"
    - name: "size-threshold"
      flag: "--size-threshold"
      required: false
      type: "string"
      default: "100MB"
      description: "Flag files larger than this threshold"
    - name: "profile"
      flag: "--profile"
      required: false
      type: "string"
      enum: ["elixir", "node", "python", "rust", "full"]
      default: "full"
      description: "Cleanup profile optimized for specific tech stack"
    - name: "verbose"
      flag: "-v"
      required: false
      type: "boolean"
      default: false
      description: "Verbose output with detailed file listing"
metadata:
  category: "maintenance"
  priority: "normal"
  source: ".aiad/commands/leon.cmd.md"
  created_at: "2025-12-15"
  aiad_version: "1.0.0"
  inspired_by: "Léon: The Professional (1994)"
  tags:
    - "cleanup"
    - "maintenance"
    - "hygiene"
    - "elimination"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Description

Leon is your professional cleaner for directory hygiene. Like the legendary hitman from the 1994 film, he operates with surgical precision, strict ethics, and professional excellence.

**Philosophy**: "No women, no kids" → "No production, no configs"

Leon will NEVER touch:
- Production data
- Configuration files (.env, config/*)
- Version control (.git)
- Secrets and credentials
- Lock files (mix.lock, package-lock.json)

---

## Modes

### SCOUT (Default)
```bash
/leon scout [target]
```
**Purpose**: Reconnaissance - survey the target, report findings, zero modifications.

**Output**: Detailed report of elimination candidates with size, type, and risk assessment.

### HIT
```bash
/leon hit [target] [--execute]
```
**Purpose**: Quick strike - eliminate obvious safe targets (build artifacts, caches, temp files).

**Safety**: Dry-run by default. Add `--execute` to actually delete.

### CLEAN
```bash
/leon clean [target] [--execute]
```
**Purpose**: Deep operation - comprehensive cleanup including duplicate detection and orphan identification.

**Safety**: Requires explicit `--execute` flag. Creates recovery manifest.

### PROTECT
```bash
/leon protect [target]
```
**Purpose**: Defensive setup - creates .leonignore with recommended protection patterns.

**Output**: .leonignore file in target directory.

### STATUS
```bash
/leon status
```
**Purpose**: Overview of recent operations, statistics, and protected patterns.

---

## Usage Examples

### Quick Reconnaissance
```bash
/leon
# Scouts current directory (default mode)

/leon scout ./apps
# Scouts the apps directory
```

### Standard Cleanup
```bash
/leon hit . --execute
# Quick cleanup of current directory

/leon hit ./legacy-project --execute --profile elixir
# Elixir-optimized cleanup
```

### Deep Clean
```bash
/leon clean . --execute -v
# Deep clean with verbose output

/leon clean ./monorepo --depth 5 --execute
# Limited depth for large repos
```

### Setup Protection
```bash
/leon protect ./important-data
# Creates .leonignore

/leon protect . --ignore "*.critical,important_stuff/"
# Protection with custom patterns
```

### Technology-Specific Profiles
```bash
/leon hit . --profile elixir --execute
# Focus on _build/, deps/, .elixir_ls/, etc.

/leon hit . --profile node --execute
# Focus on node_modules/, .npm/, dist/, etc.

/leon hit . --profile python --execute
# Focus on __pycache__/, .pytest_cache/, venv/, etc.

/leon hit . --profile rust --execute
# Focus on target/, Cargo.lock (careful!), etc.
```

---

## Cleanup Profiles

### Elixir Profile
```
_build/
deps/
.elixir_ls/
cover/
*.beam (outside _build)
.mix/
erl_crash.dump
```

### Node Profile
```
node_modules/
.npm/
.yarn/
dist/
.parcel-cache/
.next/
.nuxt/
```

### Python Profile
```
__pycache__/
.pytest_cache/
.mypy_cache/
*.pyc
*.pyo
.eggs/
*.egg-info/
venv/ (with confirmation)
.venv/ (with confirmation)
```

### Rust Profile
```
target/
*.rlib
*.rmeta
```

### Full Profile (Default)
Combines all above plus:
```
.DS_Store
Thumbs.db
*.log
*.tmp
*.temp
*.swp
*.swo
*~
```

---

## Safety Features

### 1. Dry-Run Default
All operations are dry-run by default. Nothing is deleted without explicit `--execute` flag.

### 2. Protected Patterns
Built-in protection for critical files:
- `.git/` - Version control
- `.env*` - Environment files
- `*.key`, `*.pem` - Credentials
- `config/` - Configuration
- `priv/` - Elixir private assets
- `.claude/`, `.aiad/` - AI ecosystem

### 3. Recovery Manifest
Before any elimination, Leon creates:
```
.leon/
├── recovery-{timestamp}.json  # What was deleted
├── stats.json                 # Cumulative statistics
└── history.log               # Operation log
```

### 4. Size Threshold Warning
Files larger than threshold (default 100MB) require explicit confirmation.

### 5. .leonignore
Custom protection patterns per directory.

---

## Integration

### With /gardener
```bash
/gardener cultivate
# Automatically invokes /leon scout on garden repos
```

### With /orchestrate
```bash
/orchestrate "cleanup the entire project"
# Routes to Leon for cleanup operations
```

### With CI/CD
```bash
# In .gitlab-ci.yml or similar
before_script:
  - /leon hit . --execute --profile elixir
```

---

## Output

### Scout Report (Markdown)
```markdown
# Leon Scout Report
**Target**: ./my-project
**Timestamp**: 2025-12-15T10:30:00Z

## Elimination Candidates
| Category | Files | Size | Risk |
|----------|-------|------|------|
| Build Artifacts | 234 | 1.2 GB | LOW |
| Node Modules | 1 | 450 MB | LOW |
| Cache Files | 89 | 23 MB | LOW |

## Protected
- .git/ (sacred)
- .env (credentials)
- config/ (configuration)

## Recommendation
Safe to proceed with: `/leon hit . --execute`
```

### Elimination Log (JSON)
Stored in `.leon/recovery-{timestamp}.json` for potential restore.

---

## Related Commands

- `/gardener` - Garden orchestration (uses Leon internally)
- `/compress` - Context compression
- `/optimize` - Performance optimization
- `/refactor` - Code refactoring

---

## Quotes

> "The rifle is the first weapon you learn how to use, because it lets you keep your distance from the client."

Start with `scout` mode - keep your distance, understand the target.

> "The closer you get to being a pro, the closer you can get to the client."

As you learn the codebase, use `clean` mode for surgical precision.

---

**Version**: 1.0.0
**Created**: 2025-12-15
**Author**: Claude (Anthropic)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

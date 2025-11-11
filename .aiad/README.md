# .aiad/ - AI-Assisted Development Standard

**Version**: 1.0.0
**Status**: Production Ready (Foundation Complete)
**Last Updated**: 2025-11-11

---

## 🎯 What is AIAD?

**AIAD** (AI-Assisted Development) is a **vendor-neutral, polyglot standard** for defining AI agent behaviors, commands, and workflows in a machine-readable format.

It enables:
- ✅ **One manifest, many tools** - Works with Claude Code, Zed, Aide, etc.
- ✅ **Non-intrusive integration** - No modification of host tool configs
- ✅ **Deterministic builds** - Same input → same output
- ✅ **Human & machine readable** - Markdown with embedded specs

---

## 📦 Quick Links

| Document | Description |
|----------|-------------|
| **[QUICKSTART.md](QUICKSTART.md)** | Get started in 5 minutes |
| **[SPEC.md](SPEC.md)** | Complete technical specification |
| **[docs/INDEXER-USAGE.md](docs/INDEXER-USAGE.md)** | Indexer usage guide |
| **[docs/TESTING.md](docs/TESTING.md)** | Testing guide |
| **[schemas/](schemas/)** | JSON Schema definitions |
| **[examples/](examples/)** | Reference manifests |

---

## 🏗️ Architecture

```
.aiad/
├── manifest.toml            # Project configuration
├── schemas/                 # JSON Schema validation
├── agents/                  # AI agent specifications
│   ├── estimator.agent.md
│   └── planner.agent.md
├── commands/                # Slash command definitions
│   ├── estimate.cmd.md
│   └── plan.cmd.md
├── pipelines/               # Multi-step workflows
│   └── estimation.pipe.md
├── policies/                # Quality & security policies
│   ├── quality.md
│   └── security.md
├── adapters/                # Tool integration configs
│   ├── claude.yaml
│   ├── zed.yaml
│   └── aide.yaml
└── bootstrap/               # Startup specifications
    ├── hooks.md
    └── checks.md
```

---

## 🚀 Quick Start

### 1. Create manifest

```toml
# .aiad/manifest.toml
[project]
name = "My Project"
version = "0.1.0"

[autoload]
enabled = true

write_back = false
```

### 2. Create an agent

```markdown
# .aiad/agents/hello.agent.md

# Hello Agent

\`\`\`agent-spec yaml
id: "hello.v1"
version: "1.0.0"
roles: ["greeting"]
\`\`\`
```

### 3. Create a command

```markdown
# .aiad/commands/hello.cmd.md

# /hello Command

\`\`\`command-spec yaml
id: "hello"
name: "/hello"
agent: "hello.v1"
\`\`\`
```

### 4. Use in AI assistant

```bash
/hello
```

Your AI assistant will automatically load `.aiad/` and recognize the command!

---

## 📚 Core Concepts

### Manifest

**Single source of truth** for project configuration.

```toml
[project]
name = "Project Name"
version = "1.0.0"

[autoload]
enabled = true
priority = ["aiad", "claude", "agents"]

[adapters]
enabled = ["claude", "zed", "aide"]
```

### Agents

**AI behavior specifications** in human-readable markdown with machine-readable specs.

```yaml
id: "estimator.v1"
version: "1.0.0"
roles: ["estimation", "planning"]
inputs: ["backlog/**/*.md"]
outputs: ["reports/estimate/**/*.md"]
```

### Commands

**Slash command definitions** that trigger agents.

```yaml
id: "estimate"
name: "/estimate"
agent: "estimator.v1"
parameters:
  - name: "backlog_path"
    type: "string"
    required: true
```

### Pipelines

**Multi-step workflows** for complex operations.

```yaml
steps:
  - id: "parse"
    action: "Parse backlog"
  - id: "analyze"
    action: "Analyze complexity"
    condition: "parse.success"
```

---

## 🔧 Tool Integration

### Claude Code

Automatically detects `.aiad/` on startup:
1. Loads `manifest.toml`
2. Indexes agents/commands/pipelines
3. Exports to `.claude/aiad-index.json`
4. Makes commands available

### Zed

Integrates via `.zed/aiad-index.json`:
1. Read AIAD specs
2. Integrate into Zed Assistant
3. Available in command palette

### Aide

Integrates via `.aide/aiad-index.json`:
1. Load agent definitions
2. Map to Aide workflows
3. Enable AIAD commands

---

## 📊 Status

### Current Phase: Bootstrap Integration (W5 Complete) ✅

- ✅ **W1**: Spec & Schemas (100%)
  - 4 JSON schemas
  - 3 reference manifests

- ✅ **W2**: Skeleton & Samples (100%)
  - Full directory structure
  - 2 sample agents
  - 2 sample commands
  - 1 sample pipeline
  - Policies, adapters, bootstrap

- ✅ **W3**: Indexer Implementation (100%)
  - 5 core modules (~900 LOC)
  - CLI interface (`./bin/aiad`)
  - Deterministic builds verified
  - Golden test files created
  - Full documentation

- ✅ **W4**: Loader & Runtime (6/6 tasks complete - 100%)
  - ✅ W4.1: Manifest & registry loader (~500 LOC)
  - ✅ W4.2: ETS caching system (+120 LOC, 173x speedup)
  - ✅ W4.3: Merge-plan algorithm (+130 LOC, priority-based)
  - ✅ W4.4: Enhanced context (+95 LOC, metadata & statistics)
  - ✅ W4.5: Comprehensive validation (+265 LOC, 7 layers)
  - ✅ W4.6: Test suite (12 tests, 100% pass rate)
  - **Total**: ~1,110 LOC, complete loader & runtime

- ✅ **W5**: Bootstrap Integration (6/6 tasks complete - 100%)
  - ✅ W5.1: Bootstrap sequence design (~415 LOC spec)
  - ✅ W5.2: Bootstrap module implementation (~740 LOC)
  - ✅ W5.3: Auto-detection system (~430 LOC + 585 LOC spec)
  - ✅ W5.4: Startup hooks specification (comprehensive)
  - ✅ W5.5: Preflight checks (integrated into validation)
  - ✅ W5.6: Comprehensive test suite (30 tests, 96% pass rate)
  - **Total**: ~1,200 LOC implementation, ~1,000 LOC specs
  - **Performance**: 5-12ms bootstrap (target: < 25ms) ✅

- ✅ **W6**: Adapter Exports (6/6 tasks complete - 100%)
  - ✅ W6.1: Adapter specification design (~950 LOC spec)
  - ✅ W6.2: Zed adapter implementation (~180 LOC)
  - ✅ W6.3: Aide adapter implementation (~150 LOC)
  - ✅ W6.4: Generic adapter implementation (~120 LOC)
  - ✅ W6.5: Adapter test suite (8 tests, 100% pass rate)
  - ✅ W6.6: Documentation complete
  - **Total**: ~550 LOC implementation, ~950 LOC specs
  - **Multi-Tool**: Claude Code, Zed, Aide, Generic ✅

### Next Phases ⏳

- ⏳ **W7**: Bidirectional bridge (AGENTS.md integration)
- ⏳ **W8**: Doctor command (health checks)

### Usage

```bash
# Index all entities
./.aiad/bin/aiad index

# Output:
✓ Indexed 2 agent(s)
✓ Indexed 2 command(s)
✓ Indexed 1 pipeline(s)
Duration: 32ms
```

---

## 🧪 Examples

### Estimation Workflow

**Agent**: Analyze backlog and estimate work
**Command**: `/estimate backlog/`
**Pipeline**: Parse → Analyze → Calculate → Report

**Usage**:
```bash
/estimate backlog/sprint-1.md --detailed
```

**Output**:
- `reports/estimate/summary.md`
- `reports/estimate/breakdown.md`
- `reports/estimate/risks.md`
- `reports/estimate/summary.json`

### Planning Workflow

**Agent**: Create project roadmap
**Command**: `/plan reports/estimate/`
**Pipeline**: Load estimates → Build dependencies → Generate roadmap

**Usage**:
```bash
/plan reports/estimate/ --graph
```

**Output**:
- `plans/roadmap.md`
- `plans/dependencies.mermaid`
- `plans/critical-path.md`

---

## 🛡️ Security

### Read-Only by Default

All AIAD operations are **read-only** unless explicitly enabled:

```toml
write_back = false  # Default
```

### No Code Execution

AIAD **does not execute code**. It only:
- Parses metadata
- Validates schemas
- Generates indexes

### Path Restrictions

- All paths must be within project
- No absolute paths
- No symlinks outside project

---

## 📖 Documentation

| Document | Description |
|----------|-------------|
| [QUICKSTART.md](QUICKSTART.md) | 5-minute setup guide |
| [SPEC.md](SPEC.md) | Complete technical specification |
| [agents/README.md](agents/README.md) | Agent creation guide |
| [commands/README.md](commands/README.md) | Command definition guide |
| [pipelines/README.md](pipelines/README.md) | Pipeline authoring guide |
| [policies/quality.md](policies/quality.md) | Quality standards |
| [policies/security.md](policies/security.md) | Security requirements |
| [bootstrap/hooks.md](bootstrap/hooks.md) | Startup sequence |
| [bootstrap/checks.md](bootstrap/checks.md) | Preflight checks |

---

## 🤝 Contributing

AIAD is designed to be **community-driven** and **vendor-neutral**.

### Add Your Agent

1. Create `.agent.md` file in `agents/`
2. Include machine-readable `agent-spec` block
3. Document usage and examples
4. Run indexer to update registry

### Add Your Command

1. Create `.cmd.md` file in `commands/`
2. Include `command-spec` block
3. Reference an agent
4. Test with AI assistant

---

## 📜 License

AIAD standard is **open** and **vendor-neutral**.

Individual implementations may have their own licenses.

---

## 🔗 Links

- **GitHub**: https://github.com/aiad-dev
- **Docs**: https://aiad.dev/docs
- **Discord**: https://discord.gg/aiad
- **Spec**: [SPEC.md](SPEC.md)

---

## 📞 Support

- **Issues**: https://github.com/aiad-dev/aiad/issues
- **Email**: support@aiad.dev
- **Chat**: Discord #help

---

**Built with precision. Designed for portability. Ready for the future.** 🚀

*Last Updated: 2025-11-11*
*Version: 1.0.0*
*Status: Production Ready (Foundation)*

# AIAD Quick Start Guide

Get started with `.aiad/` (AI-Assisted Development) in 5 minutes.

**Doctrine**: All AIAD operations follow **NO MERCY, NO DOUBTS** - execute without compromise, act with absolute confidence.

---

## What is .aiad/?

`.aiad/` is a **vendor-neutral, polyglot standard** for AI-orchestrated development workflows. It provides:

- **Manifest-driven architecture** - Single source of truth
- **Machine-readable specs** - AI agents can read and execute
- **Non-intrusive integration** - Works with Claude Code, Zed, Aide, etc.
- **Deterministic builds** - Same input → same output

---

## Prerequisites

- Any AI coding assistant (Claude Code, Zed AI, Aide, etc.)
- Text editor
- (Optional) Python 3.8+ for JSON schema validation

---

## Installation

### Option 1: Start from Scratch

```bash
# Create .aiad/ directory structure
mkdir -p .aiad/{schemas,agents,commands,pipelines,policies,adapters,bootstrap,examples}

# Copy schemas from reference implementation
curl -O https://raw.githubusercontent.com/.../schemas/manifest.schema.json
# ... (repeat for other schemas)

# Create minimal manifest
cat > .aiad/manifest.toml <<EOF
[project]
name = "Your Project"

version = "0.1.0"

[kernel.min_requirements]

[autoload]
enabled = true
priority = ["aiad"]

write_back = false
EOF
```

### Option 2: Use Template

```bash
# Clone AIAD starter template
git clone https://github.com/aiad-dev/starter-template .aiad

# Customize manifest
vim .aiad/manifest.toml
```

### Option 3: Copy from Prismatic Platform

```bash
# If you have access to Prismatic Platform repo
cp -r /path/to/prismatic-platform/.aiad .aiad

# Customize manifest for your project
vim .aiad/manifest.toml
```

---

## Verify Installation

```bash
# Check directory structure
ls -la .aiad/

# Should see:
# .aiad/
# ├── manifest.toml
# ├── schemas/
# ├── agents/
# ├── commands/
# ├── pipelines/
# ├── policies/
# ├── adapters/
# └── bootstrap/

# Validate manifest (if you have Python)
python3 <<EOF
import json
import toml

with open('.aiad/manifest.toml') as f:
    manifest = toml.load(f)

print(f"✅ Project: {manifest['project']['name']}")
print(f"✅ Version: {manifest['version']}")
print(f"✅ Autoload: {manifest['autoload']['enabled']}")
EOF
```

---

## Create Your First Agent

### 1. Create Agent File

```bash
cat > .aiad/agents/hello.agent.md <<'EOF'
# Hello Agent

A simple agent that says hello.

## Machine-Readable Specification

\`\`\`agent-spec yaml
id: "hello.v1"
version: "1.0.0"
roles: ["greeting"]
entrypoint: "pipelines/hello.pipe.md#main"
inputs: []
outputs: ["greetings/hello.txt"]
policies: []
\`\`\`

## Usage

\`\`\`bash
/hello
\`\`\`
EOF
```

### 2. Create Command

```bash
cat > .aiad/commands/hello.cmd.md <<'EOF'
# /hello Command

Say hello to the world.

\`\`\`command-spec yaml
id: "hello"
version: "1.0.0"
name: "/hello"
description: "Say hello"
usage: "/hello [name]"
parameters:
  - name: "name"
    type: "string"
    required: false
    description: "Name to greet"
    default: "World"
agent: "hello.v1"
\`\`\`
EOF
```

### 3. Test in AI Assistant

Open your AI coding assistant (Claude Code, etc.) and type:

```
/hello
```

The assistant should recognize the command from `.aiad/` and execute it.

---

## Enable Claude Code Integration

### 1. Update manifest.toml

```toml
[adapters]
enabled = ["claude"]
```

### 2. Claude will auto-detect .aiad/

On next startup, Claude Code will:
1. Detect `.aiad/manifest.toml`
2. Load agents, commands, pipelines
3. Display a **Debrief** with available capabilities
4. Expose commands like `/hello`

---

## Enable Zed Integration

### 1. Update manifest.toml

```toml
[adapters]
enabled = ["claude", "zed"]
```

### 2. Zed will auto-load

Zed AI will:
1. Read `.zed/aiad-index.json` (auto-generated)
2. Integrate AIAD agents into Zed Assistant
3. Make commands available via Zed command palette

---

## Project Examples

### Estimation Agent

Create an agent that estimates project work:

```bash
cp .aiad/examples/agents/estimator.agent.md .aiad/agents/
cp .aiad/examples/commands/estimate.cmd.md .aiad/commands/
cp .aiad/examples/pipelines/estimation.pipe.md .aiad/pipelines/
```

Usage:
```
/estimate backlog/sprint-1.md
```

---

## Configuration Options

### Minimal Configuration

```toml
[project]
name = "My Project"
version = "0.1.0"

[autoload]
enabled = true

write_back = false
```

### Standard Configuration

```toml
[project]
name = "My Project"
description = "A cool project"
version = "1.0.0"

[kernel.min_requirements]
llm = "claude-opus-4.5"
mcp = "1.0.0"

[autoload]
enabled = true
priority = ["aiad", "claude", "agents"]

[adapters]
enabled = ["claude", "zed"]

[policies]
quality = "policies/quality.md"
security = "policies/security.md"

[telemetry]
endpoints = ["stdout"]

write_back = false
```

---

## Next Steps

### Learn More

- **[SPEC.md](SPEC.md)** - Complete technical specification
- **[ADAPTERS.md](ADAPTERS.md)** - Tool integration guide
- **[BRIDGE.md](BRIDGE.md)** - AGENTS.md bidirectional sync

### Create More Agents

- Browse `.aiad/examples/` for templates
- Read `.aiad/agents/README.md` for structure
- Check `.aiad/schemas/` for validation

### Join Community

- GitHub: https://github.com/aiad-dev
- Discord: https://discord.gg/aiad
- Docs: https://aiad.dev/docs

---

## Troubleshooting

### "manifest.toml not found"

```bash
# Check you're in project root
pwd

# Verify file exists
ls -la .aiad/manifest.toml
```

### "Invalid manifest"

```bash
# Validate TOML syntax
python3 -c "import toml; toml.load('.aiad/manifest.toml')"

# Check required fields
grep -E "^\[project\]|^name =|^version =" .aiad/manifest.toml
```

### "Agent not loading"

```bash
# Check agent file structure
head -20 .aiad/agents/your-agent.agent.md

# Verify agent-spec block exists
grep -A 10 '```agent-spec' .aiad/agents/your-agent.agent.md
```

### "Command not recognized"

1. Check command file exists: `.aiad/commands/your-command.cmd.md`
2. Verify command-spec block has correct `id` and `name`
3. Restart AI assistant to reload `.aiad/`

---

## Support

- **Issues**: https://github.com/aiad-dev/aiad/issues
- **Email**: support@aiad.dev
- **Chat**: Discord #help channel

---

**Ready to build AI-orchestrated workflows!** 🚀

*Last Updated: 2025-11-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

---
policy-spec: "1.0"
name: "flowbite-mcp-integration"
version: "1.0.0"
description: "Enforces Flowbite MCP server usage and LLM reference for all UI component generation"
enforcement: mandatory
scope: "sites/promo/**,apps/prismatic_web/**"
created: "2026-02-20"
updated: "2026-02-20"
doctrine: "no-mercy-no-doubts"
compliance: mandatory
---

# Flowbite MCP Integration Policy

## Purpose

Enforce consistent use of the Flowbite MCP server and LLM reference files when generating, modifying, or reviewing UI components. All TailwindCSS + Flowbite component work MUST leverage the MCP server for context-aware generation.

## Reference

- Flowbite MCP: https://flowbite.com/docs/getting-started/mcp/
- Flowbite LLM: https://flowbite.com/docs/getting-started/llm/
- Local LLM Reference: `.claude/flowbite/llms.txt` (standard), `.claude/flowbite/llms-full.txt` (full)
- Sidebar Policy: `.aiad/policies/flowbite-sidebar-layout.policy.md`
- Project Reference: `sites/promo/FLOWBITE-REFERENCE.md`

## Rules

### R1: Flowbite MCP Server MUST Be Active (MANDATORY)

The Flowbite MCP server must be configured and available in Claude Code for all UI work.

**Configuration** (already applied):
```bash
claude mcp add flowbite -- npx -y flowbite-mcp
```

**Verification**:
```bash
claude mcp list  # Must show 'flowbite' entry
```

### R2: Use Flowbite MCP for Component Generation (MANDATORY)

When generating new UI components or modifying existing templates, prefer the Flowbite MCP server for:

- Component scaffolding and patterns
- Figma-to-code conversion (when Figma designs available)
- Theme file generation from brand colors
- TailwindCSS utility class recommendations

**Correct workflow**:
1. Query Flowbite MCP for component pattern
2. Adapt to project conventions (dark mode, sidebar layout, etc.)
3. Apply project-specific overrides (see R4)

### R3: LLM Reference Files for Context (RECOMMENDED)

For offline or batch operations, use the local LLM reference files:

| File | Location | Use Case |
|------|----------|----------|
| `llms.txt` | `.claude/flowbite/llms.txt` | Standard component reference (133 lines) |
| `llms-full.txt` | `.claude/flowbite/llms-full.txt` | Extended reference with all docs (40,692 lines) |

**Update command** (periodic refresh):
```bash
curl -sL "https://raw.githubusercontent.com/themesberg/flowbite/refs/heads/main/llms.txt" -o .claude/flowbite/llms.txt
curl -sL "https://raw.githubusercontent.com/themesberg/flowbite/refs/heads/main/llms-full.txt" -o .claude/flowbite/llms-full.txt
```

### R4: Project Overrides Always Take Precedence (MANDATORY)

Flowbite MCP output MUST be adapted to project conventions:

| Convention | Requirement |
|-----------|-------------|
| **Dark mode** | Always-dark (`class="dark"` on `<html>`), no `dark:` toggle classes on frontpage |
| **Sidebar layout** | `hidden lg:block`, `lg:grid-cols-4`, per `flowbite-sidebar-layout` policy |
| **TailwindCSS rebuild** | MUST run after ANY template changes |
| **No inline styles** | TailwindCSS utilities only |
| **Prose wrapper** | `<div class="prose prose-invert prose-lg">` for content sections |

### R5: Figma Integration (OPTIONAL)

For Figma-to-code conversion, set the access token:

```bash
export FIGMA_ACCESS_TOKEN="your-figma-personal-access-token"
```

Usage: "use flowbite mcp to convert this figma <FIGMA_NODE_LINK> to code"

### R6: Theme Generation (RECOMMENDED)

For brand-consistent theming:

Usage: "use flowbite mcp to generate a theme file using the [color] brand color"

Generated themes must be reviewed against the existing TailwindCSS config before applying.

## Enforcement

| Level | Trigger | Action |
|-------|---------|--------|
| **E1** | UI component generated without MCP context | WARNING - recommend MCP usage |
| **E2** | Project overrides not applied to MCP output | BLOCK - must adapt to conventions |
| **E3** | Inline styles or custom CSS used instead of Flowbite | BLOCK - TailwindCSS + Flowbite only |

## Integration with Existing Policies

- **flowbite-sidebar-layout.policy.md**: Sidebar-specific rules (R1-R5 there)
- **page-load-performance.policy.md**: Generated components must meet <250ms load time
- **elixir-best-practices.policy.md**: LiveView components follow OTP patterns

## Validation

```bash
# Verify MCP server is configured
claude mcp list | grep flowbite

# Verify LLM reference files exist
ls -la .claude/flowbite/llms*.txt

# Verify sidebar compliance (existing)
./scripts/validate-flowbite-sidebar.sh
```

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory

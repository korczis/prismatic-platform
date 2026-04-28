---
policy-spec: "1.0"
name: "flowbite-mcp-integration"
version: "1.1.0"
description: "Enforces Flowbite MCP server usage and LLM reference for all UI component generation"
enforcement: mandatory
scope: "sites/promo/**,apps/prismatic_web/**"
created: "2026-02-20"
updated: "2026-02-20"
doctrine: "no-mercy-no-doubts"
compliance: mandatory
---

# FLLM-MCP — Integrace Flowbite přes MCP server (Flowbite MCP Integration Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika **vynucuje použití Flowbite MCP serveru** (Model Context Protocol) jako preferované metody pro generování UI komponent místo ručního psaní HTML/HEEx z paměti. MCP server poskytuje AI asistentovi (Claude Code) kontextově-vědomou knowledge base všech Flowbite komponent přes tool calls jako `mcp__flowbite__convert-figma-to-code` a `mcp__flowbite__generate-theme`. Důvod existence: bez MCP serveru AI asistent generuje UI kód z tréninkových dat, která mohou být zastaralá nebo nepřesná — Flowbite v poslední verzi přidala nové komponenty a změnila syntax některých starých, MCP server vždy vrací aktuální patterny přímo z `flowbite-mcp` npm balíčku.

Politika definuje **6 pravidel (R1-R6)**: R1 (mandatorní) — Flowbite MCP server musí být aktivní, konfigurace přes `claude mcp add flowbite -- npx -y flowbite-mcp`, ověření přes `claude mcp list`. R2 (mandatorní) — pro generování nových UI komponent nebo modifikaci existujících šablon je preferovaná cesta přes MCP server: query Flowbite MCP → adaptace na project konvence → aplikace overrides. R3 (recommended) — pro offline nebo batch operace lze použít lokální LLM reference soubory `.claude/flowbite/llms.txt` (133 řádků, standard reference) a `.claude/flowbite/llms-full.txt` (40 692 řádků, kompletní docs); aktualizace přes `curl` z themesberg/flowbite repozitáře. R4 (mandatorní) — project overrides vždy mají přednost před MCP výstupem: always-dark mode (`class="dark"` na `<html>`, žádné `dark:` toggle třídy), sidebar layout (`hidden lg:block`, `lg:grid-cols-4`), TailwindCSS rebuild po každé změně šablon, žádné inline styles, `<div class="prose prose-invert prose-lg">` wrapper pro content sekce. R5 (optional) — Figma-to-code konverze přes `FIGMA_ACCESS_TOKEN` env var. R6 (recommended) — generování brand-konzistentních témat přes MCP.

Vynucování probíhá ve **třech úrovních**: E1 (warning) — UI komponenta vygenerovaná bez MCP kontextu, doporučuje se přepracování. E2 (block) — project overrides nejsou aplikované na MCP výstup, musí se adaptovat na konvence. E3 (block) — inline styles nebo custom CSS místo Flowbite, povoleny jsou pouze TailwindCSS utility + Flowbite komponenty. Politika se integruje s existujícími politikami: `flowbite-sidebar-layout.policy.md` (sidebar-specific pravidla R1-R5), `page-load-performance.policy.md` (komponenty musí splňovat <250ms load time), `elixir-best-practices.policy.md` (LiveView komponenty následují OTP patterny). Validační příkazy: `claude mcp list | grep flowbite` (MCP konfigurace), `ls -la .claude/flowbite/llms*.txt` (LLM reference soubory), `./scripts/validate-flowbite-sidebar.sh` (sidebar compliance).

## Original English specification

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

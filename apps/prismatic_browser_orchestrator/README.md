# Aplikace Prismatic Browser Orchestrator — Orchestrace browser úloh s vynucováním politik (Prismatic Browser Orchestrator — Policy-Gated Browser Task Orchestration)

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-Browser_Automation-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

`prismatic_browser_orchestrator` koordinuje smyčku plánuj-validuj-vykonej-persistuj pro úlohy automatizace prohlížeče v rámci platformy Prismatic. Modul implementuje striktní bezpečnostní model, ve kterém je obsah webové stránky považován za nedůvěryhodný, výstup plánovače je validován proti přísnému schématu a pro citlivé operace (přihlašování, platby, přechody mezi doménami) je vyžadováno lidské schválení. Orchestrator vynucuje allowlist domén, detekuje citlivá pole a blokuje destruktivní akce — což umožňuje bezpečnou autonomní automatizaci prohlížeče pro OSINT vyšetřování.

Orchestrační smyčka funguje následovně: Planner navrhne akci → PolicyGuard rozhodne (allow / deny / require_approval) → ApprovalGate řeší případné lidské schválení → BrowserAdapter provede validovanou akci → ArtifactStore persistuje snapshoty, screenshoty a strukturovaná data. Smyčka pokračuje, dokud úloha neskončí nebo není zablokována. Klíčové moduly zahrnují `TaskRuntime` (GenServer řídící životní cyklus úloh), `Planner` chování (kontrakt pro plánovače), `Planners.Static` (rule-based implementace), `PolicyGuard` (vynucování allowlistu domén a detekce citlivých polí), `ApprovalGate` (workflow human-in-the-loop) a typové struktury akcí (navigate, click, fill, extract, screenshot).

Bezpečnostní principy vynucují, že žádný kód JavaScript pocházející z plánovače ani z obsahu stránky se nikdy nevyhodnocuje, výstup plánovače je validován proti striktnímu schématu před vykonáním a operátor potvrzuje citlivé operace explicitním approval mechanismem. V rámci Prismatic Platform se `prismatic_browser_orchestrator` integruje s `prismatic_browser` (jako spodní vrstva headless prohlížeče), `prismatic_osint_core` (strukturovaná data putují do OSINT pipeline), `prismatic_audit` (kompletní logování akcí a schvalovacích rozhodnutí pro auditní stopy) a `prismatic_core` (sdílené utility a typy).

## Original English content

## Abstract

`prismatic_browser_orchestrator` coordinates the plan-validate-execute-persist loop for browser automation tasks within the Prismatic Platform. It introduces a strict security model where webpage content is treated as untrusted, planner output is validated against a strict schema, and human approval is required for sensitive operations (login, payment, cross-domain transitions). The orchestrator enforces domain allowlists, detects sensitive fields, and blocks destructive actions -- enabling safe, autonomous browser automation for OSINT investigations.

---

## 1. Architecture & Design

### 1.1 Orchestration Loop

```
Planner proposes action
  -> PolicyGuard evaluates (allow / deny / require_approval)
  -> ApprovalGate handles human approval if needed
  -> BrowserAdapter executes the validated action
  -> ArtifactStore persists snapshots, screenshots, data
  -> Loop until done or blocked
```

### 1.2 Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticBrowserOrchestrator` | Main facade -- start tasks, approve/deny, list tasks |
| `PrismaticBrowserOrchestrator.TaskRuntime` | GenServer managing task lifecycle and step execution |
| `PrismaticBrowserOrchestrator.Planner` | Behaviour contract for action planners |
| `PrismaticBrowserOrchestrator.Planners.Static` | Static (rule-based) planner implementation |
| `PrismaticBrowserOrchestrator.PolicyGuard` | Policy enforcement -- domain allowlists, sensitive field detection |
| `PrismaticBrowserOrchestrator.ApprovalGate` | Human-in-the-loop approval workflow for sensitive actions |
| `PrismaticBrowserOrchestrator.Types` | Typed action structs (navigate, click, fill, extract, screenshot) |
| `PrismaticBrowserOrchestrator.Application` | OTP application supervisor |

### 1.3 Security Model

- **Webpage content is UNTRUSTED** -- no arbitrary JS evaluation from planner or page content
- **Planner output is VALIDATED** against a strict schema before execution
- **PolicyGuard enforces** domain allowlists, detects sensitive fields, blocks destructive actions
- **Human approval required** for login, payment, and cross-domain transitions
- **No arbitrary JavaScript** evaluation from planner or page content

---

## 2. Usage

### 2.1 Starting a Task

```elixir
{:ok, task_id} = PrismaticBrowserOrchestrator.start_task(
  goal: "Extract company data from Justice.cz",
  start_url: "https://or.justice.cz/ias/ui/rejstrik",
  allowed_domains: ["or.justice.cz"],
  max_steps: 50,
  timeout_ms: 300_000
)
```

### 2.2 Monitoring & Approval

```elixir
# Get task state
{:ok, task} = PrismaticBrowserOrchestrator.get_task(task_id)

# List all tasks
tasks = PrismaticBrowserOrchestrator.list_tasks(status: :running)

# Approve a pending action
:ok = PrismaticBrowserOrchestrator.approve(approval_id, "operator@example.com")

# Deny with reason
:ok = PrismaticBrowserOrchestrator.deny(approval_id, "operator@example.com", "Domain not authorized")
```

---

## 3. Platform Integration

- **[Prismatic Browser (`prismatic_browser`)](../prismatic_browser/README.md)**: Provides the underlying headless browser adapter for executing validated actions
- **[Prismatic Core (`prismatic_core`)](../prismatic_core/README.md)**: Core platform utilities and types
- **[Prismatic OSINT Core (`prismatic_osint_core`)](../prismatic_osint_core/README.md)**: Structured data from browser tasks feeds into the OSINT pipeline
- **[Prismatic Audit (`prismatic_audit`)](../prismatic_audit/README.md)**: All browser actions and approval decisions are logged for audit trails
- **[Apps Overview](../README.md)**: Full umbrella application directory

---

## 4. Dependencies

| Dependency | Purpose |
|------------|---------|
| `prismatic_browser` (umbrella) | Headless browser adapter |
| `prismatic_core` (umbrella) | Core platform utilities |
| `jason` ~> 1.4 | JSON encoding/decoding |
| `telemetry` ~> 1.2 | Metrics and observability |
| `phoenix_pubsub` ~> 2.1 | Event broadcasting |

---

## 5. Testing

```bash
cd apps/prismatic_browser_orchestrator
mix test --trace
mix test.coverage
```

Test coverage enforced at 100% via ExCoveralls.

---

## 6. Configuration

```elixir
config :prismatic_browser_orchestrator,
  default_max_steps: 50,
  default_timeout_ms: 300_000,
  adapter: PrismaticBrowser.Adapter
```

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_browser`](../prismatic_browser/README.md)
- [`prismatic_core`](../prismatic_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — Browser Automation

- [`prismatic_browser`](../prismatic_browser/README.md)
- `prismatic_browser_orchestrator` _(this app)_


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `ApprovalRequest`
- `PolicyDecision`
- `PrismaticBrowserOrchestrator`
- `PrismaticBrowserOrchestrator.Application`
- `PrismaticBrowserOrchestrator.ApprovalGate`
- `PrismaticBrowserOrchestrator.Planner`
- `PrismaticBrowserOrchestrator.Planners.Static`
- `PrismaticBrowserOrchestrator.PolicyGuard`
- `PrismaticBrowserOrchestrator.TaskRuntime`
- `PrismaticBrowserOrchestrator.Types`
- `TaskState`
<!-- /RDME:MODULE-INDEX -->

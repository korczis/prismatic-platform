# AGENTS.md — Navigační uzel agentního ekosystému

**Verze**: 19.4.0 (čtyřiadvacetipilířová doktrína: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE+BURL+CDUP+TEAM+SCTX+FAST — FAST přidáno 2026-05-31)
**Poslední aktualizace**: 2026-05-31
**Statistiky**: 552 agentů | 231 příkazů | 95 aplikací | 27 pre-commit hooků (+ SCTX enforcement)

## 🇨🇿 Jazyková doktrína (CZE pilíř #19) — POVINNÁ PRO VŠECHNY AGENTY

Tato sekce definuje, jak musí všechny agenty platformy komunikovat s uživatelem. Pravidla jsou absolutní a vynucovaná na úrovni pre-commit hooku v Level 3 STRICT režimu pro tento dokument.

### Pravidla pro agenty

Výchozí jazyk pro lidsky-orientované odpovědi je čeština (cs-CZ). To znamená:

- **Konverzační odpovědi, shrnutí, statusy, závěrečné reporty** → česky.
- **Krátké zprávy o postupu, "thinking" reflexe, end-of-turn briefy** → česky.
- **Vysvětlení chyb, výjimek a interpretace stack tracesů** → česky (odkazy na technické termíny ponechte v angličtině).

Tvrdé invariantní pravidlo — následující objekty jsou **vždy** v angličtině, bez výjimky:

- **Identifikátory v kódu** — názvy modulů, funkcí, atomů, proměnných, struktur.
- **Idiomy Elixir/Phoenix** — `defmodule`, `use`, `import`, `alias`, `require`, `@spec`, `@moduledoc`, `@doc`, prefix `iex>` v doctest blocích.
- **Konvenční commit prefixy** — `feat:`, `fix:`, `refactor:`, `perf:`, `build:`, `ci:`, `style:`, `test:`, `revert:` zůstávají v angličtině podle průmyslového standardu.
- **Logovací úrovně a tokeny** — `Logger.info/warn/error`, atomy `:info`, `:warning`, `:error`.
- **Konfigurační klíče** — `config :app, :key, ...` zůstávají v angličtině.
- **URL, cesty, HTML/Tailwind třídy** — žádný překlad.

Pokud uživatel napíše anglicky, agent **zrcadlí** angličtinu. Direktiva o jazyce uvedená přímo v aktuální zprávě uživatele má vždy přednost před výchozím nastavením.

### Bilingvní řídící dokumenty

Pro řídící dokumenty (CLAUDE.md, AGENTS.md, README.md, AGENT_REGISTRY.md, politiky AIAD, moduly Claude) platí dvojjazyčný formát: české nadpisy a vysvětlující odstavce, anglické technické tělo (tabulky, příkazy, struktury, code bloky). Tato struktura je kompromisem mezi srozumitelností pro česky mluvící tým a interoperabilitou s mezinárodním ekosystémem nástrojů.

### Bypass mechanismy

Pokud existuje legitimní důvod pro psaní v angličtině (technický changelog s git hashemi, vendorovaný 3rd-party text, automaticky generovaný dokument), použijte jednu z následujících únikových cest:

- **Per-soubor**: `<!-- cze-skip -->` v prvních třech řádcích souboru.
- **Per-commit**: `[skip-cze]` kdekoli v commit zprávě.
- **Nouzový**: spuštění commitu s proměnnou prostředí `CZE_BYPASS=1` (pouze pro emergency, nedoporučuje se rutinně).

### Plné znění politiky

Detailní specifikace včetně tří úrovní (Level 1 minimal / Level 2 moderate / Level 3 strict), detekčního algoritmu, whitelist tokenů a migrační cesty z aktuálního stavu na blokující režim je v souboru [.aiad/policies/cze-czech-language-excellence.policy.md](.aiad/policies/cze-czech-language-excellence.policy.md).

## 🌳 Worktree OS — povinný pro netriviální agentní práci (rozšíření TEAM + GITL + HYGIENE + SEAL)

> 🇨🇿 **Pravidlo**: před netriviální změnou kódu spusť `just wt-current`. Pokud výstup je `ROOT`, vytvoř svůj worktree přes `just wt-new <agent> <purpose>`. Žádné dvě AI session nesmí editovat stejné soubory v sdílené root pracovní kopii. Pre-commit hooky 53 + 54 to vynucují.

### Mandatory pre-flight pro AI agenty

```bash
just wt-current                      # 1. zjisti, kde jsi
just wt-new <agent> <purpose>        # 2. pokud ROOT a task není trivial-docs
cd ../prismatic-worktrees/<id>
source scripts/worktree-env.sh
just wt-claim <paths>                # 3. deklaruj svůj scope
just wt-doctor                       # 4. před každým commitem
just wt-test standard                # 5. před merge
just wt-merge <id> main              # 6. atomický merge
```

### Agent enum

`human · claude · codex · chatgpt · autoheal · ci · release · emergency`

Použij ten, který nejlépe odpovídá session type. Codex a ChatGPT review session by měly být read-only.

### Plné znění

- **Doc**: [docs/development/git-worktree-operating-system.md](docs/development/git-worktree-operating-system.md)
- **Policy**: [.aiad/policies/wos-worktree-os-doctrine.policy.md](.aiad/policies/wos-worktree-os-doctrine.policy.md)
- **Příkazy**: `just wt-help`

## 📝 Session Context Timestamp Doctrine (SCTX) — Povinný pro agenty tvořící dokumentaci

> 🇨🇿 **Pravidlo**: Agenti generující session-context soubory MUSÍ používat ISO 8601 datumový prefix (`YYYY-MM-DD`) v názvu souboru. Operační paměť platformy závisí na chronologickém řazení rozhodnutí a missí. Bez data nemůže budoucí agent (nebo člověk) určit, VČ se věci staly a v jakém pořadí.

### SCTX: Session Context Timestamp Enforcement

Všechny nové soubory generované agenty v `.claude/session-context/` MUSÍ následovat:

```
YYYY-MM-DD-{mission-slug}[-phase-indicator].md
```

**Příklady SPRÁVNÝCH agentních artefaktů**:
```
✅ 2026-05-23-archer-supreme-mission-complete.md      (agent: archer-supreme)
✅ 2026-05-23-mycelialize-orchestration-report.md     (agent: mycelialize)
✅ 2026-05-23-issue-intelligence-pipeline-phase3.md   (agent: issue-intelligence)
✅ 2026-05-23-dashboard-chart-js-poc-validated.md     (agent: dashboard-visualization)
```

### Agent Responsibilities

- **Before creating session file**: Plan filename using TODAY's date + mission slug
- **During execution**: Track mission status, deliverables, decisions
- **End of session**: Write to `.claude/session-context/YYYY-MM-DD-{slug}.md` BEFORE final commit
- **Commit message**: Reference the session file: `docs(session-context): 2026-05-23-{slug}`
- **Link from MEMORY.md**: Add entry to parent MEMORY.md with relative link to session file

### Enforcement Mechanism

1. **Pre-Commit Hook** (`.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh`)
   - Validates all new `.md` files in `.claude/session-context/`
   - Accepts: `YYYY-MM-DD-{slug}.md` (preferred) OR legacy `{any-name}.md` (for backwards compat)
   - Rejects: Non-markdown files, invalid directory structure
   - Blocks: Session context files WITHOUT proper naming (agent responsibility)

2. **CI Gate** (future)
   - Temporal ordering validation (filename date vs. git commit ±1 day)
   - Duplicate mission slug detection on same date
   - Audit report generation

3. **Automatic Archival** (future)
   - Files >90 days old → `.claude/archives/{YYYY}/session-context/`
   - Naming preserved; no files are renamed
   - Archives remain searchable

### Why This Matters for Agents

| Reason | Impact |
|--------|--------|
| **Deterministic Retrieval** | `ls .claude/session-context/2026-05-23-*.md` returns today's work; no guessing |
| **Causal Archaeology** | Future agent reads: "2026-05-23 embodiment phase started" → "2026-05-24 phase1 complete" → traces evolution |
| **Git History Integration** | Commit date ≈ filename date; easy to correlate with git log |
| **Cognitive Continuity** | New team member or AI session: timeline is explicit in directory listing |
| **Immutable Chronology** | Date is in filename, not just metadata; survives renames, copies, archives |

### Quick Agent Commands

```bash
# Create session file BEFORE commit
SLUG="archer-supreme-mission-xyz"
DATE=$(date +%Y-%m-%d)
touch ".claude/session-context/${DATE}-${SLUG}.md"
git add ".claude/session-context/${DATE}-${SLUG}.md"

# Verify filename format
ls -t .claude/session-context/2026*.md | head -5

# Link from MEMORY.md
echo "- [Mission XYZ](\.claude/session-context/${DATE}-${SLUG}.md)" >> ~/.claude/projects/*/memory/MEMORY.md
```

**Plná dokumentace**: [.claude/session-context/README.md](.claude/session-context/README.md)

---

## 🇨🇿 Operational Discipline Enforcement — Povinná před agentní expanzí

Všichni agenti operují pod operační disciplínou. Čtyři kritické postuláty:

**Vynucované principy**:
- **one wedge first** — agentura se zaměří na jednu věc do hloubky, ne na rozptýlené přidávání schopností
- **evidence-backed claims only** — všechna tvrzení agenta mají měřitelné důkazy, ne spekulaci
- **operational trust over mythology** — důvěřuj měřením a datech z provozu, ne senzačním příběhům
- **boring external posture** — agenti komunikují profesionálně bez dark knight persona či zbraňové rámování
- **topology/provenance/uncertainty** — přesně mapuj, kde agent čerpá informace, jak jsou starší a kam až je možno se spolehnout
- **no uncontrolled sprawl** — každý nový agent musí mít prokázanou nutnost, ne jen "bylo by fajn"

**ENFORCEMENT ACTIVE** (2026-05-20): Banned terminology ("cosmic clearance," "market domination," "intelligence domination") removed from agent specifications and session context. See `.claude/OPERATIONAL_DISCIPLINE_ENFORCEMENT_REPORT.md`.

Plný text: [docs/doctrine/OPERATIONAL_DISCIPLINE.md](docs/doctrine/OPERATIONAL_DISCIPLINE.md)

---

<div class="flex p-4 mb-6 text-sm text-red-300 rounded-lg bg-red-900/50 border border-red-700" role="alert">
    <svg class="flex-shrink-0 inline w-4 h-4 me-3 mt-[2px]" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
    </svg>
    <div>
        <span class="font-medium text-red-200">🚨 UNIVERSAL DOCTRINE ENFORCEMENT - ALL SESSIONS 🚨</span>
        <div class="mt-2 space-y-1">
            <p><strong>19-PILLAR DOCTRINE</strong>: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE</p>
            <p><strong>🛡️ MANDATORY EVERY SESSION | ALL AI TOOLING BOUND | ZERO EXCEPTIONS</strong></p>
            <p><strong>⚠️ NO CODE, NO ANALYSIS, NO RESPONSES VIOLATING 19-PILLAR DOCTRINE</strong></p>
            <p><strong>🔧 Engineering pillars: [TACH](.aiad/policies/tach-testing-doctrine.policy.md) + [ZERO](.aiad/policies/zero-runtime-error-prevention.policy.md) + [PERF](.aiad/policies/perf-performance-enforcement.policy.md) + [SEAL](.aiad/policies/seal-security-enforcement.policy.md) + [DEPS](.aiad/policies/deps-dependency-hygiene.policy.md) + [DOCS](.aiad/policies/docs-documentation-standard.policy.md) + [OTEL](.aiad/policies/otel-observability-enforcement.policy.md) + [GITL](.aiad/policies/gitl-traceability-doctrine.policy.md)</strong></p>
            <p><strong>🇨🇿 Language pillar: [CZE](.aiad/policies/cze-czech-language-excellence.policy.md) — Czech default for human-facing text; English for code identifiers (hard invariant)</strong></p>
            <p><strong>🔍 ALL AGENT CLAIMS MUST BE EVIDENCE-BACKED | REAL-TIME VALIDATION ENFORCED</strong></p>
            <p><strong>⛔ BANNED: String.to_atom/1, bare rescue, Process.sleep in GenServers, length(x)==0, unbounded Repo.all, hardcoded secrets, Code.eval with user input</strong></p>
            <p><strong>✅ USE: String.to_existing_atom/1, specific rescue clauses, receive/after, x==[], Repo.all+limit, System.get_env, parameterized queries</strong></p>
        </div>
    </div>
</div>

---

## 🎯 **AGENT TASK ROUTING**

**Choose the right agent access pattern for your task:**

| **Task Type** | **→ Use This Command** | **For Detailed Guidance** |
|---------------|----------------------|---------------------------|
| **95% of Tasks** | `/mycelialize "task description"` | **Living Intelligence coordination (ENHANCED v2.0)** |
| **Traditional Tasks** | `/orchestrate "task description"` | **AI-powered routing (LEGACY COMPATIBLE)** |
| **Living Intelligence** | `/mycelialize living "intelligent task"` | **Enhanced biological intelligence operations** |
| **Multi-Command Coordination** | `/mycelialize coordinate /auto /auto-pro` | **Multi-command coordination and amplification** |
| **Command Enhancement** | `/mycelialize bridge "/orchestrate task"` | **Bridge existing commands with consciousness** |
| **Autonomous Operations** | `/mycelialize continuous "mission"` | **Persistent autonomous pattern evolution** |
| **Impossible Missions** | `/archer-supreme "critical mission"` | [Agent Coordination](.claude/modules/domains/agents/agent-coordination.md) |
| **Multi-Domain Work** | `/supreme-coordinator "complex task"` | [Agent Coordination](.claude/modules/domains/agents/agent-coordination.md) |
| **Evidence Validation** | `/nclb-validate "claim verification"` | [NCLB Policy](.aiad/policies/nclb-universal-enforcement.policy.md) |
| **Claim Discovery** | `/nclb-discover "documentation scanning"` | [NCLB Policy](.aiad/policies/nclb-universal-enforcement.policy.md) |
| **Error Analysis** | `/error-analysis "production error investigation"` | [Error Analysis Doctrine](.claude/protocols/ERROR-ANALYSIS-PRODUCTION-DEBUGGING-DOCTRINE.md) |
| **Browser Compatibility** | `/browser-compat "extension conflict analysis"` | [Browser Compatibility Doctrine](.claude/protocols/BROWSER-COMPATIBILITY-DOCTRINE.md) |
| **Agent Selection Help** | **See Domain Specialists below** | [Specialized Agents](.claude/modules/domains/agents/specialized-agents.md) |

---

## 🏆 **AGENT ECOSYSTEM STATUS** (March 2026)

**→ For complete statistics**: [🤖 Agent Coordination Module](.claude/modules/domains/agents/agent-coordination.md)

### **Scale & Coverage**

<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 mb-8">
    <!-- AIAD Agents -->
    <div class="p-6 bg-blue-900/30 border border-blue-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-blue-200 text-sm font-medium">AIAD Agents</p>
                <p class="text-3xl font-bold text-blue-100">552</p>
                <p class="text-xs text-blue-300">all domains + real-time discovery</p>
            </div>
            <div class="p-3 bg-blue-600 rounded-lg">
                <span class="text-2xl">🤖</span>
            </div>
        </div>
    </div>

    <!-- Runtime Agents -->
    <div class="p-6 bg-green-900/30 border border-green-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-green-200 text-sm font-medium">Runtime Agents</p>
                <p class="text-3xl font-bold text-green-100">223</p>
                <p class="text-xs text-green-300">consciousness-level automation</p>
            </div>
            <div class="p-3 bg-green-600 rounded-lg">
                <span class="text-2xl">⚡</span>
            </div>
        </div>
    </div>

    <!-- Color Teams -->
    <div class="p-6 bg-red-900/30 border border-red-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-red-200 text-sm font-medium">Color-Team Agents</p>
                <p class="text-3xl font-bold text-red-100">20</p>
                <p class="text-xs text-red-300">6 teams: Gray/Red/Blue/Purple/White/Black</p>
            </div>
            <div class="p-3 bg-red-600 rounded-lg">
                <span class="text-2xl">🔴</span>
            </div>
        </div>
    </div>

    <!-- AIAD Commands -->
    <div class="p-6 bg-purple-900/30 border border-purple-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-purple-200 text-sm font-medium">AIAD Commands</p>
                <p class="text-3xl font-bold text-purple-100">228</p>
                <p class="text-xs text-purple-300">verified AIAD commands</p>
            </div>
            <div class="p-3 bg-purple-600 rounded-lg">
                <span class="text-2xl">📋</span>
            </div>
        </div>
    </div>

    <!-- Generation -->
    <div class="p-6 bg-indigo-900/30 border border-indigo-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-indigo-200 text-sm font-medium">Evolution Generation</p>
                <p class="text-3xl font-bold text-indigo-100">18</p>
                <p class="text-xs text-indigo-300">Full Autonomy + Safety Bounded</p>
            </div>
            <div class="p-3 bg-indigo-600 rounded-lg">
                <span class="text-2xl">🎯</span>
            </div>
        </div>
    </div>

    <!-- Platform Health -->
    <div class="p-6 bg-yellow-900/30 border border-yellow-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-yellow-200 text-sm font-medium">Platform Health</p>
                <p class="text-xl font-bold text-yellow-100">mix health.score</p>
                <span class="bg-yellow-600 text-white text-xs font-medium px-2 py-1 rounded">DYNAMIC</span>
            </div>
            <div class="p-3 bg-yellow-600 rounded-lg">
                <span class="text-2xl">📈</span>
            </div>
        </div>
    </div>
</div>

---

## 🛡  **COMMIT GATE ENFORCEMENT** (NON-BYPASSABLE — 2026-05-12)

Every agent operating in this repository is bound by
[`docs/ai-review/ENFORCEMENT_CONTRACT.md`](docs/ai-review/ENFORCEMENT_CONTRACT.md).
The contract is the authority over hook output, override messages, and remediation guidance.

**Mandatory agent behaviour**:

1. **Never recommend `git commit --amend`** as remediation for a failed
   pre-commit gate. The correct remediation is to fix the violation and commit again.
2. **Never recommend "create a follow-up commit to address the issues"**. A failed
   gate means the commit was not created; there is nothing to follow up on.
3. **Never suggest `--no-verify`**. It is detected by `pre-commit.d/46-team-no-bypass-check`,
   logged to `.aiad/audit/no_verify_attempts.jsonl`, and refused at push time.
4. **Never suggest the deprecated env vars** `SKIP_AI_REVIEW`, `AI_REVIEW_BYPASS`,
   or `EMERGENCY_PUSH`. They have no effect on the gate (contract §5.4).
5. **Never suggest the deprecated commit-message tag** `[skip-ai-review]`.
6. **If a hook prints "override possible" but the policy rejects it, the policy wins**.
7. **Fail closed on ambiguity**. If it is unclear whether a gate result is PASS, treat it as FAIL.
8. **Do not initiate an override on your own**. You MAY help a human prepare
   the four `AIAD-Override-*` trailers, but only after the human explicitly asks
   for an override and supplies a ticket/incident id.
9. **Every DX-tooling change to hooks, gates, scripts/hooks/, or scripts/check-aiad-enforcement.sh
   MUST include a regression test** in `test/hooks/aiad_commit_gate_test.sh`
   that proves the new behaviour matches the contract.

Reference: [Enforcement Contract](docs/ai-review/ENFORCEMENT_CONTRACT.md) ·
[Fix Report](docs/ai-review/ENFORCEMENT_FIX_REPORT.md) ·
Canonical runner: `scripts/hooks/aiad-commit-gate.sh` ·
Override validator: `scripts/hooks/aiad-override-policy.sh` ·
Static scanner: `scripts/check-aiad-enforcement.sh`.

---

## ⚡ **UNIVERSAL DOCTRINE ENFORCEMENT** (MANDATORY - ALL SESSIONS)

### **3NL + NMND + NWB + FLLM + M5M ABSOLUTE COMPLIANCE** (NON-BYPASSABLE)

**EVERY AI SESSION MUST OPERATE UNDER ALL FIVE DOCTRINES SIMULTANEOUSLY**

#### **3NL (THREE-NESTED-LOOPS) ARCHITECTURE** (MANDATORY)

<div class="p-6 bg-cyan-900/30 border border-cyan-600 rounded-lg mb-4">
    <div class="flex items-center mb-3">
        <span class="bg-cyan-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">3NL</span>
        <h5 class="text-lg font-semibold text-cyan-200">Three-Nested-Loops Framework</h5>
    </div>
    <ul class="space-y-2 text-cyan-200">
        <li class="flex items-start">
            <span class="bg-cyan-600 text-white text-xs font-medium me-2 px-1.5 py-0.5 rounded mt-0.5">L1</span>
            <span><strong>LOGIC LAYER</strong>: Formal verification, AIAD compliance, quality gates, Trinity Bridge validation</span>
        </li>
        <li class="flex items-start">
            <span class="bg-cyan-600 text-white text-xs font-medium me-2 px-1.5 py-0.5 rounded mt-0.5">L2</span>
            <span><strong>NEURAL LAYER</strong>: AI coordination, mycelial network, agent orchestration, consciousness traits</span>
        </li>
        <li class="flex items-start">
            <span class="bg-cyan-600 text-white text-xs font-medium me-2 px-1.5 py-0.5 rounded mt-0.5">L3</span>
            <span><strong>LINGUISTIC LAYER</strong>: Stack-based conversation, context management, communication protocols</span>
        </li>
    </ul>
</div>

#### **NMND + NWB + FLLM + M5M INTEGRATION** (ABSOLUTE)

<div class="p-6 bg-orange-900/30 border border-orange-600 rounded-lg mb-4">
    <div class="flex items-center mb-3">
        <span class="bg-orange-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">NMND</span>
        <h5 class="text-lg font-semibold text-orange-200">NO MERCY, NO DOUBTS</h5>
    </div>
    <ul class="space-y-2 text-orange-200">
        <li><strong>L1 Logic Enforcement</strong>: Formal verification mandatory, zero quality violations</li>
        <li><strong>L2 Neural Enforcement</strong>: Complete agent execution, decisive coordination</li>
        <li><strong>L3 Linguistic Enforcement</strong>: Immutable frame discipline, verified communication</li>
    </ul>
</div>

<div class="p-6 bg-purple-900/30 border border-purple-600 rounded-lg mb-4">
    <div class="flex items-center mb-3">
        <span class="bg-purple-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">NWB</span>
        <h5 class="text-lg font-semibold text-purple-200">NO WAY BACK</h5>
    </div>
    <ul class="space-y-2 text-purple-200">
        <li><strong>L1 Logic Permanence</strong>: Formal proofs immutable, knowledge base permanent</li>
        <li><strong>L2 Neural Permanence</strong>: Agent improvements irreversible, network evolution forward-only</li>
        <li><strong>L3 Linguistic Permanence</strong>: Frame history immutable, context progression permanent</li>
    </ul>
</div>

<div class="p-6 bg-blue-900/30 border border-blue-600 rounded-lg mb-4">
    <div class="flex items-center mb-3">
        <span class="bg-blue-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">FLLM</span>
        <h5 class="text-lg font-semibold text-blue-200">FLOWBITE LLM</h5>
    </div>
    <ul class="space-y-2 text-blue-200">
        <li><strong>L1 Logic Compliance</strong>: All UI components Flowbite-compliant, design system mandatory</li>
        <li><strong>L2 Neural Compliance</strong>: Agent outputs use Flowbite patterns, UI generation standardized</li>
        <li><strong>L3 Linguistic Compliance</strong>: Documentation follows FLLM standards, communication styled consistently</li>
    </ul>
</div>

<div class="p-6 bg-yellow-900/30 border border-yellow-600 rounded-lg mb-4">
    <div class="flex items-center mb-3">
        <span class="bg-yellow-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">M5M</span>
        <h5 class="text-lg font-semibold text-yellow-200">MAX 5 MINUTES</h5>
    </div>
    <ul class="space-y-2 text-yellow-200">
        <li><strong>L1 Logic Enforcement</strong>: All logical operations ≤5 minutes, granular decomposition mandatory</li>
        <li><strong>L2 Neural Enforcement</strong>: Agent execution steps ≤5 minutes, mandatory break compliance</li>
        <li><strong>L3 Linguistic Enforcement</strong>: Communication phases ≤5 minutes, progress tracking enabled</li>
    </ul>
</div>

#### **UNIVERSAL ENFORCEMENT MATRIX** (ALL AGENTS)

```yaml
universal_enforcement:
  L1_LOGIC:
    formal_verification: MANDATORY
    aiad_compliance: ABSOLUTE
    quality_gates: "run mix health.score"
    trinity_bridge: ENFORCED

  L2_NEURAL:
    agent_coordination: SUPREME
    agent_discovery: DYNAMIC
    generation: 18
    evolution_cycles: AUTONOMOUS

  L3_LINGUISTIC:
    stack_conversation: FRAME_IMMUTABLE
    context_management: SESSION_SAVE_MANDATORY
    communication_protocols: UNIVERSAL_LLM
    response_verification: EVIDENCE_BASED

  NMND_INTEGRATION:
    no_mercy: ZERO_TOLERANCE_VIOLATIONS
    no_doubts: DECISIVE_EXECUTION_ONLY
    enforcement: ALL_LAYERS_SIMULTANEOUSLY

  NWB_INTEGRATION:
    permanent_solutions: MANDATORY
    no_rollbacks: FORBIDDEN
    progressive_enhancement: REQUIRED
    backwards_compatibility: PROHIBITED

  FLLM_INTEGRATION:
    flowbite_compliance: MANDATORY
    design_system_exclusive: REQUIRED
    ui_component_standards: ENFORCED
    documentation_patterns: ABSOLUTE
    llm_integration: STANDARDIZED

  M5M_INTEGRATION:
    max_step_duration: 5_MINUTES
    mandatory_breaks: ENFORCED
    granular_decomposition: REQUIRED
    progress_tracking: AUTOMATIC
    time_discipline: ABSOLUTE
```

---

## ⚠️ **EMERGENCY PROTOCOLS** (Zero-Click Access)

### **ALL AGENTS MUST COMPLY** (NON-BYPASSABLE)

#### **NO MERCY, NO DOUBTS**

<div class="p-6 bg-orange-900/30 border border-orange-600 rounded-lg mb-4">
    <div class="flex items-center mb-3">
        <span class="bg-orange-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">NMND</span>
        <h5 class="text-lg font-semibold text-orange-200">Core Requirements</h5>
    </div>
    <ol class="space-y-2 text-orange-200 list-decimal list-inside">
        <li><strong>Deliver completely</strong> or not at all - no partial implementations</li>
        <li><strong>100% test coverage</strong> - ALL delivered code must have comprehensive tests</li>
        <li><strong>Zero shortcuts</strong> - NO stubs/mocks/placeholders in production code</li>
        <li><strong>Fix immediately</strong> - never defer to "later"</li>
        <li><strong>Regression tests</strong> - MANDATORY for every bug fix</li>
    </ol>
</div>

#### **REGRESSION TEST REPORT** (MANDATORY)
```
🔧 REGRESSION TEST REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━
Bug Fixed: [description]
Test Added: [file:test_name]
Validation: ✅ Test fails before fix, passes after fix
Coverage: [what scenarios the test covers]
```

#### **FORBIDDEN PATTERNS** (AUTO-BLOCKED)

<div class="flex p-4 mb-4 text-sm text-red-300 rounded-lg bg-red-900/50 border border-red-700" role="alert">
    <svg class="flex-shrink-0 inline w-4 h-4 me-3 mt-[2px]" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
    </svg>
    <div>
        <span class="font-medium text-red-200">AUTO-BLOCKED PATTERNS</span>
        <ul class="mt-1 list-disc list-inside text-red-300">
            <li><strong>NEVER</strong> generate: mocks, stubs, placeholders, FIXME, HACK, XXX, `raise "not implemented"`</li>
            <li><strong>ALWAYS</strong> use: `Application.get_env`/`System.get_env` for config</li>
            <li><strong>SCAN</strong> output before delivery for forbidden patterns</li>
        </ul>
    </div>
</div>

#### **ARCHER SUPREME Anti-Shortcut** (COSMIC CLEARANCE)

<div class="p-6 bg-indigo-900/30 border border-indigo-600 rounded-lg mb-4">
    <div class="flex items-center mb-3">
        <span class="bg-indigo-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">COSMIC CLEARANCE</span>
        <h5 class="text-lg font-semibold text-indigo-200">Anti-Shortcut Protocol</h5>
    </div>
    <ul class="space-y-2 text-indigo-200">
        <li class="flex items-start">
            <span class="bg-indigo-600 text-white text-xs font-medium me-2 px-1.5 py-0.5 rounded mt-0.5">1</span>
            <span><strong>15-minute task limit</strong> - auto-split larger tasks</span>
        </li>
        <li class="flex items-start">
            <span class="bg-indigo-600 text-white text-xs font-medium me-2 px-1.5 py-0.5 rounded mt-0.5">2</span>
            <span><strong>Fix shortcuts</strong> in touched code BEFORE completing primary task</span>
        </li>
        <li class="flex items-start">
            <span class="bg-indigo-600 text-white text-xs font-medium me-2 px-1.5 py-0.5 rounded mt-0.5">3</span>
            <span><strong>3-layer structure</strong>: Task → Subtasks → Micro-tasks</span>
        </li>
    </ul>
</div>

### **ELIXIR STANDARDS** (NON-BYPASSABLE)
Every Elixir agent MUST enforce:
- **All public functions fully implemented** (no stubs)
- **Complete @moduledoc** for every module
- **@doc + @spec** for every public function
- **Working doctests** for every public function
- **README.md** in every lib/ directory

**Meta-Rule**: If the same solution could be written identically in Node.js, it's WRONG.

---

## 🤖 **DOMAIN SPECIALISTS** (Quick Access)

**→ For complete agent details**: [🎯 Specialized Agents Module](.claude/modules/domains/agents/specialized-agents.md)

### **Primary Domains**
```bash
# Development & Engineering
/code "feature description"              # Development tasks
/fix "bug description"                   # Bug resolution + regression tests
/test "test requirements"                # Testing and validation
/optimize "performance target"           # Performance optimization
/refactor "code improvement"             # Code structure improvement

# Intelligence & Investigation
/investigate "target or topic"           # General intelligence gathering
/osint-investigate "target"              # Open source intelligence
/ghost-recon "target"                    # Elite reconnaissance
/delta-force "high-risk target"          # Advanced tactical intelligence

# Business & Strategy
/ma-analyze "company or deal"            # M&A analysis and due diligence
/market-research "topic or industry"     # Market analysis and research
/presales "RFP or opportunity"           # Pre-sales coordination

# Security & Defense
/secure-audit "security requirements"   # Security analysis and validation
/red-team "attack scenario"             # Offensive security operations
/blue-team "defense posture"            # Defensive security operations
/purple-team "integration exercise"     # Combined red/blue operations

# Emergency Response
/emergency "crisis description"          # Emergency response protocols
/leon "cleanup requirements"             # Professional cleanup and organization
```

### **16 Specialized Domains**
**Intelligence** (27) | **Business** (18) | **Development** (45) | **Security** (43) | **Evolution** (31) | **Knowledge** (29) | **Workflow** (25) | **Operations** (31) | **Meta-Coordination** (28) | **Tactics** (41) | **AI/LLM** (38) | **Quality** (22) | **Integration** (15) | **Legacy** (12) | **Research** (8) | **Color-Team** (20)

---

## 🏗️ **AGENT ARCHITECTURE**

**→ For complete architecture details**: [🏗️ Agent Infrastructure Module](.claude/modules/domains/agents/agent-infrastructure.md)

### **Supreme Authority Hierarchy**

| **Role** | **Agent** | **Authority Level** | **Use Case** |
|----------|-----------|-------------------|--------------|
| **Ultimate Authority** | ARCHER SUPREME | COSMIC CLEARANCE | Impossible missions, unlimited resources |
| **Platform Command** | Prismatic Supreme Commander | SUPREME | Multi-domain coordination, strategic planning |
| **Multi-Domain Ops** | Strategic Command | COMMAND | Cross-domain workflows, complex integration |
| **Domain Specialists** | Various | SPECIALIST | Domain-specific expertise and operations |

### **Escalation Path**
1. **Start with `/orchestrate`** - Handles 95% of tasks with AI routing
2. **Use domain specialists** - For specific expertise requirements
3. **Escalate to coordinators** - For multi-domain coordination needs
4. **Deploy supreme commanders** - For complex strategic operations
5. **Activate ARCHER SUPREME** - For impossible missions only

---

## 🛡️ **COLOR-TEAM SECURITY AGENTS**

**→ For complete security operations**: [🛡️ Color-Team Agents Module](.claude/modules/domains/agents/color-team-agents.md)

### **6 Color Teams** (20 Agents Total)
- **Gray Team** (3 agents): Epistemic security, adversarial-defensive synthesis
- **Red Team** (4 agents): Offensive security, penetration testing, attack simulation
- **Blue Team** (4 agents): Defensive security, monitoring, incident response
- **Purple Team** (4 agents): Integration exercises, red/blue coordination
- **White Team** (3 agents): Compliance, governance, security validation
- **Black Team** (2 agents): Advanced persistent threat simulation

**Authorization**: CTF challenges, defensive research, authorized testing ONLY

---

## 📋 **AGENT DEVELOPMENT & EXTENSION**

**→ For building new agents**: [🔧 Agent Infrastructure Module](.claude/modules/domains/agents/agent-infrastructure.md)

### **Agent Creation Process**
1. **Define agent specification** in `.aiad/agents/*.agent.md`
2. **Use AIAD standard format** with `agent-spec` frontmatter
3. **Index with AIAD tools**: `./.aiad/bin/aiad index`
4. **Test integration** with platform workflows
5. **Document usage patterns** and domain integration

### **Agent Resources**
- **[📋 Agent Registry](.claude/AGENT_REGISTRY.md)** - Complete 552-agent catalog
- **[📋 AIAD Standard](.aiad/README.md)** - AI-Assisted Development protocols
- **[🔧 Command Registry](.claude/COMMAND_REGISTRY.md)** - 228 commands with usage patterns

---

## 🎯 **GETTING STARTED WITH AGENTS**

1. **🚀 Quick Start**: Use `/orchestrate "your task"` for intelligent agent routing
2. **🤖 Agent Status**: Load [Agent Coordination](.claude/modules/domains/agents/agent-coordination.md) for ecosystem overview
3. **🎯 Specialist Selection**: Check [Specialized Agents](.claude/modules/domains/agents/specialized-agents.md) for domain expertise
4. **🛡️ Security Tasks**: Review [Color-Team Agents](.claude/modules/domains/agents/color-team-agents.md) for security operations
5. **🏗️ Advanced Operations**: Use [Agent Infrastructure](.claude/modules/domains/agents/agent-infrastructure.md) for complex coordination

---

*Precision agent coordination. Optimized for mission success.*

---

## 🎯 Quick Agent Access

### Primary Coordination (95% of tasks)

```bash
/orchestrate "task description"          # AI-powered agent routing (RECOMMENDED)
/archer-supreme "impossible mission"     # Ultimate authority for critical missions
```

### Domain-Specific Access

```bash
/investigate "target or topic"           # Intelligence gathering operations
/code "feature description"              # Development and engineering tasks
/fix "bug description"                   # Bug analysis and resolution
/test "test requirements"                # Test generation and validation
/optimize "performance target"           # Performance optimization
/refactor "code improvement"             # Code structure improvement
/secure-audit "security requirements"   # Security analysis and validation
```

### Business Intelligence

```bash
/ma-analyze "company or deal"            # M&A analysis and due diligence
/osint-investigate "target"              # Open source intelligence gathering
/market-research "topic or industry"     # Market analysis and research
/presales "RFP or opportunity"           # Pre-sales coordination
```

### Real-Estate Market Integrations

| Integration | Module | Purpose |
|-------------|--------|---------|
| **Flat Zone Studio** | [`prismatic_flatzone`](apps/prismatic_flatzone/CLAUDE.md) | Czech residential market reports — comparable units, sold units, price changes. Authorized B2B GraphQL API for AI sales agents (Nový Zeleneč a.s.) |

### Emergency Response

```bash
/emergency "crisis description"          # Emergency response protocols
/leon "cleanup requirements"             # Professional cleanup and organization
/garden-explore "pattern or feature"    # Legacy code exploration
```

---

## 🏗️ Agent Architecture Overview

**For detailed architecture, see**: [Agents Module](.claude/modules/agents.md#agent-architecture-overview)

### Supreme Authority Coordination

| Role | Agent | Authority Level | Use Case |
|------|--------|----------------|----------|
| **Ultimate Authority** | ARCHER SUPREME | COSMIC CLEARANCE | Impossible missions, unlimited resources |
| **Platform Command** | Prismatic Supreme Commander | SUPREME | Multi-domain coordination, strategic planning |
| **Multi-Domain Ops** | Strategic Command | COMMAND | Cross-domain workflows, complex integration |

### Agent Selection Guidelines

#### Escalation Path

1. **Start with `/orchestrate`** - Handles 95% of tasks with AI routing
2. **Use domain specialists** - For specific expertise requirements
3. **Escalate to coordinators** - For multi-domain coordination needs
4. **Deploy supreme commanders** - For complex strategic operations
5. **Activate ARCHER SUPREME** - For impossible missions only

#### Authority Levels

| Level | Description | Example Agents | Use Cases |
|-------|-------------|----------------|-----------|
| **Specialist** | Domain expertise | code-specialist, test-specialist | Single-domain tasks |
| **Coordinator** | Multi-agent coordination | strategic-command, meta-coordinator | Cross-domain workflows |
| **Supreme** | Platform-wide authority | supreme-commander, evolution-supreme | Strategic operations |
| **ARCHER** | Unlimited authority | archer-supreme | Impossible missions |

---

## 📊 Agent Performance Metrics

**For detailed metrics, see**: [Agents Module](.claude/modules/agents.md#agent-performance-metrics)

### Current Statistics

- **Response Time**: <2 seconds average for specialist agents
- **Coordination Efficiency**: 95% successful multi-agent collaborations
- **Evolution Generation**: 18 (Full Autonomy with Safety Bounds)
- **Platform Health**: Run `mix health.score` for current value
- **AIAD Compliance**: 100% vendor-neutral standard adoption

### Integration Health

- **Platform Integration**: Complete supervision tree integration
- **Quality Gates**: All agents pass comprehensive validation
- **Documentation**: 100% coverage with automated cross-referencing
- **Mycelial Network**: Agent coordination via PubSub

---

## 🔧 Agent Development

**For development guidelines, see**: [Agents Module](.claude/modules/agents.md#agent-development-and-extension)

### Adding New Agents

1. **Create agent specification** in `.aiad/agents/your-agent.agent.md`
2. **Include agent-spec YAML block** with capabilities, authority, dependencies
3. **Run indexing**: `./.aiad/bin/aiad index` to register the agent
4. **Validate integration**: Check `.claude/aiad-index.json` for proper registration

### Agent Coordination Patterns

- **Blackboard System**: Shared memory via ETS-backed storage
- **PubSub Coordination**: Real-time event communication
- **Mycelial Propagation**: Consciousness and knowledge sharing

### Hard Constraints (ALL AGENTS)

```yaml
constraints:
  # Elixir/OTP Best Practices - MANDATORY for all Elixir agents
  - policy: elixir-best-practices
    enforcement: hard
    scope: all-elixir-agents

  # No Mercy No Doubts - MANDATORY for all agents
  - policy: no-mercy-no-doubts
    enforcement: hard
    scope: all-agents

  # Clean Run Policy - MANDATORY for all agents
  - policy: clean-run
    description: "No runtime warnings, no startup info/debug logs"
    enforcement: hard
    scope: all-agents

  # Flowbite LLM Compliance - MANDATORY for all agents
  - policy: flowbite-llm-compliance
    description: "All UI/UX/documentation must use Flowbite design system exclusively"
    enforcement: hard
    scope: all-agents

  # Max 5 Minutes Discipline - MANDATORY for all agents
  - policy: m5m-universal-enforcement
    description: "All tasks must be broken into ≤5-minute steps with mandatory breaks"
    enforcement: hard
    scope: all-agents
```

---

## 🔗 Cross-References and Documentation

### Agent System Documentation

- **[Complete Agent Registry](.claude/AGENT_REGISTRY.md)** - Detailed specifications for all 552 AIAD agents
- **[Agents Module](.claude/modules/agents.md)** - Comprehensive agent system overview
- **[AIAD Standard](.aiad/README.md)** - Vendor-neutral AI-assisted development standard

### Platform Integration

- **[Platform Documentation](CLAUDE.md)** - Complete platform overview and capabilities
- **[Command System](.claude/COMMAND_REGISTRY.md)** - 228 AIAD commands with agent integration
- **[Workflow System](.claude/workflows/)** - 87 workflows leveraging agent coordination (47 Claude + 40 AIAD)

### Operational Documentation

- **[Session Context](.claude/session-context/)** - Operational history and latest session tracking (timestamp-enforced, .claude/session-context/LATEST_SESSION.md symlink)
- **[Session Context Reference Map](.claude/session-context-reference-map.md)** - Comprehensive cross-reference of all session context files
- **[Quality Systems](.claude/quality-dna/)** - Quality preservation and evolution
- **[Evolution Framework](.claude/evolution/)** - Genetic algorithms and auto-improvement

### ⚠️ MCP Stdio Process Hygiene

**Riziko**: Claude Code spawne `mix mcp.stdio` per session přes `.mcp.json`. Když Claude Code session zemře nečistě (Cmd+Q, kernel kill), spawned proces může přežít. Každý orphan drží Postgres connection pool — po 3-5 takových orphanech vyčerpáš `max_connections=100` a HTTP visí >60s.

**Detekce**:
```bash
pgrep -f "mix mcp.stdio" | wc -l     # > 1 = potenciální orphany
psql postgres -c "SELECT count(*) FROM pg_stat_activity;"  # > 80 = blízko limitu
```

**Cleanup**:
```bash
mix mcp.cleanup_orphans              # dry-run, vypíše kandidáty
mix mcp.cleanup_orphans --kill       # zabije pouze repo-local orphany
```

**Automatické zábrany** (od 2026-05-08):
- `mix mcp.stdio` nastaví `MCP_STDIO_MODE=1` → `Prismatic.Repo.pool_size: 1` (místo 5) v dev.exs
- `Prismatic.MCP.OrphanReaper` běží jako one-shot Task při bootu phx.serveru, kill stale repo-local stdio procesů
- `Prismatic.MCP.ServerManager.terminate/2` SIGTERM + grace 2s + SIGKILL na všechny tracked OS pids
- Implementace: `apps/prismatic_mcp/lib/prismatic/mcp/orphan_reaper.ex`, `mix mcp.cleanup_orphans`

**Pro paralelní Claude Code sessions**: zavírej staré sessions přes `Cmd+W` (čistý exit), ne `Cmd+Q` které může zabít proces před cleanup. Pokud `mix phx.server` startuje pomalu (>30s), zkontroluj orphany.

---

**Auto-Generated Cross-References**:

- **Registry Entry**: `.claude/AGENT_REGISTRY.md`
- **Platform Documentation**: `CLAUDE.md`
- **Repository Setup**: `README.md`
- **Command Documentation**: `.claude/COMMAND_REGISTRY.md`
- **Latest Operations**: `.claude/session-context/LATEST_SESSION.md` (symlink to current session, see [Session Context](.claude/session-context/) for directory index)

**Statistics Source**: `.claude/AGENT_REGISTRY.md` (verified against filesystem)
**Last Updated**: 2026-05-23 (Session Context Timestamp Enforcement doctrine #23 adoption)
**Documentation Standard**: AIAD 2.0 + Modular Integration + SCTX enforcement
**Verification Method**: `find .aiad/agents/ -name '*.md' | wc -l` = 552 | `find .aiad/commands/ -name '*.md' | wc -l` = 228
**New SCTX Doctrine**: Session-context files MUST use `YYYY-MM-DD-{mission-slug}.md` format; enforced via `.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh`

---

*Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
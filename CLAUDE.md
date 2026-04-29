# CLAUDE.md — Navigační uzel platformy Prismatic

**Verze**: 18.6.0 (CZE pilíř #19 eskalace na Level 3 BLOCKING — 2026-04-28)
**Poslední aktualizace**: 2026-04-28
**Statistiky platformy**: 552 AIAD agentů | 228 AIAD příkazů | 92 aplikací | 15 334 zdrojových souborů | 6 501 testovacích souborů | **Skóre zdraví: `mix health.score`** | Validováno přes `mix prismatic.stats.validate`
**Doktrína**: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE** — devatenáct pilířů vynucování: architektura, exekuce, permanence, design systém, časová disciplína, validace evidence, zajištění testů, bezpečnost běhu, výkonová zábrana, bezpečnostní zámky, hygiena závislostí, úplnost dokumentace, vynucování pozorovatelnosti, linkování sledovatelnosti, pokrytí znalostí, vynucování README, integrita odkazů, hygiena repozitáře, **excelence českého jazyka**

> 🇨🇿 **CZE pilíř #19 (Level 3 STRICT — blocking pro P0 cesty)**: Mateřský jazyk pro lidi, anglický pro stroje. Výchozí jazyk odpovědí: čeština (cs-CZ). Identifikátory v kódu, idiomy Elixir/Phoenix, úrovně logu a prefixy konvenčních commitů (`feat:`/`fix:`/`refactor:`/`perf:`/`build:`/`ci:`/`style:`/`test:`/`revert:`) → vždy EN. Plné znění politiky najdete v souboru `.aiad/policies/cze-czech-language-excellence.policy.md`. Bypass per-commit: `[skip-cze]` v commit zprávě. Bypass per-soubor: `<!-- cze-skip -->` v hlavičce. Nouzový bypass: `CZE_BYPASS=1 git commit ...`.

---

## 🇨🇿 Manažerské shrnutí — co tato platforma dělá a proč

Prismatic Platform je interaktivní rozhodovací a OSINT pracovní prostor postavený na ekosystému Elixir/Phoenix, který slouží jako zázemí pro náročnou due-diligence práci, vyšetřování ohrožení kritické infrastruktury a M&A analýzy. Platforma je organizována jako monorepo s 92 umbrella aplikacemi, 552 specializovanými AIAD agenty a 228 příkazy AIAD doménového jazyka.

Klíčový princip: **každý uživatelsky orientovaný text musí být v češtině, každý technický identifikátor musí zůstat v angličtině**. Tato dualita je vynucována pilířem CZE jako blokující pre-commit kontrola na nejvýše postavených dokumentech (CLAUDE.md, AGENTS.md, README.md, AGENT_REGISTRY.md). Pro ostatní řídící dokumenty (politiky AIAD, moduly Claude, README jednotlivých aplikací, marketingové stránky) platí poradní (advisory) režim, který signalizuje, kde je třeba doplnit českou hlavičku nebo vysvětlující odstavec.

Platforma sleduje jednotnou doktrínu zahrnující devatenáct pilířů. Tyto pilíře nejsou jen abstraktní zásady — každý z nich má svůj policy soubor v adresáři `.aiad/policies/`, často také pre-commit hook v adresáři `.githooks/pre-commit.d/` a CI gate, který běží přes `mix check.doctrines`. Pilíře vznikaly postupně podle praktických potřeb: ZERO pro prevenci pádových chyb za běhu, SEAL pro bezpečnost, PERF pro výkonnostní omezení, NMND („žádná milost, žádné pochyby") pro nulovou toleranci k zástupným implementacím, NWB („žádná cesta zpět") pro permanentní řešení bez zpětné kompatibility, a tak dále až k nejnovějšímu CZE pro zajištění komunikační jasnosti pro česky mluvící tým a zákazníky.

### Jak používat tento dokument

Tento soubor slouží jako rozcestník — ne jako kompletní specifikace. Pro konkrétní úkol najdete v tabulce níže odkaz na příslušný modul. Tabulky a technické bloky jsou ponechány v angličtině podle pravidla CZE o zachování technické interoperability, ale nadpisy sekcí, vysvětlující odstavce a manažerská shrnutí jsou česky.

Pokud jste nový člen týmu, doporučujeme tento postup: nejprve si přečtěte [Core Platform modul](.claude/modules/core/core-platform.md), poté [AGENTS.md](AGENTS.md) pro pochopení agentního ekosystému, a nakonec relevantní doménové moduly podle vaší role (vývojářská, bezpečnostní, kvalitativní, atd.). Pro přístup k přepsanému návodu, jak doplnit CZE-kompatibilní nadpisy do existujících dokumentů, použijte šablonu na konci souboru `.aiad/policies/cze-czech-language-excellence.policy.md`.

Pravidla pro práci s platformou jsou jednoduchá, ale striktní: nepřipouští se zástupné implementace v `lib/` kódu, není povolena obejití pre-commit hooků pomocí `--no-verify`, každá oprava chyby musí mít regresní test, každá změna musí projít přes 19-pilířovou validaci. Toto není byrokracie — je to ochrana před technickým dluhem, který se v platformě s 15 334 zdrojovými soubory dokáže rychle nahromadit.

---

## 🎯 **INTELLIGENT TASK ROUTING / Inteligentní směrování úkolů**

**For any task, find the optimal module below:**

| **Task Type** | **→ Load This Module** | **Purpose** |
|---------------|----------------------|-------------|
| **Platform Understanding** | [📊 Core Platform](.claude/modules/core/core-platform.md) | Statistics, achievements, current state |
| **Agent Selection/Usage** | [🤖 Agent Hub](AGENTS.md) + [Coordination](.claude/modules/domains/agents/agent-coordination.md) | 552 agents, command patterns, routing |
| **Development Work** | [💻 Development](.claude/modules/domains/development/development.md) | Elixir/OTP standards, best practices, tools |
| **Feature Usage** | [⚡ Features](.claude/modules/domains/features/features.md) | OSINT, Academy, API, Perimeter, DD systems |
| **Security Tasks** | [🛡️ Security](.claude/modules/domains/security/security.md) | Color-teams, threat analysis, security ops |
| **Quality Work** | [🎖️ Quality](.claude/modules/domains/quality.md) | Quality gates, enforcement, monitoring |
| **Infrastructure/Deploy** | [🏗️ Infrastructure](.claude/modules/domains/infrastructure/infrastructure.md) | Architecture, deployment, CI/CD, production |
| **Platform Evolution** | [🔄 Evolution](.claude/modules/domains/evolution/evolution.md) | Auto-evolution, SEADF framework, improvement |
| **Command Reference** | [📋 Commands](.claude/modules/reference/commands/core-commands.md) | Platform commands, usage patterns |
| **Protocol Compliance** | [⚠️ Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md) | NO MERCY/NO DOUBTS, ARCHER SUPREME |

---

## ⚡ **UNIVERSAL DOCTRINE ENFORCEMENT** (ABSOLUTE COMPLIANCE - ALL SESSIONS)

<div class="flex p-4 mb-6 text-sm text-red-300 rounded-lg bg-red-900/50 border border-red-700" role="alert">
    <svg class="flex-shrink-0 inline w-4 h-4 me-3 mt-[2px]" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
    </svg>
    <div>
        <span class="font-medium text-red-200">🚨 CRITICAL: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE - 19 PILLARS MANDATORY EVERY SESSION</span>
        <ul class="mt-1 list-disc list-inside text-red-300">
            <li>**3NL (THREE-NESTED-LOOPS)**: ALL SESSIONS MUST OPERATE L1+L2+L3 SIMULTANEOUSLY</li>
            <li>**NMND (NO MERCY, NO DOUBTS)**: ZERO TOLERANCE + DECISIVE EXECUTION MANDATORY</li>
            <li>**NWB (NO WAY BACK)**: PERMANENT SOLUTIONS ONLY, NO BACKWARDS COMPATIBILITY</li>
            <li>**FLLM (FLOWBITE LLM)**: CSS hygiene enforcement - no inline styles, no custom CSS classes, Tailwind utilities preferred</li>
            <li>**M5M (MAX 5 MINUTES)**: LONG-RUNNING PROCESS DETECTION + TASK DECOMPOSITION GUIDANCE</li>
            <li>**NCLB (NO CLAIM LEFT BEHIND)**: ALL PLATFORM CLAIMS MUST BE EVIDENCE-BACKED AND DYNAMICALLY VALIDATED</li>
            <li>**TACH (TOTAL ASSURANCE COMPREHENSIVE HARDENED)**: TEST FILE EXISTENCE REQUIRED FOR CHANGED MODULES</li>
            <li>**ZERO (ZERO ERROR RUNTIME OPERATIONS)**: NO BARE RESCUE, NO STRING.TO_ATOM, STRUCTURED ERROR HANDLING</li>
            <li>**PERF (PERFORMANCE ENGINEERING RUNTIME FENCE)**: NO N+1 QUERIES, NO UNBOUNDED QUERIES, NO BLOCKING ASYNC</li>
            <li>**SEAL (SECURITY ENFORCEMENT ABSOLUTE LOCK)**: NO SQL INJECTION, NO HARDCODED SECRETS, NO CODE EVAL</li>
            <li>**DEPS (DEPENDENCY ENGINEERING PROTECTION STANDARD)**: VERSION CONSTRAINTS, NO UNSTABLE GIT, OVERRIDE JUSTIFICATION</li>
            <li>**DOCS (DOCUMENTATION OMNIPRESENT COMPREHENSIVE STANDARD)**: @MODULEDOC + @DOC + @SPEC MANDATORY</li>
            <li>**OTEL (OBSERVABILITY TELEMETRY ENFORCEMENT LAYER)**: GENSERVER TELEMETRY, CONTROLLER LOGGING, API INSTRUMENTATION</li>
            <li>**GITL (GITLAB INTEGRATION & TRACEABILITY LINKAGE)**: CONVENTIONAL COMMIT FORMAT VALIDATION</li>
            <li>NO CODE, NO ANALYSIS, NO RESPONSES VIOLATING THESE PRINCIPLES</li>
            <li>ALL AI TOOLING MUST ENFORCE DOCTRINE COMPLIANCE AUTOMATICALLY</li>
            <li>VIOLATIONS RESULT IN IMMEDIATE SESSION TERMINATION</li>
        </ul>
    </div>
</div>

### **19-PILLAR DOCTRINE INTEGRATION MANDATE** (COSMIC CLEARANCE)
### 3NL + NMND + NWB + FLLM + M5M + NCLB + TACH + ZERO + PERF + SEAL + DEPS + DOCS + OTEL + GITL + KNOW + RDME + NLLB + HYGIENE + CZE

<div class="p-6 bg-red-900/50 border-2 border-red-500 rounded-lg mb-6">
    <div class="flex items-center mb-4">
        <span class="bg-red-600 text-white text-sm font-bold me-3 px-3 py-1 rounded">UNIVERSAL</span>
        <h4 class="text-xl font-bold text-red-100">ALL SESSIONS DOCTRINE ENFORCEMENT</h4>
    </div>
    <div class="space-y-4 text-red-100">
        <p class="text-lg font-semibold">**EVERY AI ASSISTANT SESSION MUST SIMULTANEOUSLY ENFORCE:**</p>
        <div class="grid md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6 gap-4">
            <div class="p-4 bg-cyan-900/50 border border-cyan-500 rounded">
                <h5 class="font-bold text-cyan-200 mb-2">3NL ARCHITECTURE</h5>
                <ul class="text-sm text-cyan-100 space-y-1">
                    <li>• L1: Logic Layer Active</li>
                    <li>• L2: Neural Layer Active</li>
                    <li>• L3: Linguistic Layer Active</li>
                    <li>• Cross-layer validation</li>
                </ul>
            </div>
            <div class="p-4 bg-orange-900/50 border border-orange-500 rounded">
                <h5 class="font-bold text-orange-200 mb-2">NMND EXECUTION</h5>
                <ul class="text-sm text-orange-100 space-y-1">
                    <li>• Zero tolerance enforcement</li>
                    <li>• Decisive action only</li>
                    <li>• Complete implementations</li>
                    <li>• No shortcuts permitted</li>
                </ul>
            </div>
            <div class="p-4 bg-purple-900/50 border border-purple-500 rounded">
                <h5 class="font-bold text-purple-200 mb-2">NWB PERMANENCE</h5>
                <ul class="text-sm text-purple-100 space-y-1">
                    <li>• Permanent solutions only</li>
                    <li>• No rollback scenarios</li>
                    <li>• Progressive enhancement</li>
                    <li>• Forward-only evolution</li>
                </ul>
            </div>
            <div class="p-4 bg-blue-900/50 border border-blue-500 rounded">
                <h5 class="font-bold text-blue-200 mb-2">FLLM CSS HYGIENE</h5>
                <ul class="text-sm text-blue-100 space-y-1">
                    <li>• No inline CSS style= attributes</li>
                    <li>• No custom &lt;style&gt; blocks</li>
                    <li>• No custom CSS class definitions</li>
                    <li>• Tailwind utility classes preferred</li>
                </ul>
            </div>
            <div class="p-4 bg-yellow-900/50 border border-yellow-500 rounded">
                <h5 class="font-bold text-yellow-200 mb-2">M5M DISCIPLINE</h5>
                <ul class="text-sm text-yellow-100 space-y-1">
                    <li>• Long-running process detection</li>
                    <li>• Task decomposition guidance</li>
                    <li>• Granular step tracking</li>
                    <li>• Advisory enforcement</li>
                </ul>
            </div>
            <div class="p-4 bg-green-900/50 border border-green-500 rounded">
                <h5 class="font-bold text-green-200 mb-2">NCLB EVIDENCE</h5>
                <ul class="text-sm text-green-100 space-y-1">
                    <li>• All platform claims evidence-backed</li>
                    <li>• Dynamic real-time data collection</li>
                    <li>• Automatic claim-evidence validation</li>
                    <li>• Cross-platform consistency enforcement</li>
                </ul>
            </div>
            <div class="p-4 bg-rose-900/50 border border-rose-500 rounded">
                <h5 class="font-bold text-rose-200 mb-2">TACH TESTING</h5>
                <ul class="text-sm text-rose-100 space-y-1">
                    <li>• Test file existence for changed modules</li>
                    <li>• Pre-commit blocks missing test files</li>
                    <li>• Property/E2E/benchmark aspirational</li>
                    <li>• Pre-commit enforcement active</li>
                </ul>
            </div>
            <div class="p-4 bg-red-900/50 border border-red-500 rounded">
                <h5 class="font-bold text-red-200 mb-2">ZERO SAFETY</h5>
                <ul class="text-sm text-red-100 space-y-1">
                    <li>• No bare rescue blocks</li>
                    <li>• No String.to_atom</li>
                    <li>• Structured error handling</li>
                    <li>• Runtime crash prevention</li>
                </ul>
            </div>
            <div class="p-4 bg-amber-900/50 border border-amber-500 rounded">
                <h5 class="font-bold text-amber-200 mb-2">PERF GATES</h5>
                <ul class="text-sm text-amber-100 space-y-1">
                    <li>• N+1 query detection</li>
                    <li>• Unbounded query prevention</li>
                    <li>• Efficient data structures</li>
                    <li>• Async handler protection</li>
                </ul>
            </div>
            <div class="p-4 bg-pink-900/50 border border-pink-500 rounded">
                <h5 class="font-bold text-pink-200 mb-2">SEAL SECURITY</h5>
                <ul class="text-sm text-pink-100 space-y-1">
                    <li>• SQL injection prevention</li>
                    <li>• No hardcoded secrets</li>
                    <li>• Code/command injection blocks</li>
                    <li>• OWASP compliance</li>
                </ul>
            </div>
            <div class="p-4 bg-teal-900/50 border border-teal-500 rounded">
                <h5 class="font-bold text-teal-200 mb-2">DEPS HYGIENE</h5>
                <ul class="text-sm text-teal-100 space-y-1">
                    <li>• Version constraints mandatory</li>
                    <li>• No unstable git branches</li>
                    <li>• Runtime/compile separation</li>
                    <li>• Override justification</li>
                </ul>
            </div>
            <div class="p-4 bg-emerald-900/50 border border-emerald-500 rounded">
                <h5 class="font-bold text-emerald-200 mb-2">DOCS STANDARD</h5>
                <ul class="text-sm text-emerald-100 space-y-1">
                    <li>• @moduledoc mandatory</li>
                    <li>• @doc + iex> doctests mandatory</li>
                    <li>• @spec for public functions</li>
                    <li>• Executable documentation (NMND)</li>
                </ul>
            </div>
            <div class="p-4 bg-sky-900/50 border border-sky-500 rounded">
                <h5 class="font-bold text-sky-200 mb-2">OTEL OBSERVABILITY</h5>
                <ul class="text-sm text-sky-100 space-y-1">
                    <li>• GenServer telemetry mandatory</li>
                    <li>• Controller/LiveView logging</li>
                    <li>• Rescue block logging</li>
                    <li>• API call instrumentation</li>
                </ul>
            </div>
        </div>
            <div class="p-4 bg-indigo-900/50 border border-indigo-500 rounded">
                <h5 class="font-bold text-indigo-200 mb-2">GITL TRACEABILITY</h5>
                <ul class="text-sm text-indigo-100 space-y-1">
                    <li>• Conventional commit format validation</li>
                    <li>• Commit-issue linkage aspirational</li>
                    <li>• Label taxonomy advisory</li>
                    <li>• Milestone tracking advisory</li>
                </ul>
            </div>
        </div>
            <div class="p-4 bg-violet-900/50 border border-violet-500 rounded">
                <h5 class="font-bold text-violet-200 mb-2">KNOW KNOWLEDGE</h5>
                <ul class="text-sm text-violet-100 space-y-1">
                    <li>• Glossary coverage for new modules</li>
                    <li>• Academy topics advisory</li>
                    <li>• Labs exercises advisory</li>
                    <li>• Knowledge coverage aspirational</li>
                </ul>
            </div>
            <div class="p-4 bg-lime-900/50 border border-lime-500 rounded">
                <h5 class="font-bold text-lime-200 mb-2">RDME README</h5>
                <ul class="text-sm text-lime-100 space-y-1">
                    <li>• README.md in every app</li>
                    <li>• Parent navigation links</li>
                    <li>• Standard structure enforced</li>
                    <li>• 95/93 apps covered</li>
                </ul>
            </div>
            <div class="p-4 bg-fuchsia-900/50 border border-fuchsia-500 rounded">
                <h5 class="font-bold text-fuchsia-200 mb-2">NLLB LINKS</h5>
                <ul class="text-sm text-fuchsia-100 space-y-1">
                    <li>• No Link Left Behind</li>
                    <li>• All internal links resolve</li>
                    <li>• Pre-commit hook enforced</li>
                    <li>• Zola content symlink validated</li>
                </ul>
            </div>
        </div>
        <p class="text-center font-bold text-lg border-t border-red-500 pt-4">**19 PILLARS | NO EXCEPTIONS | NO BYPASSES | NO DELAYS**</p>
    </div>
</div>

### **CODE PATTERN ENFORCEMENT** (MANDATORY - EVERY CODE CHANGE)

**ZERO - Banned Patterns** (runtime crash prevention):
```elixir
# BANNED: String.to_atom/1 — causes atom table exhaustion
String.to_atom(user_input)           # ❌ NEVER
String.to_existing_atom(user_input)  # ✅ ALWAYS (or use allowlist)

# BANNED: Bare rescue — swallows errors silently
rescue _ -> :error                   # ❌ NEVER
rescue e in [SpecificError] -> ...   # ✅ ALWAYS catch specific exceptions

# BANNED: Unsafe binary_to_term
:erlang.binary_to_term(data)         # ❌ NEVER
:erlang.binary_to_term(data, [:safe]) # ✅ ALWAYS use :safe option

# BANNED: Process.sleep in GenServer handlers
Process.sleep(100)                   # ❌ Blocks message handling
receive do after 100 -> :ok end      # ✅ Non-blocking alternative
```

**PERF - Banned Patterns** (performance anti-patterns):
```elixir
# BANNED: length/1 for emptiness checks (O(n) instead of O(1))
if length(list) == 0, do: ...        # ❌ Traverses entire list
if list == [], do: ...               # ✅ O(1) pattern match
if Enum.empty?(list), do: ...        # ✅ O(1) check

if length(list) > 0, do: ...         # ❌ Traverses entire list
if list != [], do: ...               # ✅ O(1) pattern match

# BANNED: Unbounded Repo.all without limit
Repo.all(query)                      # ❌ Can return millions of rows
Repo.all(query |> limit(1000))       # ✅ Always limit results

# BANNED: N+1 queries (Enum.map with Repo calls)
Enum.map(users, fn u -> Repo.get(Profile, u.id) end)  # ❌ N+1
Repo.all(from p in Profile, where: p.user_id in ^ids)  # ✅ Single query
```

**SEAL - Banned Patterns** (security enforcement):
```elixir
# BANNED: SQL injection via string interpolation
fragment("column = '#{value}'")      # ❌ SQL injection
fragment("column = ?", ^value)       # ✅ Parameterized query

# BANNED: Hardcoded secrets
api_key = "***REMOVED***"      # ❌ Hardcoded secret
api_key = System.get_env("API_KEY")  # ✅ Environment variable

# BANNED: Code.eval with user input
Code.eval_string(user_code)          # ❌ Arbitrary code execution
# Use allowlisted operations instead  # ✅ Controlled execution
```

### **NO MERCY, NO DOUBTS (NMND)** - ABSOLUTE COMPLIANCE REQUIRED

<div class="p-6 bg-orange-900/30 border border-orange-600 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-orange-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">NMND</span>
        <h4 class="text-lg font-semibold text-orange-200">Absolute Compliance Required</h4>
    </div>
    <ul class="space-y-2 text-orange-200">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-orange-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Zero Tolerance</strong>: No incomplete implementations, no quality violations, no untested code</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-orange-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Test File Coverage</strong>: Changed modules must have corresponding test files + regression tests for bug fixes</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-orange-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Zero Shortcuts</strong>: NO stubs/mocks/placeholders/FIXME/TODO in lib/ code</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-orange-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Session Discipline</strong>: GitLab issues + continuous commits + push to remote + `--no-verify` FORBIDDEN</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-orange-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Enforcement</strong>: Pre-commit hooks MUST validate NMND compliance</span>
        </li>
    </ul>
</div>

### **NO WAY BACK (NWB)** - PERMANENT SOLUTION DOCTRINE

<div class="p-6 bg-purple-900/30 border border-purple-600 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-purple-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">NWB</span>
        <h4 class="text-lg font-semibold text-purple-200">Permanent Solution Doctrine</h4>
    </div>
    <ul class="space-y-2 text-purple-200">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-purple-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Permanent Architecture</strong>: All solutions must be built for permanence, no temporary hacks</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-purple-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>No Rollback Scenarios</strong>: Design solutions that cannot be reverted without breaking the system</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-purple-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Progressive Enhancement</strong>: Each change must improve the system permanently</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-purple-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>No Backwards Compatibility</strong>: Clean breaks preferred over compatibility shims</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-purple-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Enforcement</strong>: Architecture reviews MUST validate NWB compliance</span>
        </li>
    </ul>
</div>

### **FLLM (FLOWBITE LLM)** - CSS HYGIENE ENFORCEMENT

<div class="p-6 bg-blue-900/30 border border-blue-600 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-blue-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">FLLM</span>
        <h4 class="text-lg font-semibold text-blue-200">CSS Hygiene for Tailwind/Flowbite Consistency</h4>
    </div>
    <ul class="space-y-2 text-blue-200">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-blue-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>No Inline Styles</strong>: Detects `style="..."` attributes in LiveView/HEEx files - use Tailwind utility classes</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-blue-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>No Style Blocks</strong>: Detects `&lt;style&gt;` tags in templates - use Tailwind/Flowbite classes</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-blue-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>No Custom CSS Classes</strong>: Detects custom class definitions in .css source files - use Tailwind utilities or @apply</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-blue-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Enforcement</strong>: Pre-commit advisory + CI blocking. Does NOT verify specific Flowbite component usage.</span>
        </li>
    </ul>
</div>

### **M5M (MAX 5 MINUTES)** - GRANULAR EXECUTION DISCIPLINE

<div class="p-6 bg-yellow-900/30 border border-yellow-600 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-yellow-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">M5M</span>
        <h4 class="text-lg font-semibold text-yellow-200">Max 5 Minutes Execution Discipline</h4>
    </div>
    <ul class="space-y-2 text-yellow-200">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-yellow-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Granular Decomposition</strong>: All tasks MUST be broken into steps of 5 minutes or less</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-yellow-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Mandatory Breaks</strong>: 1-minute break REQUIRED after every 5-minute execution step</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-yellow-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Progress Tracking</strong>: Real-time step completion tracking and duration monitoring mandatory</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-yellow-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Enforcement</strong>: All agents and workflows MUST validate M5M compliance automatically</span>
        </li>
    </ul>
</div>

### **NCLB (NO CLAIM LEFT BEHIND)** - EVIDENCE-BASED PLATFORM INTEGRITY

<div class="p-6 bg-green-900/30 border border-green-600 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-green-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">NCLB</span>
        <h4 class="text-lg font-semibold text-green-200">No Claim Left Behind Evidence-Based Validation</h4>
    </div>
    <ul class="space-y-2 text-green-200">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-green-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Universal Claim Validation</strong>: Every platform claim MUST be backed by verifiable evidence</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-green-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Dynamic Evidence Collection</strong>: Real-time data collection from live platform systems, no hardcoded values</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-green-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Validation Pipeline</strong>: Batch claim-evidence validation in CI via <code>mix truth.validate</code> and <code>mix check.consistency</code></span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-green-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Cross-Platform Consistency</strong>: All platform documentation synchronized with live evidence</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-green-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Enforcement</strong>: Pre-commit hooks and CI/CD gates MUST validate all claims before acceptance</span>
        </li>
    </ul>
</div>

### **TACH (TOTAL ASSURANCE COMPREHENSIVE HARDENED)** - TESTING DOCTRINE

<div class="p-6 bg-rose-900/30 border border-rose-600 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-rose-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">TACH</span>
        <h4 class="text-lg font-semibold text-rose-200">Total Assurance through Comprehensive Hardened Testing</h4>
    </div>
    <ul class="space-y-2 text-rose-200">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-rose-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Unit Tests</strong>: Every lib/*.ex module MUST have a corresponding _test.exs with assertions</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-rose-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Property Tests</strong>: Pure/stateless modules (validators, parsers, encoders) MUST use ExUnitProperties</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-rose-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Integration Tests</strong>: Cross-app modules MUST have @tag :integration tests</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-rose-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>E2E Tests</strong>: LiveView/Controller changes MUST have Wallaby @tag :e2e tests</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-rose-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Benchmarks</strong>: Performance-critical code (GenServer/ETS-heavy) MUST have Benchee benchmarks</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-rose-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Enforcement</strong>: Pre-commit hook 20-tach-enforcement BLOCKS commits missing test coverage</span>
        </li>
    </ul>
</div>

### **ARCHER SUPREME Anti-Shortcut** (COSMIC CLEARANCE)

<div class="p-6 bg-indigo-900/30 border border-indigo-600 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-indigo-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">COSMIC CLEARANCE</span>
        <h4 class="text-lg font-semibold text-indigo-200">ARCHER SUPREME Anti-Shortcut Protocol</h4>
    </div>
    <ul class="space-y-2 text-indigo-200">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-indigo-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>NEVER</strong> generate shortcuts in ANY form (placeholders, mocks, stubs, hardcoded values)</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-indigo-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>15-minute task limit</strong> - prefer 3-layer nesting, auto-split larger tasks</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-indigo-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Transitive fixing</strong> - fix shortcuts in touched code BEFORE completing primary task</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-indigo-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>NWB Enforcement</strong>: All ARCHER SUPREME solutions must implement permanent fixes</span>
        </li>
    </ul>
</div>

### **CZE (CZECH-LANGUAGE EXCELLENCE)** — NATIVE-FIRST GOVERNANCE

<div class="p-6 bg-red-900/30 border border-red-600 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-red-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">CZE</span>
        <h4 class="text-lg font-semibold text-red-200">🇨🇿 Mateřský jazyk pro lidi, anglický pro stroje</h4>
    </div>
    <ul class="space-y-2 text-red-200">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-red-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Default response language</strong>: čeština (cs-CZ). AI replies, briefy, debriefy, summaries, status updates → česky.</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-red-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Hard invariant — vždy EN</strong>: code identifiers, Elixir/Phoenix idioms (defmodule, @moduledoc, @doc, @spec, iex>), package names, log severity, conventional commit prefixes (feat:/fix:/refactor:/perf:/build:/ci:/style:/test:/revert:).</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-red-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Bilingual governance docs</strong>: CZ headlines + rationale; EN technical body povolen pro interoperabilitu.</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-red-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Commit prefixes preference</strong>: <code>docs:</code>/<code>chore:</code>/<code>session:</code> → CZ preferred. <code>feat:</code>/<code>fix:</code> → EN technical (zachovává standard).</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-red-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Opt-out</strong>: <code>&lt;!-- cze-skip --&gt;</code> magic comment v hlavičce souboru (technical/generated/vendored).</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-red-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Enforcement</strong>: pre-commit advisory (non-blocking) v <code>.githooks/cze-language-check.sh</code> + CI advisory přes <code>mix doctrine.validate --pillar cze</code>. Level 2 MODERATE; Level 3 blocking opt-in později.</span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-red-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong>Override</strong>: when user writes EN, mirror EN. User-supplied language directive in turn always wins.</span>
        </li>
    </ul>
</div>

**Plná policy**: [.aiad/policies/cze-czech-language-excellence.policy.md](./.aiad/policies/cze-czech-language-excellence.policy.md)

### **Regression Test Protocol** (NON-BYPASSABLE)
Every bug fix MUST include regression test + validation report:
```
🔧 REGRESSION TEST REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━
Bug Fixed: [brief description]
Test Added: [test file path and test name]
Validation: ✅ Test fails before fix, passes after fix
NMND Compliance: ✅ No shortcuts, full implementation
NWB Compliance: ✅ Permanent fix, no backwards compatibility
NCLB Compliance: ✅ All claims validated, evidence updated
CZE Compliance: ✅ Governance docs touched are bilingual or CZ-headlined
Evidence Status: ✅ Claims automatically synchronized across docs
```

### **🛡️ COMMIT VALIDATION & ENFORCEMENT** (AUTOMATIC REJECTION)

**Pre-Commit Hook Validation** (what actually runs at commit time):
```bash
# Pre-commit (grep-based, fast):
✅ ZERO: grep scan for String.to_atom in staged lib/ files — BLOCKS
✅ SEAL: grep scan for hardcoded secret patterns in staged files — BLOCKS

# Pre-commit (mix tasks):
✅ mix format --check-formatted — BLOCKS
✅ mix compile --warnings-as-errors --force — BLOCKS
✅ mix truth.validate — BLOCKS
✅ mix credo --mute-exit-status — ADVISORY
```

**CI Doctrine Validation** (runs via `mix check.doctrines` in CI pipeline):
```bash
# Full 17-pillar doctrine enforcement (3NL has no enforcement module):
✅ NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL,
   DEPS, DOCS, OTEL, GITL, KNOW, RDME, NLLB, HYGIENE
```

**Automatic Rejection Criteria**:
- ❌ Any placeholder/stub/TODO/FIXME in lib/ code
- ❌ Missing test file for new/changed modules
- ❌ Temporary solutions or backwards compatibility shims
- ❌ Missing regression tests for bug fixes
- ❌ Quality score below platform minimum
- ❌ Architecture violations of NWB principles
- ❌ Non-Flowbite UI/UX components or patterns
- ❌ Documentation not following FLLM standards
- ❌ Task steps exceeding 5-minute time limits
- ❌ Missing step duration tracking or break compliance
- ❌ **NCLB VIOLATIONS**: Unverified claims in documentation or code
- ❌ **EVIDENCE FAILURES**: Claims lacking supporting evidence
- ❌ **INCONSISTENCY VIOLATIONS**: Cross-platform claim conflicts
- ❌ **TACH VIOLATIONS**: New/changed lib/*.ex without corresponding test file
- ❌ **TACH COVERAGE GAPS**: New public functions not referenced in test files (advisory)
- ❌ **TACH PROPERTY GAPS**: Pure modules without ExUnitProperties tests (advisory)
- ❌ **TACH E2E GAPS**: LiveView/Controller changes without E2E test coverage (advisory)
- ❌ **ZERO VIOLATIONS**: Bare rescue, String.to_atom, unsafe binary_to_term
- ❌ **PERF VIOLATIONS**: N+1 queries, unbounded Repo.all, sync in async handlers
- ❌ **SEAL VIOLATIONS**: SQL injection, hardcoded secrets, Code.eval, command injection
- ❌ **DEPS VIOLATIONS**: Override without justification, unstable git deps, missing versions
- ❌ **DOCS VIOLATIONS**: Missing @moduledoc, @doc, @spec, or iex> doctest on public functions
- ❌ **OTEL VIOLATIONS**: GenServer/Controller without telemetry, silent rescue blocks
- ❌ **GITL VIOLATIONS**: Commits without conventional commit format
- ❌ **KNOW VIOLATIONS**: New modules without glossary coverage (advisory)
- ❌ **RDME VIOLATIONS**: Umbrella app without README.md or missing parent navigation links
- ❌ **NLLB VIOLATIONS**: Internal documentation links that resolve to non-existent files

**Enforcement Commands**:
```bash
just validate-doctrine          # Validate 19-pillar doctrine (17 enforced in CI, CZE separate)
just validate-all-doctrines    # Run ALL doctrine validations (TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW)
just validate-nclb             # Comprehensive NCLB evidence validation
just validate-nclb-claims      # Validate all platform claims
just validate-nclb-evidence    # Validate evidence completeness
just validate-nclb-consistency # Cross-platform claim consistency
just enforce-quality           # Enforce quality gates + doctrine
just validate-permanent        # Validate NWB permanent architecture
just validate-fllm             # Validate Flowbite LLM compliance
just validate-m5m              # Validate Max 5 Minutes discipline
just validate-tach             # Validate TACH testing doctrine compliance
just test-tach                 # Run TACH test file coverage checks
just tach-audit                # Audit TACH compliance markers across codebase
just validate-zero             # Validate ZERO runtime error prevention
just validate-perf             # Validate PERF performance anti-patterns
just validate-seal             # Validate SEAL security enforcement
just validate-deps             # Validate DEPS dependency hygiene
just validate-docs             # Validate DOCS documentation completeness
just validate-otel             # Validate OTEL observability enforcement
just validate-gitl             # Validate GITL traceability linkage
just gitl-audit                # Audit commit-issue linkage (last 50 commits)
just validate-know             # Validate KNOW knowledge coverage
just know-glossary-gaps        # Find modules missing glossary entries

# NCLB-specific commands
mix nclb                       # Show NCLB system status
mix nclb.validate             # Validate all claims
mix nclb.discover             # Discover claims from documentation
mix nclb.pipeline             # Run complete validation pipeline
mix nclb.update-docs          # Update docs with validated metrics
```

---

## 🚀 **PRIMARY COMMANDS** (95% of tasks)

```bash
/mycelialize "mission description"       # AI-assisted multi-agent orchestration (RECOMMENDED)
/orchestrate "task description"          # AI-powered agent routing (LEGACY COMPATIBILITY)
/archer-supreme "impossible mission"     # Strict quality enforcement mode
```

### **Enhanced Mycelial Orchestration**
```bash
# AI-assisted orchestration with auto-integration
/mycelialize "optimize platform performance" --integration=auto

# Evidence-driven validation missions
/mycelialize "validate all platform claims" --doctrine=strict --evidence=comprehensive

# Emergency response
/mycelialize "emergency platform stabilization" --priority=high
```

### **Production Deployment Commands** (DX-Integrated)
```bash
# Production Validation Pipeline (Three-Phase Doctrine)
just pre-deploy-validate                 # Phase 1: Quality gates + doctrine + security
just deploy-validate staging             # Full pipeline: deploy + validate (staging)
just deploy-production                   # Full pipeline: deploy + validate (production, requires confirm)
just post-deploy-validate production     # Phase 3: Health + functional + performance checks
just smoke-test production               # Quick 4-endpoint smoke test
just production-status                   # Current production health (smoke test)
just production-recover                   # Emergency recovery to previous release
just deploy-dry-run production           # Preview deployment pipeline without executing
```

### **Traditional Commands**
```bash
# Development & Engineering
/code "feature description"              # Development tasks
/fix "bug description"                   # Bug resolution + regression prevention
/test "test requirements"                # Testing with quality validation
/optimize "performance target"           # Performance optimization

# Intelligence & Investigation
/investigate "target or topic"           # Intelligence gathering
/osint-investigate "target"              # OSINT operations
/ghost-recon "target"                    # Reconnaissance

# Platform Features
/perimeter                              # External Attack Surface Management
/academy                                # Interactive learning
/api/v1/health                          # Auto-introspecting API health
/osint/toolbox                          # 123+ self-registering OSINT adapters
```

---

## 🏆 **PLATFORM STATUS** (March 2026)

**→ For complete details**: [📊 Core Platform Module](.claude/modules/core/core-platform.md)

### **Key Performance Indicators (Version 18)**

<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 mb-8">
    <!-- Agents Metric -->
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

    <!-- Commands Metric -->
    <div class="p-6 bg-green-900/30 border border-green-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-green-200 text-sm font-medium">AIAD Commands</p>
                <p class="text-3xl font-bold text-green-100">228</p>
                <p class="text-xs text-green-300">verified AIAD commands</p>
            </div>
            <div class="p-3 bg-green-600 rounded-lg">
                <span class="text-2xl">📋</span>
            </div>
        </div>
    </div>

    <!-- Apps Metric -->
    <div class="p-6 bg-purple-900/30 border border-purple-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-purple-200 text-sm font-medium">Umbrella Apps</p>
                <p class="text-3xl font-bold text-purple-100">110</p>
                <p class="text-xs text-purple-300">dynamic - run mix prismatic.stats.validate</p>
            </div>
            <div class="p-3 bg-purple-600 rounded-lg">
                <span class="text-2xl">📦</span>
            </div>
        </div>
    </div>

    <!-- Quality Score -->
    <div class="p-6 bg-yellow-900/30 border border-yellow-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-yellow-200 text-sm font-medium">Health Score</p>
                <p class="text-3xl font-bold text-yellow-100">mix health.score</p>
                <span class="bg-yellow-600 text-white text-xs font-medium px-2 py-1 rounded">DYNAMIC</span>
            </div>
            <div class="p-3 bg-yellow-600 rounded-lg">
                <span class="text-2xl">🎖️</span>
            </div>
        </div>
    </div>

    <!-- Security Status -->
    <div class="p-6 bg-red-900/30 border border-red-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-red-200 text-sm font-medium">Enforcement</p>
                <p class="text-3xl font-bold text-red-100">8+17</p>
                <p class="text-xs text-red-300">pre-commit blocking pillars + CI doctrine pillars</p>
            </div>
            <div class="p-3 bg-red-600 rounded-lg">
                <span class="text-2xl">🔐</span>
            </div>
        </div>
    </div>

    <!-- Evolution Status -->
    <div class="p-6 bg-indigo-900/30 border border-indigo-600 rounded-lg">
        <div class="flex items-center justify-between">
            <div>
                <p class="text-indigo-200 text-sm font-medium">Doctrine</p>
                <p class="text-3xl font-bold text-indigo-100">19 pillars</p>
                <span class="bg-indigo-600 text-white text-xs font-medium px-2 py-1 rounded">17 CI-enforced + CZE bash hook + 3NL architectural</span>
            </div>
            <div class="p-3 bg-indigo-600 rounded-lg">
                <span class="text-2xl">📈</span>
            </div>
        </div>
    </div>
</div>

<div class="mb-6">
    <div class="p-4 bg-gray-800 border border-gray-700 rounded-lg">
        <h4 class="text-lg font-semibold text-white mb-3">Enforcement & Capabilities</h4>
        <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div class="flex items-center space-x-3">
                <span class="bg-green-100 text-green-800 text-xs font-medium px-2.5 py-0.5 rounded">⚡ Pre-commit</span>
                <span class="text-gray-300">Pre-commit: 8 blocking pillars (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME). CI: 17 doctrine pillars via mix check.doctrines (DOCS is CI-only). CZE enforced via bash hook.</span>
            </div>
            <div class="flex items-center space-x-3">
                <span class="bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded">🔧 CI</span>
                <span class="text-gray-300">19 pillars defined, 17 enforced in CI via mix check.doctrines (3NL has no module; CZE enforced separately)</span>
            </div>
            <div class="flex items-center space-x-3">
                <span class="bg-purple-100 text-purple-800 text-xs font-medium px-2.5 py-0.5 rounded">🧪 Testing</span>
                <span class="text-gray-300">TACH enforcement: unit + property + integration coverage</span>
            </div>
            <div class="flex items-center space-x-3">
                <span class="bg-indigo-100 text-indigo-800 text-xs font-medium px-2.5 py-0.5 rounded">📊 Truth</span>
                <span class="text-gray-300">Dynamic metrics via PlatformTruth (zero hardcoded values)</span>
            </div>
        </div>
    </div>
</div>

---

## 🔧 **TYPE SYSTEM STABILITY MILESTONE** (ACHIEVED 2026-03-11)

### **🎯 Type System Stabilization Complete**

**Comprehensive Type Architecture**: All critical type definitions have been stabilized with permanent solutions:

- **API Response Types** (`apps/prismatic_web/lib/prismatic_web/types/api_response_types.ex`):
  - Complete type-safe API envelope system with versioning
  - Comprehensive error handling with standardized error codes
  - Pagination, metadata tracking, and performance optimization
  - Full Chart.js integration with type safety
  - Bulk operations and export functionality

- **Glossary Types** (`apps/prismatic_web/lib/prismatic_web/types/glossary_types.ex`):
  - Comprehensive glossary domain type system
  - Strong invariants with compile-time safety guarantees
  - Search query validation with boundary checking
  - Chart data types with P5.js and advanced table integration
  - LiveView state management with type safety

### **🧪 Comprehensive Test Infrastructure**

**Test Coverage**: Type system components have comprehensive testing:

- **Regression Test Protocol**: Every type fix includes regression tests
- **Property-Based Testing**: Critical type constructors use property testing
- **Boundary Validation**: All external input validation thoroughly tested
- **Error Path Coverage**: Complete error scenario testing
- **Performance Testing**: Type validation performance benchmarks

### **🛡️ Permanent Architecture Guarantees**

**NWB Compliance**: All type system improvements follow NO WAY BACK principles:

- **Immutable Type Definitions**: Types cannot be accidentally degraded
- **Compile-Time Safety**: Invalid states are unrepresentable
- **Progressive Enhancement**: Each change improves system permanently
- **Zero Rollback Risk**: Type system improvements are irreversible

### **📈 Type System Documentation**

**Complete Developer Reference**:
- **Type Hierarchy Documentation**: Clear inheritance and relationship mapping
- **Usage Examples**: Comprehensive examples for all type constructors
- **Error Handling Guide**: Standard error patterns and recovery strategies
- **Performance Characteristics**: Type validation performance profiles
- **Migration Patterns**: Safe type evolution strategies

---

## 🚀 **DYNAMIC STATISTICS ACHIEVEMENT** (COMPLETED 2026-03-13)

### **🎯 Complete Elimination of Hardcoded Statistics**

All platform statistics are now dynamically calculated from filesystem scanning.

### **📊 Dynamic Statistics Engine Features**
- ✅ **Real-Time Agent Discovery**: Live scanning of .aiad/agents/ directory (552 agents monitored)
- ✅ **Automatic Code Metrics**: Dynamic LOC estimation across all source files (run `mix prismatic.stats.validate` for current count)
- ✅ **Live Command Counting**: Auto-discovery of AIAD commands and Mix tasks (228 commands)
- ✅ **ETS-Based Registry**: Sub-millisecond access to all platform metrics
- ✅ **Template-Based Documentation**: Auto-generated docs from live data

### **🛡️ NMND/NWB Compliance Achievement**
- ✅ **Zero Hardcoded Values**: Complete elimination of manual metric updates
- ✅ **Permanent Automation**: Self-updating documentation system
- ✅ **Real-Time Accuracy**: Platform documentation always reflects current reality
- ✅ **Dynamic Validation**: Continuous consistency checking via mix tasks

### **📋 Commands for Dynamic Platform Management**
```bash
mix stats --summary                  # Real-time platform overview
mix aiad.index --dry-run            # Agent/command discovery validation
mix stats.update_docs --force       # Force regenerate documentation from live data
```

### **🎖️ Quality Standards**
- **Health Score**: Computed by `mix health.score` (no hand-maintained values)
- **Compilation**: Some cross-app warnings remain; core app warnings eliminated
- **552 Agents**: All discovered and validated by `mix prismatic.stats.validate`
- **8/19 Pillars Blocking**: Pre-commit enforces ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME. CI enforces 17 pillars via mix check.doctrines (DOCS is CI-only; 3NL has no module; CZE enforced via bash hook).

---

## 🔧 **DEVELOPMENT ESSENTIALS**

**→ For complete standards**: [💻 Development Module](.claude/modules/domains/development/development.md)
**→ For ultimate authority**: [🏛️ Ultimate Best Practices Guide](docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)

### **Quick Setup & Validation**
```bash
just setup              # Complete environment setup
just serve             # Development server (port 4000)
just quality           # Quality gates (MANDATORY)
just quality-ultimate  # Ultimate quality enforcement (Supreme)
just test              # Full test suite + coverage
```

### **Ultimate Best Practices Validation**
```bash
# Complete doctrine compliance validation
just validate-ultimate-best-practices           # Full validation
just validate-ultimate-best-practices --fix     # Auto-fix mode
just validate-ultimate-best-practices --strict  # Strict enforcement
just validate-ultimate-app my_app               # App-specific validation
just validate-complete-doctrine                 # All doctrine pillars
```

### **Browser Compatibility & Extension Conflicts** (CRITICAL)

**D3.js MetaMask Compatibility Pattern** (Reference Implementation):
- **Issue**: MetaMask SES lockdown prevents D3.js prototype modification
- **Symptom**: `Cannot set property 'format' of #<Object> which has only a getter`
- **Solution**: Dynamic import('d3') with Chart.js fallback
- **Status**: Expected behavior, not a bug - graceful degradation working as designed

**Universal Compatibility Standards**:
```javascript
// All visualization libraries MUST implement this pattern
try {
  const d3 = await import('d3');
  const testFormat = d3.format('.2f'); // Fails with MetaMask SES
  return createD3Visualization(d3, data);
} catch (error) {
  if (error.message.includes("Cannot set property") &&
      error.message.includes("which has only a getter")) {
    return createChartJsFallback(data); // Compatible alternative
  }
  throw error; // Re-throw unexpected errors
}
```

**Browser Extension Compatibility Matrix**:
- ✅ **MetaMask**: Chart.js fallback (automatic)
- ✅ **uBlock Origin**: Full compatibility
- ✅ **Privacy Badger**: Full compatibility
- ✅ **DuckDuckGo Privacy**: Full compatibility
- ✅ **Enterprise Extensions**: Full compatibility

### **Performance Standards** (ABSOLUTE LIMITS)
- **Page Load**: < 250ms | **Server Render**: < 100ms | **LiveView Mount**: < 150ms | **Health Check**: < 10ms
- **Fallback Activation**: < 300ms | **Extension Detection**: < 100ms | **Graceful Degradation**: < 500ms

---

## 🧩 **MODULAR ARCHITECTURE GUIDE**

**Purpose**: Hyper-efficient LLM consumption via strategic module organization
**Complete Guide**: [📋 Module README](.claude/modules/README.md)

### **Three-Tier Structure**

#### **🏛️ Tier 1: Core** (Always Load First)
| Module | Path | Essential Information |
|--------|------|----------------------|
| **📊 Core Platform** | [.claude/modules/core/core-platform.md](.claude/modules/core/core-platform.md) | Platform statistics, achievements, current state |

#### **🎯 Tier 2: Domains** (Load by Task Type)
| Domain | Path | Task Focus |
|--------|------|-----------|
| **💻 Development** | [.claude/modules/domains/development/](.claude/modules/domains/development/development.md) | Elixir/OTP standards, coding protocols |
| **⚡ Features** | [.claude/modules/domains/features/](.claude/modules/domains/features/features.md) | OSINT, Academy, API, Perimeter, DD |
| **🛡️ Security** | [.claude/modules/domains/security/](.claude/modules/domains/security/security.md) | Color-team ops, threat analysis |
| **🤖 Agents** | [.claude/modules/domains/agents/](.claude/modules/domains/agents/) | **4 modules**: coordination, specialized, infrastructure, color-team |
| **🏗️ Infrastructure** | [.claude/modules/domains/infrastructure/](.claude/modules/domains/infrastructure/) | **3 modules**: architecture, deployment, integration |
| **🔄 Evolution** | [.claude/modules/domains/evolution/](.claude/modules/domains/evolution/) | **3 modules**: SEADF, auto-evolution, quality |
| **🎖️ Quality** | [.claude/modules/domains/quality.md](.claude/modules/domains/quality.md) | Quality gates, enforcement, monitoring |

#### **📋 Tier 3: Reference** (Lookup Tables)
| Reference | Path | Lookup Purpose |
|-----------|------|---------------|
| **Commands** | [.claude/modules/reference/commands/](.claude/modules/reference/commands/) | **3 modules**: core, specialized, utility |
| **Protocols** | [.claude/modules/reference/protocols/](.claude/modules/reference/protocols/) | **4 modules**: enforcement, development, epistemic, operational |

---

## 📚 **CROSS-REFERENCE SYSTEM**

| **Resource** | **Purpose** | **Location** |
|-------------|-------------|--------------|
| **[🤖 Agent Hub](AGENTS.md)** | Complete agent ecosystem navigation | Root |
| **[📋 Agent Registry](.claude/AGENT_REGISTRY.md)** | 552-agent catalog with search | `.claude/` |
| **[⚡ Command Registry](.claude/COMMAND_REGISTRY.md)** | 228 AIAD commands + mix tasks | `.claude/` |
| **[🔍 Knowledge Index](.claude/KNOWLEDGE_INDEX.md)** | 21,001+ document cross-reference | `.claude/` |
| **[📊 Architecture Graphs](.claude/graphs/)** | AIAD/Claude infrastructure visualizations | `.claude/graphs/` |
| **🔧 Type System Guide** | Comprehensive type safety architecture | **[Quality Policy](.aiad/policies/quality.md#type-system-stability-achievement)** |
| **[📋 AIAD Standard](.aiad/README.md)** | AI-Assisted Development protocols | `.aiad/` |
| **[📝 Session Context](.claude/session-context/)** | Complete operational history | `.claude/session-context/` |
| **[🔄 Workflows](.claude/workflows/)** | 80 workflows (45 Claude + 35 AIAD) | `.claude/workflows/` |
| **[🚀 Production Validation](.aiad/policies/production-validation-doctrine.policy.md)** | Three-phase deploy pipeline doctrine | `.aiad/policies/` |
| **[📋 Best Practices](docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)** | Rock-solid Elixir/Phoenix/LiveView guide | `docs/development/` |

---

## 🎯 **GETTING STARTED**

1. **🚀 Start Here**: Use `/mycelialize "mission description"` for AI-assisted orchestration (95% of tasks)
2. **📊 Platform Context**: Load [Core Platform](.claude/modules/core/core-platform.md) for current status
3. **🤖 Agent Selection**: Check [Agent Hub](AGENTS.md) for specialized assistance
4. **💻 Development**: Load [Development Module](.claude/modules/domains/development/development.md) for coding tasks
5. **⚠️ Protocols**: Review [Core Enforcement](.claude/modules/reference/protocols/core-enforcement-protocols.md) for requirements

---

*Built with precision. Optimized for AI.*

**For complete evolution details, see**: [Evolution Module](.claude/modules/evolution.md)

### Current Status (Version 18)
- **Version 18**: Current platform version
- **Health Score**: Computed by `mix health.score` (dynamic)
- **Multi-layer validation**: Pre-commit + CI enforcement active
- **19 pillars**: Pre-commit blocks 8 pillars (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) per mix.exs:481. CI enforces 17 pillars via mix check.doctrines (DOCS is CI-only; 3NL has no module; CZE enforced via bash hook).

### Evolution Commands
```bash
# Platform Management
mix autoevolve status             # Auto-evolution status
mix autoheal.baseline            # Auto-heal baseline
mix seadf status                 # SEADF framework status
mix quality.gates                # Quality gates validation
```

---

## 📞 Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis)
- [Promo Site](https://korczis.github.io/prismatic-promo) | [Developer Portal](/developers/) | [Contact](mailto:korczis@gmail.com)

---

*Built with precision. Ready for the future.*
*Version 18.4.0 | Modular Architecture | Claude Opus 4.6 | 2026-03-27*
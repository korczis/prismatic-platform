# Command Orchestration Runtime Protocol

**Status**: STABLE — canonical contract for AIAD multi-agent slash commands
**Authority**: Prismatic Platform doctrine (binds all eligible commands in `.aiad/commands/*.cmd.md` and `.claude/commands/*.md`)
**Validator**: `mix aiad.commands.validate_orchestration`
**Pre-commit gate**: `.githooks/pre-commit.d/45-orchestration-fanout-check`
**Reference test**: `apps/prismatic/test/mix/tasks/aiad/commands/validate_orchestration_test.exs`

---

## 🇨🇿 Manažerské shrnutí — proč tento protokol existuje

AIAD slash-příkazy jako `/auto`, `/orchestrate`, `/archer-supreme`, `/auto-pro`, `/auto-ultimate`, `/archer-supreme-dx`, `/orchestrate-enhanced` byly navrženy tak, aby **automaticky vybíraly nejvhodnější agenty z registru** (`.aiad/agents/registry.jsonl`, 318 agentů) a **paralelně je spouštěly** v jediné asistentské zprávě prostřednictvím Task/Agent nástroje. Tato schopnost regredovala: prompt tělo příkazů popisovalo orchestraci architektonicky (fáze, hierarchie velení), ale neobsahovalo **vykonatelný kontrakt**, který by Claude Code přinutil skutečně vyfanout volat paralelní subagenty.

Důsledkem bylo, že příkazy běžely sériově — každá investigace zabrala 5–10× déle, paralelizace agentů se ztratila a `Task` v `allowed-tools` zůstal mrtvým deklaratorním polem.

Tento protokol regresi neutralizuje: definuje **MANDATORY FIRST ACTION**, který musí být fyzicky vepsán do prompt těla každého kvalifikovaného příkazu, a doplňuje ho strojově ověřitelným YAML blokem `orchestration:` + neviditelnými HTML markery (`<!-- ORCHESTRATION_FANOUT:BEGIN -->`), na které se napojuje validator i pre-commit hook.

**Zásada CZE pilíře**: české vysvětlující odstavce, anglický technický kanón. Tento dokument je **strojový kontrakt** — bash/Elixir parsery validátoru spoléhají na anglické markery, takže technické bloky a YAML klíče nikdy nepřekládejte.

---

## 1. Mandate

Every command file matching the **eligibility criteria** below MUST contain the **fanout directive block** in its prompt body. Compliance is enforced at three layers:

1. **`mix aiad.commands.validate_orchestration`** — exits non-zero on violation, prints unified diff for `--apply`.
2. **`.githooks/pre-commit.d/45-orchestration-fanout-check`** — blocks commits that touch a command file without the directive.
3. **CI alias** `mix check.doctrines` (planned) — gates merges on the same validator.

`--no-verify` and `SKIP_PRECOMMIT_LAYER2=1` bypass the local hook only with a written justification in the commit body. CI cannot be bypassed.

## 2. Eligibility criteria

A command file is **eligible** (and therefore subject to this protocol) when ANY of the following are true:

| Indicator | Where to look | Example |
|-----------|---------------|---------|
| Single agent binding | YAML/inline `agent:` field | `agent: "unified-orchestrator"` |
| Multi-agent list | `agents:`, `primary_agents:`, `supporting_agents:`, `specialist_agents:` | `agents: [strategic-command, tactical-command]` |
| Coordination metadata | `coordination:`, existing `orchestration:` | any value |
| Task tool declared | `allowed-tools:` contains `Task` (case-insensitive) | `allowed-tools: "Task, Read, Bash"` |
| Orchestration-class category | `category:` ∈ {`orchestration`, `automation`, `crisis`, `crisis-management`, `development`, `quality`, `testing`, `deploy`, `investigate`, `fix`, `code`, `evolution`, `emergency`} | `category: "orchestration"` |

Files matching **at least one** indicator MUST embed the directive block. Files matching **none** are exempt (e.g., pure documentation commands like `/help`).

## 3. Mandatory directive block (canonical form)

```markdown
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: <MIN>
  max_agents: <MAX>
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION**:

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` are launched when `Task`/`Agent` is available.

**Selection algorithm** (per `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between `min_agents` and `max_agents` top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

<!-- ORCHESTRATION_FANOUT:END -->
```

The block:
- Has **deterministic markers** `<!-- ORCHESTRATION_FANOUT:BEGIN -->` and `<!-- ORCHESTRATION_FANOUT:END -->` — used by the validator and patcher.
- Is **idempotent**: running the auto-patcher twice does not duplicate the block.
- Is **insertion point**: immediately after the YAML frontmatter closing `---` (or, if no frontmatter, before the first `# ` heading).
- Is **inviolable** below the markers: removing or weakening the block re-triggers the validator.

## 4. Selection algorithm (formal)

```
INPUTS:
  mission_text       — user-supplied $1
  registry           — .aiad/agents/registry.jsonl (318 agents)
  command_metadata   — {agent?, agents?, primary_agents?, …, category?}
  command_min_max    — {min_agents, max_agents} from orchestration block

ALGORITHM:
  1. classified = classify(mission_text, command_metadata.category)
       → {domain, complexity ∈ {trivial,standard,hard,impossible}, risk}

  2. candidates = registry.filter(agent ⇒
       agent.tools ⊇ {Read} ∧ agent.priority ≤ "P3"
       ∧ NOT agent.deprecated)

  3. scored = candidates.map(agent ⇒
       score = 0
       score += 50 if agent.id ∈ command_metadata.{agent, agents, primary_agents}
       score += 30 * jaccard(agent.capabilities, classified.required_capabilities)
       score += 20 if agent.domain == classified.domain
       score += {P1:15, P2:10, P3:5, P4:0}[agent.priority]
       score += 10 if Task ∈ agent.tools
       score += 8  if agent.role == "coordinator" ∧ classified.complexity ≥ "hard"
       score += 8  if agent.role == "verifier"    ∧ command_metadata.category ∈ {quality,testing,deploy}
       score += min(5, agent.success_rate * 5) if agent.success_rate is defined
       agent.score = score)

  4. ranked = scored.sort_desc_by(score)

  5. selected = take(ranked, command_min_max.max_agents)
       .filter(agent ⇒ |selected| < command_min_max.max_agents
                       ∨ has_disjoint_file_scope(agent, selected))
       .ensure_min(command_min_max.min_agents)  // fail mission if impossible

  6. plan = group_by_track(selected)            // 2-4 tracks for parallel fanout
       .each_track(track ⇒ track.size ≥ 1 ∧ track.size ≤ 3)

  7. emit_parallel_task_invocations(plan)        // SINGLE assistant message
```

## 5. Default min/max per command

| Command | min_agents | max_agents | Rationale |
|---------|-----------:|-----------:|-----------|
| `/orchestrate` | 4 | 8 | strategic-tactical fanout |
| `/orchestrate-enhanced` | 4 | 8 | enhanced sequential coordinator + parallel verifiers |
| `/archer-supreme` | 6 | 12 | impossible-mission scope, 168h velocity learning |
| `/archer-supreme-dx` | 5 | 10 | DX-wide fanout |
| `/auto` | 4 | 8 | autonomous evolution typical scope |
| `/auto-pro` | 4 | 8 | swarm + genetic + multi-agent |
| `/auto-ultimate` | 4 | 8 | ML/AXON/EXLA + MENDEL fanout |
| `/autoevolve` | 4 | 8 | evolution coordinator + verifiers |
| `/autoheal` | 3 | 6 | targeted heal squads |
| `/code` | 3 | 6 | code team |
| `/fix` | 3 | 6 | root-cause + fix + verify + regression |
| `/test` | 3 | 6 | test team |
| `/investigate` | 4 | 8 | OSINT+arch+code+verify multi-front |
| `/deploy` | 3 | 6 | pre-flight + deploy + verify + post |
| `/emergency` | 5 | 10 | crisis fanout |
| `/evolve` | 4 | 8 | mycelial+pattern+propagation |
| `/evolve-mycelialize` | 4 | 8 | Lean4+Prolog dual-track |
| `/quality-enforce` | 3 | 6 | QDP enforcement squads |
| `/seadf` | 4 | 8 | self-evolving framework |
| `/mcp` | 3 | 6 | MCP service operations |
| `/agents` | 2 | 4 | agent discovery (light) |
| **default for any other eligible command** | **3** | **6** | conservative fanout |

## 6. Parallel fanout rules

1. **One message, many tools**: All selected agents are launched as multiple `Task`/`Agent` tool calls inside a **single assistant turn**. Sequential messages cannot satisfy `parallel: true`.
2. **Disjoint file scopes**: When two candidate agents would write to overlapping files, the lower-scoring agent is dropped. The validator does not enforce this at parse time, but the runtime contract requires the assistant to do so.
3. **Verifier last**: If a verifier agent is selected, schedule it logically after worker agents (still within a single assistant message — the verifier reads the worker outputs from the synthesis step, but is launched in parallel for read-only investigation).
4. **Min not met → fail fast**: If fewer than `min_agents` candidates clear the score threshold, the assistant MUST abort with `ORCHESTRATION_MIN_NOT_MET` and surface the registry/health diagnostics.
5. **Budget cap**: `max_agents` is hard. Even when more candidates are eligible, only the top-`max_agents` are launched.
6. **Health-aware**: Before fanout, run `mix run -e 'IO.puts Prismatic.OrchestrationHealth.summary_line()'`; refuse to start full fanout when status is `[HIGH_ERROR_RATE]` unless `--force` is supplied.

## 7. Failure handling

| Condition | Required behaviour |
|-----------|-------------------|
| Registry missing or unreadable | Abort with `ORCHESTRATION_REGISTRY_UNAVAILABLE`. |
| `Task`/`Agent` tool not in allowed-tools | Patch the command's `allowed-tools` (validator auto-fix) and re-run. |
| `min_agents` cannot be met | Abort with `ORCHESTRATION_MIN_NOT_MET`. Do NOT silently fall back to serial execution. |
| Agent invocation fails inside Task call | Continue with surviving agents IF `|surviving| ≥ min_agents`. Otherwise abort. |
| Quality gate post-fanout fails | Surface the failing pillar; do not commit. |

## 8. Quality gates integration

After synthesis, the assistant MUST run (and the runtime MAY enforce):

- `mix compile --warnings-as-errors`
- `mix credo --strict` on touched files (advisory below blocking threshold)
- ZERO/SEAL doctrine grep scans on touched files
- `mix test` on impacted apps (TACH pillar)

A command is not considered complete until these gates pass.

## 9. Telemetry and reporting

The runtime SHOULD emit (when `Prismatic.Telemetry.event/3` is wired in):

```elixir
:telemetry.execute(
  [:aiad, :orchestration, :fanout],
  %{agent_count: length(selected), duration_ms: t},
  %{command: "/auto", min: 4, max: 8, mission_class: classified}
)
```

Per-mission summaries SHOULD include: `command`, `min_agents`, `max_agents`, `agents_launched`, `agents_succeeded`, `agents_failed`, `synthesis_time_ms`, `quality_gate_results`.

## 10. Regression tests

`apps/prismatic/test/mix/tasks/aiad/commands/validate_orchestration_test.exs` covers:

- **Parser unit tests**: extracts `agent`, `agents`, `allowed-tools`, `category` correctly from both `.cmd.md` (inline YAML) and `.md` (frontmatter) variants.
- **Eligibility tests**: positive (commands matching each indicator), negative (pure-doc commands).
- **Detection tests**: `has_fanout_block?/1` recognises the canonical markers, rejects substring matches that lack the closing marker.
- **Golden tests**: `/orchestrate`, `/auto`, `/archer-supreme` after running the patcher contain the directive with correct min/max defaults.
- **Divergence tests**: synthetic `.aiad/commands/foo.cmd.md` and `.claude/commands/foo.md` with different content trigger `DIVERGENCE` violation when neither is a symlink.
- **Empty-file detection**: zero-byte or `< 200 bytes` command files trigger `EMPTY_OR_STUB`.
- **Apply-mode idempotency**: running `--apply` twice produces no diff on the second run.
- **Serial-fallback test**: a command body containing `--serial` with a one-line reason passes; without a reason it fails.

## 11. Change management

Updating this protocol requires:
1. Editing this file with full rationale.
2. Bumping `min_agents`/`max_agents` defaults in `Mix.Tasks.Aiad.Commands.ValidateOrchestration.@command_defaults`.
3. Re-running `mix aiad.commands.validate_orchestration --apply`.
4. Verifying `mix test apps/prismatic/test/mix/tasks/aiad/commands/`.
5. Refreshing `.claude/COMMAND_REGISTRY.md` if commands are added/removed.

---

**Version**: 1.0.0 (initial canonicalisation, fanout regression remediation)
**Effective**: 2026-05-07
**Owner**: AIAD ecosystem maintainers

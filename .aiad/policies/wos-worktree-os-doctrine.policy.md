---
name: WOS — Worktree Operating System Doctrine
pillar: WOS (extends TEAM + GITL + HYGIENE + SEAL)
authority: P1 (BLOCKING for non-trivial code commits in main root)
scope: All non-trivial commits, all parallel sessions, all AI agent operations
created: 2026-05-09
last_updated: 2026-05-09
related_pillars: [TEAM, GITL, HYGIENE, SEAL, NMND]
related_policies:
  - team-no-bypass-doctrine.policy.md
  - gitl-traceability-doctrine.policy.md
enforcement:
  - pre-commit: .githooks/pre-commit.d/53-worktree-root-guard (BLOCKING for code-in-root with claimed-path overlap)
  - pre-commit: .githooks/pre-commit.d/54-worktree-claimed-paths (BLOCKING for cross-worktree overlap)
  - commit-msg: .githooks/commit-msg.d/20-worktree-tag-suggest (advisory)
  - post-checkout: .githooks/post-checkout-wt-warn (advisory)
  - audit-log: .trinity-hooks.log + .claude/worktrees/events.jsonl
  - command-surface: just wt-* (17 recipes)
  - test-suite: scripts/test/wt/run.sh (70+ assertions)
---

# WOS — Worktree Operating System Doctrine

> 🇨🇿 **Manažerské shrnutí**: Pillar WOS kodifikuje, že paralelní práce
> na platformě Prismatic — ať již ji provádí AI agent (Claude, Codex,
> ChatGPT), automatizace (autoheal, CI), nebo člověk — musí běžet ve
> své vlastní izolované pracovní kopii (`git worktree`). Sdílená MAIN
> repo working copy je vyhrazena pro read-only audit, release
> orchestraci a explicitní emergency hotfixy.
>
> **Důvod**: platforma roste rychle (92 umbrella aplikací, 552 agentů,
> ~15k zdrojových souborů) a paralelizace AI session je standardní
> pracovní pattern. Bez worktree izolace se stává, že dvě paralelní
> session editují stejný soubor a jedna druhou tiše přepíše. Konflikt
> se objeví až při merge nebo CI selhání — stovky řádků práce mohou
> zmizet beze stopy.
>
> **Net effect**: každá session má vlastní filesystem, vlastní větev,
> vlastní build cache, vlastní port pro Phoenix endpoint, vlastní
> deklarovaný scope (claimed_paths) a vlastní auditní stopu (events.jsonl).
> Doctor a pre-commit hooky aktivně detekují překryvy a blokují commit
> kódu v root když překrývá s aktivním worktree session.

## Proclaimed Claim

> Žádná netriviální práce nesmí běžet v sdílené root working copy.
> Každá Claude/Codex/ChatGPT/human/autoheal session má vlastní
> worktree, vlastní branch, vlastní metadata, izolované build/runtime
> artefakty, deklarovaný file scope, bezpečný merge protokol a cleanup
> bez rizika ztráty práce.

## Definition: Trivial vs. Non-Trivial

**Trivial (root allowed)**:
- Pouze úpravy `.md` / `.txt` souborů v `docs/`, `.claude/`, `.aiad/`, `README.md`, `CHANGELOG.md`
- Read-only audit (`git log`, `git status`, `mix help`, prohlížení)
- Release orchestration: tagging, version bumps, release notes (kontextu agent `release`)

**Non-Trivial (worktree REQUIRED)**:
- Jakýkoliv kód: `.ex`, `.exs`, `.heex`, `.ts`, `.js`, `.json` (kromě docs/), shell skripty
- Schemas, migrations, configs
- Tests
- > 5 souborů
- Refactor, feature, bug fix
- Autoheal/autoevolve missions

## Banned Patterns

```bash
# ❌ FORBIDDEN: kód commit v root když existují aktivní worktrees s overlap
cd /Users/x/dev/prismatic-platform
vim apps/prismatic_web/lib/prismatic_web/router.ex
git commit -am "fix"  # → BLOCKED by 53-worktree-root-guard

# ❌ FORBIDDEN: cross-worktree overlap bez koordinace
( cd ../wt-A && git commit -am "edit X.ex" )
( cd ../wt-B && git commit -am "edit X.ex" )  # → BLOCKED by 54-worktree-claimed-paths

# ❌ FORBIDDEN: --no-verify bypass (pillar TEAM)
git commit --no-verify  # → BLOCKED by pre-commit-bypass-guard

# ❌ FORBIDDEN: bypass via alternate env vars (pillar TEAM)
SKIP_PRE_COMMIT=1 git commit  # → BLOCKED
NO_VERIFY=1 git commit         # → BLOCKED
```

## Required Patterns

```bash
# ✅ REQUIRED: vytvoř worktree před netriviální prací
just wt-new claude api-shield-fix
cd ../prismatic-worktrees/claude-api-shield-fix-*

# ✅ REQUIRED: aktivuj izolovaný env
source scripts/worktree-env.sh

# ✅ REQUIRED: deklaruj scope
just wt-claim apps/prismatic_api/lib/prismatic_api/security/

# ✅ REQUIRED: pre-commit doctor
just wt-doctor

# ✅ REQUIRED: pre-merge quality gate
just wt-test standard

# ✅ REQUIRED: merge skrz dispatcher
just wt-merge $(just wt-current) main
```

## Emergency Override

Pouze pro dokumentované narrow cases:

```bash
PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1 \
  git commit -m "fix(prod): critical hotfix [TEAM:NARROW_CASE] worktree-root-emergency"
```

Audit zápis v `.trinity-hooks.log`:
```
[2026-05-09T10:30:00Z] WT-ROOT-GUARD EMERGENCY-OVERRIDE root_commit active_worktrees=2 staged_count=3
```

Po incidentu **POVINNÝ post-mortem report** v `docs/incidents/<date>-<title>.md`.

## Enforcement Layers

### 1. Pre-commit (BLOCKING)

- `53-worktree-root-guard` — blokuje kód commit v MAIN root pokud existují aktivní worktrees s overlapem
- `54-worktree-claimed-paths` — blokuje cross-worktree overlap

### 2. Commit-msg (advisory)

- `20-worktree-tag-suggest` — připomene přidat `[wt:<id>]` tag

### 3. Post-checkout (advisory)

- `post-checkout-wt-warn` — varuje když user checkne wt/* branch v MAIN root

### 4. Doctor + acceptance

- `just wt-doctor` — full health check (overlap, drift, stale, errors)
- `just wt-test-suite` — bash unit + integration tests

## Acceptance Criteria

```bash
# Tyto příkazy MUSÍ projít na čisté instalaci:
just wt-new claude worktree-demo
just wt-current
just wt-claim apps/prismatic_web
just wt-status
just wt-doctor
just wt-env
just wt-test fast
just wt-clean --dry-run

# Pillar TEAM compliance:
# - Žádný --no-verify v commit historii
# - Všechny [TEAM:NARROW_CASE] tagy mají enumerated reason
# - Audit log .trinity-hooks.log obsahuje WT-ROOT-GUARD entries
```

## Test Coverage

`scripts/test/wt/run.sh` — bash unit + integration:

- Slug validation: 12 cases (valid + invalid edge cases)
- Agent enum validation: 6 cases
- ID / branch / path generation: deterministic format checks
- High-risk path detection: 7 paths (mix.exs, config/, .claude/, router.ex, …)
- Deterministic port hash: stability + range
- Timestamp + ISO8601 format
- E2E: wt new, list, current, env, claim, overlap, doctor, event log, status, clean dirty protection, repair-metadata, archive flow
- Metadata schema: 18 required keys

70+ assertions, 100% pass rate na macOS 25.2.0 + git 2.54.0 + jq + just 1.50.0.

## Related Doctrines

- **TEAM** (No Bypass Doctrine) — žádné obejití quality gates; emergency override = audit
- **GITL** (Traceability) — každá worktree operace zapíše JSONL event
- **HYGIENE** (Repository Hygiene) — metadata + build cache izolované, gitignored
- **SEAL** (Security) — fail-fast, žádné `eval`, žádné neauditované exec calls
- **NMND** (No Mercy, No Doubts) — žádné placeholder implementace v scripts/wt/

## Implementation

- `scripts/wt/wt` — dispatcher (45 LOC)
- `scripts/wt/lib.sh` — shared library (~430 LOC)
- `scripts/wt/operations.sh` — 17 wt_* operation impls (~720 LOC)
- `scripts/worktree-env.sh` — sourcable shell env activator (~70 LOC)
- `.githooks/pre-commit.d/53-worktree-root-guard` (~150 LOC)
- `.githooks/pre-commit.d/54-worktree-claimed-paths` (~150 LOC)
- `.githooks/commit-msg.d/20-worktree-tag-suggest` (~50 LOC)
- `.githooks/post-checkout-wt-warn` (~40 LOC)
- `justfile` — 18 wt-* recipes (worktree group)
- `scripts/test/wt/{run,test_unit,test_integration}.sh` — 70+ test assertions
- `docs/development/git-worktree-operating-system.md` — full user guide

## Rollback Plan

Pokud worktree OS způsobí breakage:

1. **Disable hooks** — odstraň `.githooks/pre-commit.d/48-*` a `49-*`:
   ```bash
   chmod -x .githooks/pre-commit.d/53-worktree-root-guard
   chmod -x .githooks/pre-commit.d/54-worktree-claimed-paths
   ```
2. **Vyčisti running worktrees** — `git worktree list`, manuálně `git worktree remove`
3. **Smaž metadata** — `rm -rf .claude/worktrees/active/*` (archive zachovat pro audit)
4. **Revertuj commit** — `git revert <sha-of-this-commit>`

Žádný zachycený stav (metadata, events) **NENÍ** kritická závislost pro zbytek platformy. Čisté odstranění je bezpečné.

---

**Verze**: 1.0.0
**Validation**: `scripts/test/wt/run.sh` PASS (70/70 + 25 unit checks)
**Owner agent**: `human` (initial mission), maintained collaboratively

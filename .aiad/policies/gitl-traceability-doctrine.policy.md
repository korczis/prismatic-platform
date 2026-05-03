# GITL — Doktrína traceability a propojení s GitLabem (GitLab Integration & Traceability Linkage)

**Policy ID**: GITL-TRACEABILITY-DOCTRINE
**Plný název**: GitLab Integration & Traceability Linkage
**Akronym**: GITL
**Autorita**: ARCHER SUPREME (COSMIC CLEARANCE)
**Vynucování**: POVINNÉ — pre-commit hook blokující
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Vytvořeno**: 2026-03-16
**Autor**: Tomáš Korcak (korczis)

---

## 🇨🇿 Manažerské shrnutí

GITL pilíř (GitLab Integration & Traceability Linkage) je 14. doktrinální pilíř a říká: **každý řádek kódu v platformě musí být dohledatelný zpět k požadavku a odpovědnému člověku**. Bez traceability je codebase historický artefakt — víte, *co* tam je, ale ne *proč* to tam je, *kdo* to chtěl, a *jaký problém* to řešilo. GITL tuto díru zavírá tím, že mechanicky propojuje commits, branches a merge requests s GitLab issues, milestones a labels.

V praxi to znamená několik konkrétních pravidel. **Conventional commit format** je povinný: každá zpráva musí začínat prefixem typu (`feat:`, `fix:`, `refactor:`, `docs:`, `chore:`, `test:`, `perf:`, `security:`) a obsahovat scope. Pre-commit hook tento formát ověřuje a odmítne commit s vágními zprávami typu „update stuff“. **Commit-issue linkage** je doporučená praxe: pokud commit řeší konkrétní GitLab issue, message by měla obsahovat odkaz (`Refs: #123`, `Closes #456`, `Fixes #789`). Hook od verze 2.0.0 (2026-05-03) tento požadavek **NEblokuje** — empirie 372 [skip-gitl] commitů ze 372 ukázala, že strict režim byl nepoužitelný a každý commit ho obcházel. Současný stav: hook varuje při chybějícím odkazu, ale nechá commit projít. Strict režim lze obnovit per-commit pomocí `GITL_STRICT=1 git commit ...` (typicky pro PR-merge commity nebo release tagy).

**Issue structure** definuje povinný tvar issue: titul pod 100 znaků, alespoň jeden type label (`type/feat`, `type/fix`, atd.), alespoň jeden scope label (`scope/quantum`, `scope/web`, atd.), priority label (`priority/P0` až `priority/P3`), milestone a assignee. Description musí obsahovat sekci Summary a Acceptance Criteria. Tato struktura vznikla z empirického pozorování: issues bez akceptačních kritérií se neuzavírají, protože nikdo neví, kdy jsou hotové. **Branch naming** sleduje vzor `{type}/{issue-number}-{description}`, což umožňuje automatické párování branch ↔ issue v CI/CD.

Důvod této disciplíny je provozní. Platforma s 552 agenty, 92 apps a denními commits potřebuje audit trail, který přežije roky. Když za rok někdo bude debugovat regresi v Decision Engine, GITL umožní vystopovat změnu zpět ke commitu, ke commit message s issue číslem, k issue popisující původní požadavek, a k merge requestu s kódovým review. Bez GITL se tato řetězová stopa rozpadá a debugování se stává hádáním. Výjimky existují pro automatické commity (`chore: update platform context`) a emergency commits označené `[skip-gitl]` se zdůvodněním post-hoc.

GITL je 14. pilíř doktrinálního rámce **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL**.

---

## Original English specification

## Doctrine Statement

**Every commit, branch, and code change in the Prismatic Platform SHOULD be linked to a GitLab issue. Every long-lived issue SHOULD belong to a milestone, carry appropriate labels, and maintain traceability from requirement to implementation to verification. The commit-message hook is ADVISORY (since v2.0.0, 2026-05-03) — it warns on missing references but does not block; the historical SHALL was empirically rejected by 372 of 372 commits (100% bypass via [skip-gitl]). Per-commit strict enforcement available via `GITL_STRICT=1 git commit ...`.**

GITL is the 14th doctrine pillar: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL**

---

## Core Principles

### 1. COMMIT-ISSUE LINKAGE (ADVISORY since v2.0.0)

Every commit message SHOULD reference at least one GitLab issue when the
work maps to a tracked requirement. The commit-msg hook warns on missing
references but does not block. To restore strict (blocking) behavior for
a single commit, set `GITL_STRICT=1 git commit ...`.

**Accepted Formats**:
```
feat(scope): description

Refs: #123
Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>
```

```
fix(scope): description

Closes #456
Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>
```

**Valid Issue Reference Keywords**:
- `Refs: #NNN` - References issue (keeps open)
- `Closes #NNN` - Closes issue on merge
- `Fixes #NNN` - Fixes issue on merge
- `Resolves #NNN` - Resolves issue on merge
- `Related: #NNN` - Related issue reference
- `Part of #NNN` - Partial work toward issue
- `See #NNN` - Cross-reference

**Multiple Issue References**:
```
feat(quantum): implement decision framework

Refs: #1409, #1410
Closes #1408
```

### 2. ISSUE STRUCTURE (MANDATORY)

Every GitLab issue MUST have:

| Field | Requirement | Example |
|-------|-------------|---------|
| **Title** | Clear, actionable, <100 chars | `fix(quantum-tests): align test API with implementation` |
| **Labels** | >=1 type label + >=1 scope label | `fix`, `quantum-consciousness` |
| **Milestone** | MUST be assigned to active milestone | `v1.0.0-rc1` |
| **Description** | Summary + Acceptance Criteria | See template below |
| **Assignee** | MUST have at least one assignee | `@korczis` |

**Issue Description Template**:
```markdown
## Summary
[1-3 sentences describing the issue]

## Acceptance Criteria
- [ ] [Specific, verifiable criterion 1]
- [ ] [Specific, verifiable criterion 2]
- [ ] [Tests pass / coverage maintained]

## Technical Notes
[Optional: architecture decisions, constraints, dependencies]

## Labels
`type/fix`, `scope/quantum`, `priority/P1`
```

### 3. LABEL TAXONOMY (MANDATORY)

All issues MUST use the standardized label taxonomy:

**Type Labels** (exactly 1 required):
| Label | Description |
|-------|-------------|
| `type/feat` | New feature |
| `type/fix` | Bug fix |
| `type/refactor` | Code refactoring |
| `type/docs` | Documentation |
| `type/test` | Test additions/fixes |
| `type/chore` | Maintenance/tooling |
| `type/perf` | Performance improvement |
| `type/security` | Security fix |
| `type/doctrine` | Doctrine implementation |

**Scope Labels** (>=1 required):
| Label | Description |
|-------|-------------|
| `scope/quantum` | Quantum consciousness modules |
| `scope/web` | Web/LiveView/API |
| `scope/osint` | OSINT tools and adapters |
| `scope/infrastructure` | CI/CD, deployment, hooks |
| `scope/testing` | Test infrastructure |
| `scope/security` | Security systems |
| `scope/academy` | Academy/learning |
| `scope/storage` | Storage backends |
| `scope/core` | Core platform |
| `scope/doctrine` | Doctrine enforcement |

**Priority Labels** (exactly 1 required):
| Label | Description |
|-------|-------------|
| `priority/P0` | Critical - blocks release |
| `priority/P1` | High - must fix this sprint |
| `priority/P2` | Medium - should fix soon |
| `priority/P3` | Low - nice to have |

**Status Labels** (managed automatically):
| Label | Description |
|-------|-------------|
| `status/todo` | Not started |
| `status/in-progress` | Work ongoing |
| `status/review` | In review |
| `status/done` | Completed |

### 4. MILESTONE MANAGEMENT (MANDATORY)

Every issue MUST belong to an active milestone:

**Milestone Structure**:
```
v1.0.0-rc1  (Current sprint)
v1.0.0-rc2  (Next sprint)
v1.0.0      (Release target)
backlog     (Future work, no deadline)
```

**Rules**:
- Active milestones have due dates
- Issues without milestones are REJECTED
- Closed milestones cannot receive new issues
- Milestone descriptions contain release criteria

### 5. BRANCH-ISSUE LINKAGE (RECOMMENDED)

Branch names SHOULD reference the issue number:

**Format**: `{type}/{issue-number}-{short-description}`

**Examples**:
```
feature/1409-quantum-test-alignment
fix/1410-api-long-context-error
refactor/1411-supervision-tree
doctrine/1412-gitl-enforcement
```

### 6. MERGE REQUEST LINKAGE (MANDATORY)

Every merge request MUST:
- Reference the issue(s) it addresses
- Include `Closes #NNN` or `Refs #NNN` in description
- Have at least one approval before merge
- Pass all CI/CD checks
- Have appropriate labels matching the issue

---

## Exemptions

Since v2.0.0 (2026-05-03) the hook is advisory by default — explicit
exemptions only matter under `GITL_STRICT=1`. They remain effective for
suppressing the warning line in normal mode.

| Exempt Pattern | Reason |
|----------------|--------|
| `chore: update platform context` | Automated context updates |
| `chore: update quality state` | Automated quality DNA updates |
| `feat\|chore(doctrine):` prefix | Doctrine creation/refinement |
| `style\|refactor\|test\|perf\|build\|ci\|revert` prefixes | Routine engineering not 1:1 with issues |
| `Merge branch \| Merge remote` | Merge commits |
| Commits with `[skip-gitl]` marker | Suppresses warning, no other effect in advisory mode |
| Commits with `GITL:EXEMPT` marker | Justified silent exemption |
| Commits with `GITL:CONTEXT_UPDATE` marker | Automated context update silent exemption |

**GITL Compliance Markers** (add to commit message for exemptions):
```
# GITL:EXEMPT - File/commit exempt from GITL checks (justified)
# GITL:CONTEXT_UPDATE - Automated context update (no issue needed)
# GITL:EMERGENCY - Emergency commit with post-hoc issue creation required
```

---

## Enforcement Mechanism

### Pre-Commit Hook Validation

The `34-gitl-enforcement` pre-commit hook validates:

1. **Commit message contains issue reference** (`#NNN` pattern)
2. **Issue reference format is valid** (keyword + number)
3. **Exemption markers checked** (if present, validated)

### Pre-Push Hook Validation

The pre-push hook validates:
1. **All commits in push have issue references**
2. **Branch name follows convention** (warning only)

### CI/CD Validation

GitLab CI validates:
1. **Referenced issues exist and are open**
2. **Issues have required labels**
3. **Issues belong to active milestones**
4. **MR links to issues correctly**

---

## Compliance Commands

```bash
just validate-gitl              # Validate GITL doctrine compliance
just gitl-audit                 # Audit recent commits for issue linkage
just gitl-create-issue          # Create properly structured issue
just gitl-check-milestone       # Check milestone coverage
just gitl-label-audit           # Audit label compliance across issues
```

---

## Integration with Other Doctrines

| Doctrine | GITL Integration |
|----------|-----------------|
| **NMND** | Zero tolerance for unlinked commits |
| **NWB** | Issues document permanent architectural decisions |
| **TACH** | Test issues link to implementation issues |
| **NCLB** | Claims validated through linked issue evidence |
| **DOCS** | Documentation issues tracked and linked |
| **OTEL** | Observability changes tracked in issues |

---

## Metrics & Reporting

**GITL Health Metrics**:
- Commit linkage rate (target: 100%)
- Issue label compliance rate (target: 100%)
- Milestone coverage rate (target: 100%)
- Average time from issue creation to close
- Issue-to-commit traceability score

---

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Prismatic Platform
**Doctrine**: GITL v1.0.0 | ARCHER SUPREME COSMIC CLEARANCE

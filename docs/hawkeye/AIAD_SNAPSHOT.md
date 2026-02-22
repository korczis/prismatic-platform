# AIAD Snapshot - Epistemický Snapshot pro AI Analýzu

**Verze**: 1.0
**Datum**: 2025-12-21
**Účel**: AI-readable snapshot generování pro externí analýzu

---

## Co je AIAD Snapshot?

AIAD Snapshot je **epistemický snapshot** kódové báze - komprimovaný archiv obsahující veškerý zdrojový kód, konfiguraci a dokumentaci v podobě vhodné pro analýzu pomocí AI asistentů (ChatGPT, Claude, Gemini apod.).

**Klíčové vlastnosti**:
- ✅ Veškerý source code (Elixir, Phoenix, LiveView, frontendové assety)
- ✅ Konfigurační soubory (mix.exs, config/)
- ✅ Dokumentace (README, CLAUDE.md, docs/)
- ✅ Deterministické pojmenování (timestamp + git SHA)
- ✅ Automatická excluse secrets a build artifacts
- ✅ Fail-fast validace (<500MB hard limit)
- ❌ Žádné build artifacts (deps/, _build/, node_modules/)
- ❌ Žádné secrets (.env*, production configs)
- ❌ Žádné generované assety (compiled CSS/JS)

---

## K čemu slouží?

### 1. Externí Code Review
Poskytnutí snapshot kódu externím auditorům nebo konzultantům pro:
- Architektonickou analýzu
- Best practices review
- Security audit
- Code quality assessment

### 2. AI Analýza (ChatGPT, Claude, Gemini)
Nahrání snapshot do AI asistenta pro:
- Architektonické návrhy
- Refactoring doporučení
- Detekci code smells
- Generování dokumentace
- Odpovědi na otázky o kódové bázi

### 3. Compliance & Audit
Vytvoření verze kódu pro:
- Regulatory compliance reviews
- Open source license auditing
- Code heritage analysis
- Documentation pro investory/stakeholders

---

## Jak se používá?

### Generování Snapshot

```bash
# Základní použití (vytvoří snapshot v _handoff/)
mix hawkeye.snapshot

# CI mode (méně verbose, ideální pro GitLab CI)
mix hawkeye.snapshot --ci

# Minimal mode (pouze source code, bez testů)
mix hawkeye.snapshot --minimal

# Custom output directory
mix hawkeye.snapshot --output ./external_review

# Alias pro pohodlí
mix snapshot
```

### Verifikace Snapshot

```bash
# Ověří poslední snapshot v _handoff/
mix hawkeye.snapshot.verify

# Ověří konkrétní snapshot
mix hawkeye.snapshot.verify --archive path/to/snapshot.zip

# Custom size limit
mix hawkeye.snapshot.verify --max-size 200

# Verbose mode
mix hawkeye.snapshot.verify --verbose

# Alias
mix snapshot.verify
```

### Výstup

Po úspěšném vygenerování snapshot vytvoří:

```
_handoff/
├── hawkeye_source_snapshot_20251221T154813Z_e98bdffc7.zip  # Main archive
├── STATE_REPORT.md                                         # System analysis
└── SNAPSHOT_MANIFEST.md                                    # Usage guide
```

**Pojmenování**: `hawkeye_source_snapshot_<UTC_TIMESTAMP>_<GIT_SHA>.zip`
- Deterministické
- Chronologicky řaditelné
- Traceable ke konkrétnímu git commit

---

## Použití pro AI Analýzu

### Workflow s ChatGPT/Claude

#### Krok 1: Generování

```bash
mix snapshot --minimal
cd _handoff
unzip hawkeye_source_snapshot_*.zip
```

#### Krok 2: Příprava Files

Nahrajte do AI asistenta:
```
1. STATE_REPORT.md            # Architektonický přehled
2. README.md                  # Project overview
3. CLAUDE.md                  # Development guidelines
4. apps/*/lib/**/*.ex         # Key source files (dle potřeby)
```

#### Krok 3: AI Prompt Template

```
Analyza Phoenix/Elixir codebase snapshot:

**Context**:
- Platform: Prismatic Platform (HAWKEYE Visitor Intelligence)
- Framework: Phoenix 1.8 + LiveView
- Architecture: Phoenix umbrella app (47 apps)
- Viz STATE_REPORT.md pro detailní inventář

**Požadavek**:
Proveď analýzu architektury a identifikuj:
1. Hlavní design patterns a jejich použití
2. Phoenix/Elixir best practices compliance
3. LiveView implementační vzory
4. Potenciální zlepšení nebo problémy
5. [Tvoje specifické otázky]

**Focus Areas**:
- [Specifikuj oblasti zájmu - např. "HAWKEYE visitor intelligence modul"]
- [Konkrétní otázky - např. "Optimalizace GenServer patterns"]

Soubory přiloženy: STATE_REPORT.md, README.md, CLAUDE.md, key source files
```

---

## Technické Detaily

### Velikostní Limity

| Typ | Velikost | Účel |
|-----|----------|------|
| **Target** | <300MB | Ideální pro rychlé sdílení |
| **Hard Limit** | <500MB | Fail-fast validace |
| **Typical** | 10-50MB | Minimal mode (source only) |

### Exclusion List

**Build Artifacts**:
```
deps/              # Elixir dependencies
_build/            # Compiled Elixir
node_modules/      # Frontend dependencies
```

**Generated Assets**:
```
priv/static/assets/   # Compiled CSS/JS
**/*.beam             # Compiled BEAM files
**/*.so, *.dll        # Native binaries
```

**Secrets**:
```
.env*              # Environment files
**/*secret*        # Files containing "secret"
**/*credential*    # Files containing "credential"
**/*password*      # Files containing "password"
```

**Version Control**:
```
.git/              # Git repository
```

**Cache & Temp**:
```
**/.cache/
**/.parcel-cache/
**/tmp/
**/log/
```

### Inclusion List

**Source Code**:
```
apps/*/lib/**/*.ex         # Elixir source
apps/*/lib/**/*.heex       # Phoenix templates
lib/**/*.ex                # Shared libraries
```

**Configuration**:
```
config/*.exs               # Config files
apps/*/mix.exs             # App configs
mix.exs                    # Umbrella config
mix.lock                   # Dependency lock
```

**Documentation**:
```
README.md
CLAUDE.md
docs/**/*.md
apps/*/CLAUDE.md
```

**Tests** (optional, excluded in --minimal):
```
test/**/*.exs
apps/*/test/**/*.exs
```

---

## Fail-Fast Validace

Mix task `hawkeye.snapshot` automaticky **selže**, pokud:

1. **ZIP > 500MB** - Hard limit překročen
   ```
   Error: Archive size 752MB exceeds hard limit 500MB
   → Use --minimal flag or review included files
   ```

2. **Secret scan fail** - Detekované secrets
   ```
   Error: Potential secrets found in archive
   → Files: .env.production, config/secrets.exs
   → Remove these files before creating snapshot
   ```

3. **Git SHA not found** - Není git repository
   ```
   Error: Not a git repository or git not available
   → Ensure project is under git version control
   ```

### Verifikační Exit Codes

```elixir
0  # Success - snapshot valid
1  # Size limit exceeded
2  # Prohibited content found (deps/, secrets, etc.)
3  # Required content missing (mix.exs, config/, etc.)
4  # Archive not found or corrupt
```

---

## Best Practices

### ✅ DO

- **Vždy verifikuj** snapshot před sdílením: `mix snapshot.verify`
- **Používej --minimal** pro externí sharing (menší, bez testů)
- **Check STATE_REPORT.md** před nahráním do AI (review obsahu)
- **Git commit before** snapshot creation (reproducible SHA)
- **Document purpose** v názvu nebo metadata

### ❌ DON'T

- **Nenahraj production secrets** - snapshot je safe, ale double-check
- **Nepoužívej pro deployment** - snapshot je pro analýzu, ne deployment
- **Nesdílej bez review** - vždy zkontroluj STATE_REPORT.md
- **Nemodifikuj ZIP ručně** - regeneruj pomocí mix task

---

## GitLab CI Integrace

Snapshot lze generovat automaticky v CI/CD:

```yaml
# .gitlab-ci.yml
hawkeye_snapshot:
  stage: audit
  script:
    - mix snapshot --ci --minimal
  artifacts:
    paths:
      - _handoff/hawkeye_source_snapshot_*.zip
      - _handoff/STATE_REPORT.md
    expire_in: 7 days
  when: manual
```

**Použití**:
1. Jdi na GitLab CI/CD → Pipelines
2. Najdi pipeline
3. Klikni "Play" u `hawkeye_snapshot` job
4. Stáhni artifacts po dokončení

---

## Troubleshooting

### "ZIP příliš velký (>500MB)"

```bash
# Použij minimal mode
mix snapshot --minimal

# Pokud stále příliš velký, zkontroluj:
du -sh deps _build node_modules  # Měly by být excludovány
find . -name "*.beam" -o -name "*.duckdb*"  # Měly by být excludovány
```

### "Prohibited content found"

```bash
# Spusť verifikaci s --verbose
mix snapshot.verify --verbose

# Zkontroluj co se dostalo do ZIP:
unzip -l _handoff/hawkeye_source_snapshot_*.zip | grep -E "(deps|_build|node_modules)"

# Pokud najdeš prohibited content, regeneruj:
mix clean
rm -rf deps _build
mix snapshot
```

### "Required content missing"

```bash
# Ujisti se, že máš základní strukturu:
ls mix.exs config apps/*/mix.exs

# Regeneruj snapshot:
mix snapshot
```

### "Archive not found"

```bash
# Zkontroluj _handoff/ directory:
ls -la _handoff/

# Vytvoř nový snapshot:
mix snapshot
```

---

## Příklady Použití

### Příklad 1: Code Review pro Investora

```bash
# Vytvoř minimal snapshot bez testů
mix snapshot --minimal

# Ověř velikost a obsah
mix snapshot.verify --verbose

# Sdílej ZIP + STATE_REPORT.md
cd _handoff
zip -r investor_code_review.zip hawkeye_source_snapshot_*.zip STATE_REPORT.md
```

### Příklad 2: ChatGPT Architektonická Analýza

```bash
# Vytvoř minimal snapshot
mix snapshot --minimal

# Extrahuj
cd _handoff
unzip hawkeye_source_snapshot_*.zip

# Nahraj do ChatGPT:
# - STATE_REPORT.md (system overview)
# - README.md (project context)
# - apps/prismatic_visitor_intelligence/lib/**/*.ex (specific domain)

# Použij prompt template výše
```

### Příklad 3: Security Audit

```bash
# Vytvoř full snapshot (s testy pro coverage analýzu)
mix snapshot

# Ověř že neobsahuje secrets
mix snapshot.verify

# Pokud pass, sdílej s auditory
```

---

## Další Dokumentace

- **[SNAPSHOT_HANDOFF.md](./SNAPSHOT_HANDOFF.md)** - Complete usage guide (4,800+ words)
- **[CLAUDE.md](../../CLAUDE.md)** - Platform development guidelines
- **[README.md](../../README.md)** - Project overview

---

## Technická Implementace

**Mix Tasks**:
- `apps/prismatic/lib/mix/tasks/hawkeye.snapshot.ex` - Snapshot generator
- `apps/prismatic/lib/mix/tasks/hawkeye.snapshot.verify.ex` - Snapshot validator

**Aliasy** (mix.exs):
```elixir
snapshot: ["hawkeye.snapshot"],
"snapshot.verify": ["hawkeye.snapshot.verify"]
```

**Session Context**:
- `.claude/session-context/2025-12-21-archer-supreme-hawkeye-snapshot-operationalization-session.md`

---

**Autor**: AIAD Snapshot System (Mix Task)
**Klasifikace**: Development Tooling
**Účel**: AI-readable snapshot generation pro external analysis

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

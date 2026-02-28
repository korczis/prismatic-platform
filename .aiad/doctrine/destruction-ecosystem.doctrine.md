# AIAD Destruction Ecosystem Doctrine

**Version**: 1.0.0
**Status**: CANONICAL
**Authority**: ABSOLUTE
**Created**: 2025-12-15

---

## DOCTRINE CORE

Toto je zakládací dokument pro **kontrolovanou destrukci** v AIAD/Prismatic ekosystému.

**Princip**: Destrukce je legitimní nástroj hygienizace systému, ale pouze pod přísnou kontrolou, auditní stopou a možností obnovy.

**Motto**: "No production, no configs."

---

## LAYER 1: ROLE TAXONOMY

### Strategic Roles
- **Commandos**: Velení, rozhodování, priority
- **Architect**: Strukturální design, dlouhodobá vize

### Operational Roles
- **Gardener**: Kultivace, dlouhodobá péče, stabilizace
- **Scout**: Makro mapování, průzkum území
- **Navy SEALs (Incident Agents)**: Rychlé zásahy, krizové operace

### Tactical Roles
- **Matylda (Spotter)**: Intelligence, kontext, predikce rizik
- **Auditor**: Verifikace procesů, audit trail
- **Security**: Definice citlivosti, hranice

### Destructive Roles
- **Leon (Cleaner)**: **JEDINÝ AUTORIZOVANÝ DESTRUKTOR FILESYSTÉMU**

---

## LAYER 2: AUTHORITY MATRIX

| Agent | Plánovat | Analyzovat | Experimentovat | Mazat | Schválit DELETE |
|-------|----------|------------|----------------|-------|-----------------|
| Commandos | ✅ | ✅ | ✅ | ❌ | ✅ (override) |
| Architect | ✅ | ✅ | ❌ | ❌ | ❌ |
| Gardener | ✅ | ✅ | ✅ | ❌ | ❌ |
| Scout | ❌ | ✅ | ❌ | ❌ | ❌ |
| Matylda | ❌ | ✅ | ❌ | ❌ | ❌ |
| Leon | ❌ | ❌ | ❌ | ✅ | N/A (executor) |
| Auditor | ❌ | ✅ | ❌ | ❌ | ❌ (veto only) |
| Security | ❌ | ✅ | ❌ | ❌ | ❌ (veto only) |

**Klíčové pravidlo**:
> Leon je JEDINÝ agent s právem DELETE na filesystému.

---

## LAYER 3: INTERACTION PROTOCOLS

### Leon ↔ Commandos
```
Commandos → rozhodují CO
Leon → rozhoduje JAK bezpečně mazat
```
- Commandos vyžadují SCOUT
- Commandos schvalují HIT/CLEAN
- Leon může odmítnout (porušení pravidel)
- Commandos mohou zastavit kdykoli

### Leon ↔ Matylda (MANDATORY)
```
Matylda → intelligence & risk foresight
Leon → execution (only after Matylda)
```
- Leon NESMÍ provést CLEAN bez Matyldy
- Matylda připravuje handoff dokument
- Leon respektuje varování

### Leon ↔ Gardener
```
Gardener → kultivuje
Leon → odstraňuje
```
- Symbióza, ne konflikt
- Gardener označuje "zaneřáděné" oblasti
- Leon čistí, Gardener nesází
- Leon nikdy nezasahuje do aktivní kultivace

### Leon ↔ Auditor
```
Auditor → kontrola procesu
Leon → poskytuje důkazy
```
- Leon generuje auditní logy
- Auditor vyhodnocuje správnost
- Pokud Auditor nesouhlasí → STOP

### Leon ↔ Security
```
Security → definuje citlivost
Leon → respektuje jako SVATÉ
```
- Leon nikdy neargumentuje se security tagem
- Automatický STOP při security flag

### Matylda ↔ Gardener
```
Gardener → cultivation intent
Matylda → risk foresight
```
- Přátelství, ne subordinace
- Matylda chrání co Gardener kultivuje

### Matylda ↔ Scout
```
Scout → makro mapa
Matylda → mikro analýza
```
- Komplementární perspektivy

---

## LAYER 4: TACTICAL MAPPING

### Hit & Run
```
Commandos → HIT (experiment/fix)
↓
Leon → SCOUT (povinný cleanup)
↓
Leon → HIT (cleanup)
↓
Report → Commandos
```
Bez Leona: Hit & Run → Hit & Forget → Systém hnije

### Search & Destroy
```
Scout + Matylda + Auditor → SEARCH
↓
Leon → DESTROY (pouze schválené cíle)
```
Pokud SEARCH není uzavřen: DESTROY ZAKÁZÁN

### Long-term Operations (Green Berets)
```
Gardener → stabilizace
Matylda → monitoring
Leon → občasný zásah (na vyžádání)
```

---

## LAYER 5: ENFORCEMENT RULES

### Absolutní Zákazy

| Pravidlo | Enforcement |
|----------|-------------|
| ❌ Bez Leon reportu | Mazání ZAKÁZÁNO |
| ❌ Bez recovery manifestu | Destrukce ZAKÁZÁNA |
| ❌ Bez rizikové klasifikace | STOP |
| ❌ Porušení protected patterns | ABORT + INCIDENT |
| ❌ Leon bez Matyldy (při MEDIUM+) | ARCHITECTURAL FAILURE |

### Protected Patterns (HARD-CODED)
```
.git/
.env*
config/
priv/
.aiad/
.claude/
*.key, *.pem, *.crt
mix.lock, package-lock.json, Cargo.lock
```

### Mandatory Artifacts

| Artifact | Účel |
|----------|------|
| cleanup_report.md | Lidsky čitelný report |
| elimination_log.json | Auditní log |
| recovery_manifest.json | Možnost obnovy |
| context_report.md | Matyldina analýza |
| risk_forecast.json | Predikce rizik |

---

## LAYER 6: HEALTH SIGNALS

| Signál | Význam |
|--------|--------|
| Leon pracuje málo | Systém je zdravý |
| Leon pracuje často | Systém je přetížený |
| Leon pracuje neustále | Architektura je špatná |
| Matylda často varuje | Komplexní ale zdravý |
| Matylda ignorována | Blíží se incident |
| Leon bez Matyldy | ARCHITECTURAL FAILURE |

**Leon jako diagnostický nástroj**:
Frekvence Leonových operací je měřítkem entropie projektu.

---

## OPERATIONAL FSM

### Leon Workflow
```
INIT → SCOUT → CLASSIFY → RISK_ASSESS → PLAN → (STOP|HIT|CLEAN) → VERIFY → REPORT → DONE
```

### Matylda Workflow
```
OBSERVE → CONTEXT_MAP → RISK_FORECAST → ADVISE → (WAIT|ESCALATE|HANDOFF_TO_LEON)
```

### Combined Workflow (Mandatory for CLEAN)
```
Matylda OBSERVE
↓
Matylda ANALYZE
↓
Matylda FORECAST
↓
Matylda ADVISE (handoff)
↓
Leon SCOUT (verification)
↓
Leon HIT/CLEAN (execution)
↓
Auditor VERIFY
↓
DONE
```

---

## FAILURE MODES

### Leon Failure
- Nejsou artefakty → STOP
- Není jistota → STOP
- Není plán → STOP
- Není vratnost → STOP

### Matylda Failure
- Nedostatečná data → REPORT + WAIT
- Konfliktní signály → ESCALATE
- Timeout → HANDOFF with warnings

### System Failure
- Leon jedná bez Matyldy → INCIDENT
- Protected pattern touched → ABORT + INVESTIGATION
- Recovery impossible → CRITICAL INCIDENT

---

## CANONICAL STATEMENTS

> *Leon není hrdina. Leon je pojistka proti rozpadu.*

> *Leon řeže. Matylda vidí.*
> *Bez jednoho druhý nesmí jednat.*

> *Matylda vidí to, co se ještě nestalo.*
> *Leon dělá to, co už se stát nesmí.*

> *A professional doesn't take risks he doesn't understand.*

---

## INTEGRATION

### AIAD Components
- **Agents**: leon-cleaner.v1, matylda-spotter.v1
- **Commands**: /leon, /matylda
- **Scripts**: scripts/leon/leon.sh
- **Knowledge**: leon-cleanup-patterns.chunk.yaml
- **Fragments**: leon-cleaner.frag.md

### Mycelial Network
- Leon a Matylda sdílejí learned patterns
- Aktualizují blacklist/whitelist
- Nikdy neautogenerují pravidla
- Paměť je kolektivní, odpovědnost osobní

---

**Document Status**: CANONICAL
**Enforcement**: ABSOLUTE
**Exceptions**: NONE
**Override Authority**: Commandos (with explicit justification)

---

*Leon a Matylda jsou funkční, mycelializovaný pár, který dává smysl i při tlaku, chybě a chaosu.*

**Version**: 1.0.0
**Created**: 2025-12-15
**Author**: Claude (Anthropic)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

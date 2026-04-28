# Modul specializovaných agentů (Specialized Agents Module)

## 🇨🇿 Manažerské shrnutí

Tento modul katalogizuje šestnáct doménových oblastí, ve kterých Prismatic Platform nasazuje specializované AIAD agenty. Každá doména má vlastní set agentů s konkrétními schopnostmi a context patterns. Celkem 552 agentů napříč všemi doménami, organizováno podle typu intelligence, business operations, vývojových pracovních toků a infrastrukturních zón odpovědnosti.

Hlavní doménové oblasti zahrnují: Intelligence (OSINT operace, vyšetřování, threat analysis — 27 agentů), Business (M&A, presales, market research — 18 agentů), Development (architektura, implementace, debugging — větší počet specialistů), Infrastructure (deployment, observability, scaling), Security (red/blue/black/gray-team operace), Quality (testing, doctrine compliance, monitoring). Každá doména má unikátní agent profile pro konkrétní use-cases.

V praxi: když uživatel zvolí příkaz `/orchestrate "investigate target X"`, platforma routuje úkol do Intelligence domény, kde specializovaní agenti (delta-force pro precision OSINT, ghost-recon pro stealth recon, falcon-strike pro rapid multi-vector intelligence) přebírají odpovědnost podle povahy úkolu. Ne každý agent dělá vše — specializace umožňuje hloubku v každé doméně.

Agenti jsou definováni v `.aiad/agents/<doména>/<jméno>.agent.md` souborech a auto-registrováni do ETS registry při startu platformy. Mix task `mix aiad.index --dry-run` ověří, že všech 552 agentů je discovery-validated. Modul slouží jako rozcestník pro agent selection — když si nejste jistí, který agent použít, prostudujte tento modul a najděte doménu s nejlepší match pro váš úkol.

## Original English content

## 16 Specialized Domains

| Domain | Count | Key Capabilities |
|--------|-------|-----------------|
| Intelligence | 27 | OSINT, investigations, threat analysis |
| Business | 18 | M&A, presales, market research |
| Development | 45 | Code generation, testing, optimization |
| Security | 43 | Vulnerability assessment, compliance |
| Evolution | 31 | Auto-evolution, genetic algorithms |
| Knowledge | 29 | Documentation, knowledge graphs |
| Workflow | 25 | Process automation, orchestration |
| Operations | 31 | Deployment, monitoring, infrastructure |
| Meta-Coordination | 28 | Multi-agent orchestration |
| Tactics | 41 | Strategic planning, tactical ops |
| AI/LLM | 38 | Model integration, prompt engineering |
| Quality | 22 | Code review, quality gates |
| Integration | 15 | System integration, migration |
| Legacy | 12 | Garden repositories, legacy code |
| Research | 8 | Academic research, analysis |
| Color-Team | 20 | Security team operations |

## Quick Access Commands
```bash
/code "feature"         /fix "bug"              /test "tests"
/optimize "target"      /refactor "improvement"
/investigate "target"   /osint-investigate "target"
/ma-analyze "deal"      /presales "RFP"
/emergency "crisis"     /leon "cleanup"
```

## Agent Selection Guidelines
- Match task domain to specialized domain
- Use coordinators for cross-domain tasks
- Escalate to ARCHER SUPREME only for impossible missions

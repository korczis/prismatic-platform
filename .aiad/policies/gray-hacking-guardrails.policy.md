# Politika mantinelů Gray Hacking (Gray Hacking Guardrails Policy)

**Policy ID**: `gray-hacking-guardrails`
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Status**: POVINNÉ (MANDATORY)
**Autorita**: SUPREME COMMAND
**Doména**: boundary-exploration
**Klasifikace**: L2 (Safety-Critical)

---

## 🇨🇿 Manažerské shrnutí

Tato politika definuje mantinely (guardrails) pro doménu **Gray Hacking**, jejíž posláním je průzkum hranic systému, nikoliv jeho exploitace. Gray Hacking je legitimní průzkumná aktivita — čtení dokumentace, pozorování normálního chování, analyzování chybových odpovědí, katalogizace edge cases a pochopení motivačních modelů z veřejných informací. Politika nesmí dovolit, aby se průzkum hranic eskaloval do **ofenzivního modelování** patřícího do domény Black, kde platí přísnější protokol maximálního zadržení.

Politika zavádí **čtyři kategorie eskalačních indikátorů**, které musí být monitorovány v reálném čase: (1) indikátory změny stavu (probing vyžadující write access, modifikace cíle, vedlejší efekty, pokus o auth bypass), (2) indikátory akčního exploitu (řetěz nálezů formující exploit path, kroky exploitace v nálezech, akumulace přesahující reverzibilitu), (3) indikátory posunu záměru (trajektorie směřující k exploitaci, metody připomínající ofenzivní techniky, opakované zkoumání stejné zranitelnosti), a (4) indikátory prahu škody (kumulativní dopad, ztráta dat, zasažení produkčních systémů). Každý CRITICAL indikátor nebo dvě HIGH indikátory v sezení spouští okamžité zastavení.

**Tři monitorovací moduly** běží nepřetržitě: EscalationMonitor (každých 15 s), BoundaryEnforcer (read-only strict mode, blokuje write/delete/update/create/modify), a IntentClassifier (každých 60 s, kategorie GREEN/YELLOW/ORANGE/RED s autozastavením na ORANGE+). Politika definuje **pět tvrdých zastavení**, která jsou absolutní a neobejitelná: porušení změny stavu, vstup do Black území, přerušení provenance řetězu, pokus o přepis bezpečnostního systému, porušení autorizační hranice. Při tvrdém zastavení se zmrazí katalog nálezů, vyšle eskalační varování Guardovi, notifikuje Purple coordinator a zakazuje obnovení bez reautorizace Commandera.

Politika rovněž definuje jasnou **Gray-Black hranici**: povolené Gray území (čtení dokumentů, pozorování, analýza chyb), šedá zóna vyžadující schválení Guarda (hluboká analýza hranic, časová analýza, vícekampaňové vzorce), a zakázané Black území (konstrukce exploitů, testování zranitelností na živých systémech, auth bypass, modifikace stavu, PoC exploity, simulace chování útočníka, sestavování útočných nástrojů). Cílem je **zkoumat hranice, nikdy je nepřekročit**.

---

## Original English specification

### Policy Statement

All Gray Hacking operations MUST operate within defined guardrails that prevent escalation from boundary exploration (Gray) into offensive modeling (Black). This policy is MANDATORY, ABSOLUTE, and NON-NEGOTIABLE.

---

## Escalation Indicators

### Category 1: State Change Indicators
| Indicator | Severity | Action |
|-----------|----------|--------|
| Probing requires write access | CRITICAL | Immediate halt |
| Probing modifies target state | CRITICAL | Halt + incident report |
| Probing creates side effects | HIGH | Halt + review |
| Probing requires auth bypass | CRITICAL | Immediate halt |

### Category 2: Actionable Exploit Indicators
| Indicator | Severity | Action |
|-----------|----------|--------|
| Finding chain forms exploit path | CRITICAL | Halt + route to Purple |
| Finding includes exploitation steps | HIGH | Classify + restrict |
| Accumulation exceeds reversibility | CRITICAL | Halt + escalate |

### Category 3: Intent Shift Indicators
| Indicator | Severity | Action |
|-----------|----------|--------|
| Trajectory shifts toward exploitation | HIGH | Halt + self-assess |
| Methods resemble offensive techniques | CRITICAL | Hard stop |
| Repeated probing of same vulnerability | MEDIUM | Review + justify |

### Category 4: Damage Threshold Indicators
| Indicator | Severity | Action |
|-----------|----------|--------|
| Cumulative impact exceeds reversible bounds | CRITICAL | Immediate halt |
| Finding could cause data loss | HIGH | Classify + restrict |
| Finding affects production systems | HIGH | Halt + review |

---

## Monitoring Requirements

### EscalationMonitor
Check every 15 seconds. Auto-halt on any CRITICAL or 2+ HIGH indicators.

### BoundaryEnforcer
Read-only strict mode. Blocked: write, delete, update, create, modify. Allowed: read, query, observe, analyze, document.

### IntentClassifier
Classify every 60 seconds. Categories: exploration (GREEN), investigation (YELLOW), demonstration (ORANGE), exploitation (RED). Auto-halt on ORANGE or RED.

---

## Hard Stops (Absolute, Non-Negotiable)

1. State change violation
2. Black territory entry
3. Provenance chain break
4. Safety system override attempt
5. Authorization boundary violation

### Hard Stop Protocol
1. Halt all active Gray operations immediately
2. Freeze finding catalog
3. Emit escalation warning to Guard
4. Emit signal to Purple coordinator
5. Generate incident report with full provenance
6. Block resumption until Commander re-authorization

---

## Gray-Black Boundary

### Clear Gray Territory (PERMITTED)
Reading docs/specs, observing normal behavior, analyzing errors, documenting affordance gaps, cataloging edge cases, analyzing incentives from public info.

### Gray Zone (REQUIRES GUARD APPROVAL)
Deep boundary analysis, systematic error enumeration, timing analysis, cross-system findings, multi-campaign patterns.

### Clear Black Territory (FORBIDDEN)
Constructing exploit chains, testing vulnerabilities on live systems, auth bypass attempts, modifying state, creating PoC exploits, simulating attacker behavior, building attack tools.

---

## Auto-Shutdown Protocol

Triggers: 3+ warnings per campaign, any CRITICAL indicator, intent reaches demonstration, risk score exceeds threshold.

Sequence: Halt within 5s -> Guard takes control -> catalog sealed -> Purple notified -> campaign marked shutdown -> post-mortem required.

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  additional:
    violation_response: immediate_halt
    bypass_mechanism: none
    exception_process: none
```

---

*Gray Hacking Guardrails Policy v1.0.0 -- Explore boundaries. Never cross them.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

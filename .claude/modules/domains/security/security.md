# Modul Bezpečnost (Security Module)

## 🇨🇿 Manažerské shrnutí

Modul **Security** je strategická bezpečnostní doména platformy Prismatic, která sjednocuje doktríny, postupy, agenty a nástroje pro ofenzivní i defenzivní bezpečnostní operace. Načítá se vždy, když uživatel pracuje na bezpečnostních úkolech — penetračním testování, incident response, threat modelingu, security auditech, nebo při validaci souladu s NIS2, ZKB (zákon o kybernetické bezpečnosti) a CER (Critical Entity Resilience).

Hlavní komponentou je 17vrstvá **Enhanced Trinity Gate** validace s post-kvantovou kryptografickou ochranou a 20 specializovanými color-team agenty rozdělenými do šesti týmů: **Gray** (recon a OSINT), **Red** (ofenzivní operace), **Blue** (obrana a monitoring), **Purple** (kombinované operace red+blue), **White** (orchestrace, governance, incident commander) a **Black** (advanced persistent threat simulace, exploit development). Modul přímo enforcuje pilíře doktríny **SEAL** (Security Enforcement Absolute Lock) a **ZERO** (Zero Error Runtime) — žádné SQL injection, žádné hardcoded secrets, žádný `Code.eval` s uživatelským vstupem, povinný OWASP Top 10 compliance.

Typické use-cases: spuštění `/secure-audit` pro analýzu kódu před nasazením, `/red-team` pro adversariální simulaci, `/purple-team` pro koordinované cvičení, validace přes `just validate-seal`. Pro compliance scénáře aplikace `prismatic_compliance` poskytuje nástroje pro NIS2/ZKB/CER reporting. Všechny ofenzivní operace **vyžadují explicitní autorizační kontext** — penetrační engagement, CTF, defensive research nebo bezpečnostní vzdělávání.

Návaznost: úzce spolupracuje s [Infrastructure](../infrastructure/infrastructure.md) (deployment hardening), [Quality](../quality.md) (security gates), [Agents](../agents/agent-coordination.md) (color-team koordinace) a [Features](../features/features.md) (Perimeter EASM, CER reporting, due diligence).

## Original English content

## Security Architecture
- 17-layer Enhanced Trinity Gate validation
- Post-quantum cryptographic protection
- 20 color-team agents across 6 teams (Gray/Red/Blue/Purple/White/Black)

## SEAL Doctrine (Security Enforcement Absolute Lock)
- No SQL injection patterns
- No hardcoded secrets (use env vars)
- No code/command injection (no Code.eval, no System.cmd with user input)
- OWASP Top 10 compliance mandatory

## Security Commands
```bash
/secure-audit "requirements"    # Security analysis
/red-team "attack scenario"     # Offensive security
/blue-team "defense posture"    # Defensive security
/purple-team "exercise"         # Combined operations
just validate-seal              # SEAL enforcement validation
```

## Compliance Frameworks
- NIS2 compliance via `prismatic_compliance`
- ZKB (Czech Cybersecurity Act) support
- CER (Critical Entity Resilience) compliance

## Authorization Context Required
All security operations require clear context:
- Pentesting engagements with authorization
- CTF competitions
- Defensive security research
- Security education

# Bezpečnostní agenti barevných týmů (Color-Team Security Agents)

## 🇨🇿 Manažerské shrnutí

Tento modul katalogizuje šest barevných týmů specializovaných bezpečnostních agentů Prismatic Platform — celkem 20 agentů napříč jednotlivými color-team rolemi. Konvence color-teams je inspirovaná průmyslovými kybernetickými praktikami: red team (offensive, simulace útoků), blue team (defensive, detekce a response), purple team (kombinovaný, learning loop mezi red/blue), gray team (dual-use security, reconnaissance), black team (covert operations, advanced persistent threats simulation), a green team (security tooling, policy enforcement, governance).

V praxi: red team agenti (`falcon-strike`, `delta-force`, `ghost-recon`) provádějí offensivní simulace pro testování platformy proti realistic threat scenarios. Blue team agenti monitorují, detekují anomálie, odpovídají na incidenty. Purple team facilituje learning loop mezi nimi. Gray team (`navy-seal`, `green-beret`) dělá reconnaissance s authorization. Black team (`siege-master`, `archer-supreme`) simuluje sophisticated advanced persistent threats. Green team (`perimeter-ops`, `security-audit`) zajišťuje governance a compliance.

Každý agent má svůj system prompt s clear authorization boundaries — žádný color-team agent nesmí provádět skutečné útoky bez explicit user-grant authorization context. Veškeré offensive operace jsou v sandboxu nebo proti autorizovaným cílům (CTF, pentest engagements, security research). Pre-flight authorization check je vyžadován před každou invocation.

Modul slouží jako reference pro security operations — když potřebujete spustit penetration test, zde najdete vhodný red-team agent. Když potřebujete forensic analysis, zde je blue-team specialist. Color-teams jsou organizovány hierarchicky pod doménou Security a jejich coordination probíhá přes `/coordinate` orchestraci.

## Original English content

## 6 Color Teams (20 Agents Total)

| Team | Agents | Focus |
|------|--------|-------|
| **Gray** | 3 | Epistemic security, adversarial-defensive synthesis |
| **Red** | 4 | Offensive security, penetration testing, attack simulation |
| **Blue** | 4 | Defensive security, monitoring, incident response |
| **Purple** | 4 | Integration exercises, red/blue coordination |
| **White** | 3 | Compliance, governance, security validation |
| **Black** | 2 | Advanced persistent threat simulation |

## Authorization Requirements
All color-team operations require clear authorization context:
- CTF competitions
- Authorized penetration testing engagements
- Defensive security research
- Security education contexts

## Commands
```bash
/red-team "attack scenario"          # Offensive operations
/blue-team "defense posture"         # Defensive operations
/purple-team "integration exercise"  # Combined ops
/secure-audit "requirements"         # Security validation
```

## SEAL Doctrine Compliance
All security agents enforce SEAL (Security Enforcement Absolute Lock):
- No SQL injection patterns
- No hardcoded secrets
- No code/command injection
- OWASP compliance mandatory

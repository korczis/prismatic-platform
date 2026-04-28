# Security Policy — Bezpečnostní politika AIAD (Security Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika je doménová security policy AIAD frameworku — kombinuje principy z SEAL (security enforcement absolute lock) a ZERO (zero error runtime operations) do jednotné bezpečnostní vrstvy specifické pro AIAD agentní operace. Slouží jako reference pro authorization patterns, threat modeling a incident response v AIAD ekosystému.

Klíčové bezpečnostní invarianty: žádný AIAD agent nesmí provádět offensive security operations bez explicit authorization context (CTF prostředí, autorizovaný pentest, security research). Žádný agent nesmí ukládat user secrets v logs, telemetry events, nebo session context. Žádný agent nesmí volat external APIs bez rate limiting a error handling. Veškeré agent invocations jsou audit-logged s actor identity a timestamp.

V praxi: před každou potenciálně senzitivní operací agent provede authorization check — má uživatel přístup k tomuto zdroji? Je tento příkaz povolen v aktuálním sessionu? Existuje legitimní business důvod pro tuto operaci? Pokud ne, agent operaci odmítne a zaloguje pokus.

Pro červené týmy a security researchery: existuje samostatný authorization framework přes `.aiad/policies/red-team-safety.policy.md` a `gray-hacking-guardrails.policy.md`. Tyto policies definují, jaké offensive capabilities jsou aktivovány v authorized contextu a jak musí být sandboxovány. Bez explicit user-grant authorization context žádné offensive capabilities nejsou dostupné.

Cross-pillar: SEAL (security enforcement), ZERO (runtime safety), open-source-ip-protection (data leak prevention), forbidden-patterns-enforcement (banned anti-patterns).

## Original English specification

This policy defines security standards for AIAD operations.

## Authentication & Authorization

- All API access requires authentication
- Use role-based access control (RBAC)
- Session tokens expire after inactivity

## Data Protection

- Encrypt sensitive data at rest
- Use TLS for data in transit
- No logging of sensitive information

## Input Validation

- Validate all external inputs
- Sanitize user-provided data
- Use parameterized queries

## Dependency Management

- Regular security audits of dependencies
- Automated vulnerability scanning
- Keep dependencies up to date

## Secrets Management

- Never commit secrets to version control
- Use secure secret storage (e.g., vault)
- Rotate secrets regularly

## Shell Escaping (CRITICAL)

**See**: `shell-escaping-enforcement.md` for detailed policy.

**Quick Reference** - GitLab API:
```bash
# ✅ CORRECT
curl -s -H "Private-Token: $GITLAB_TOKEN" "https://gitlab.com/api/v4/..."

# ❌ FORBIDDEN - causes 401 errors
curl -s -H "PRIVATE-TOKEN: $(printenv GITLAB_TOKEN)" ...
```

**Enforcement**: ABSOLUTE - violations block commits

## Incident Response

- Log security-relevant events
- Alert on suspicious activity
- Have incident response plan

## Compliance

- Follow GDPR/privacy regulations
- Maintain audit logs
- Regular security reviews

---

*This is a declarative policy. Enforcement is handled by security gates and monitoring.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

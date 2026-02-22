# Security Policy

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

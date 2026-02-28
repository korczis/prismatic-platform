---
name: cer-vet
description: Execute comprehensive supplier vetting for Czech Critical Entity Resilience (CER) compliance per Law
---

# CER Supplier Vetting

Execute comprehensive supplier vetting for Czech Critical Entity Resilience (CER) compliance per Law
266/2025 Sb. Section 18.

## Arguments

- `$ARGUMENTS` - Company ICO and optional flags (--depth, --include-subsidiaries, --output)

## Execution

When executing this command:

1. **Parse Arguments**: Extract ICO and optional parameters
1. **Identify Registry Sources**: ARES, Commercial Register, ISIR, Court Cases
1. **Execute Vetting**: Use `PrismaticCer.vet_supplier/2` or `mix cer.vet`
1. **Generate Report**: Format results based on --output flag

## Usage Examples

```bash
# Standard vetting
/cer-vet 12345678

# Comprehensive vetting
/cer-vet 12345678 --depth comprehensive

# With subsidiaries
/cer-vet 12345678 --depth comprehensive --include-subsidiaries

# JSON output
/cer-vet 12345678 --output json
```

## CLI Equivalent

```bash
mix cer.vet 12345678 --depth comprehensive --output json
```

## API Equivalent

```bash
curl -X POST https://api.prismatic.cz/api/cer/vet \
  -H "X-API-Key: cer_prod_xxx" \
  -H "Content-Type: application/json" \
  -d '{"ico": "12345678", "depth": "comprehensive"}'
```

## Agent Reference

- **Primary**: `cer-compliance-commander`
- **Support**: `czech-business-intelligence-specialist`

## Documentation

- [CER Compliance Commander](.aiad/agents/cer-compliance-commander.agent.md)
- [mix cer.vet](apps/prismatic_cer/lib/mix/tasks/cer.vet.ex)
- [CER Controller](apps/prismatic_web/lib/prismatic_web/controllers/api/cer_controller.ex)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

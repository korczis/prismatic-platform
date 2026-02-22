---
name: cer-screen
description: Execute comprehensive employee screening for Czech Critical Entity Resilience (CER) compliance per
---

# CER Employee Screening

Execute comprehensive employee screening for Czech Critical Entity Resilience (CER) compliance per
Law 266/2025 Sb.

## Arguments

- `$ARGUMENTS` - Employee name and optional flags (--birth-date, --position, --access-level, --email,
  --ico, --output)

## Execution

When executing this command:

1. **Parse Arguments**: Extract employee name and optional parameters
1. **Identify Registry Sources**: ISIR, Court Cases, Executors, ARES, OSINT
1. **Execute Screening**: Use `PrismaticCer.screen_employee/1` or `mix cer.screen`
1. **Generate Report**: Format results based on --output flag

## Usage Examples

```bash
# Basic screening
/cer-screen Jan Novak

# With birth date
/cer-screen Jan Novak --birth-date 1985-03-15

# Critical access screening
/cer-screen Jan Novak --access-level critical --email jan@company.cz

# Batch from CSV
/cer-screen --file employees.csv --output json
```

## CLI Equivalent

```bash
mix cer.screen "Jan Novak" --birth-date 1985-03-15 --output json
```

## API Equivalent

```bash
curl -X POST https://api.prismatic.cz/api/cer/screen \
  -H "X-API-Key: cer_prod_xxx" \
  -H "Content-Type: application/json" \
  -d '{"name": "Jan Novak", "birth_date": "1985-03-15"}'
```

## Agent Reference

- **Primary**: `cer-screening-specialist` (v2.1.0)
- **Coordinator**: `cer-compliance-commander`

## Documentation

- [CER Screening Specialist](.aiad/agents/cer-screening-specialist.agent.md)
- [mix cer.screen](apps/prismatic_cer/lib/mix/tasks/cer.screen.ex)
- [CER Controller](apps/prismatic_web/lib/prismatic_web/controllers/api/cer_controller.ex)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

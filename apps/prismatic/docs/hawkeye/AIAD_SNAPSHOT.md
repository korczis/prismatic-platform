# AIAD Snapshot - Epistemický Snapshot pro AI Analýzu

**Verze**: 1.0  
**Datum**: 2025-12-21  
**Účel**: AI-readable snapshot generování pro externí analýzu

---

## Co je AIAD Snapshot?

AIAD Snapshot je **epistemický snapshot** kódové báze - komprimovaný archiv obsahující veškerý zdrojový kód, konfiguraci a dokumentaci v podobě vhodné pro analýzu pomocí AI asistentů (ChatGPT, Claude, Gemini apod.).

---

## K čemu slouží?

1. **Externí Code Review**
2. **AI Analýza** (ChatGPT, Claude)
3. **Compliance & Audit**

---

## Jak se používá?

```bash
# Generování
mix snapshot                   # Full snapshot
mix snapshot --minimal         # Source only
mix snapshot --ci              # CI mode

# Verifikace
mix snapshot.verify           # Verify latest
mix snapshot.verify --verbose # Detailed
```

---

## Deterministické Pojmenování

```
hawkeye_source_snapshot_<UTC_TIMESTAMP>_<GIT_SHA>.zip
```

Příklad: `hawkeye_source_snapshot_20251221T154813Z_e98bdffc7.zip`

---

## Fail-Fast Validace

- ZIP > 500MB → FAIL
- Secrets detected → FAIL  
- Git SHA missing → FAIL
- Required missing → FAIL

---

Pro kompletní dokumentaci viz `SNAPSHOT_HANDOFF.md`.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# CER Report Upload - Quick Reference

## Rychlý způsob nahrávání reportů na produkci

### 🚀 Nejjednodušší způsob

```bash
# Nahrát nejnovější report
./bin/upload_reports

# NEBO přímo mix task
mix cer.upload_reports
```

To je vše! Report se automaticky nahraje na produkci bez dalších schvalovacích kroků.

---

## Pokročilé použití

### Nahrát konkrétní report

```bash
mix cer.upload_reports 20251210T043442.239149Z-SUP-00014915
```

### Nahrát všechny dnešní reporty

```bash
mix cer.upload_reports --today
```

### Dry run (jen zkontrolovat, co by se nahrálo)

```bash
mix cer.upload_reports --dry-run
```

### Podrobný výstup

```bash
mix cer.upload_reports --verbose
```

---

## Nastavení

### API klíč

API klíč se nastavuje přes environment variable:

```bash
export CER_UPLOAD_API_KEY="cer-prod-secret-2025"
```

Nebo přidejte do `.env`:

```bash
CER_UPLOAD_API_KEY=cer-prod-secret-2025
```

### Změna endpointu

Defaultně nahrává na `https://prismatic-prod.fly.dev/api/cer/reports/upload`

Pokud chcete změnit:

```bash
export CER_UPLOAD_URL="https://prismatic-staging.fly.dev/api/cer/reports/upload"
```

---

## Jak to funguje

1. **Najde report**: Automaticky najde nejnovější `.html` a `.json` soubory v `apps/prismatic_cer/cer_reports/`
2. **Sestaví payload**: Vytvoří správnou strukturu pro API
3. **Nahraje**: Pošle na produkční endpoint s autentizací
4. **Potvrdí**: Vypíše report ID a čas nahrání

---

## Troubleshooting

### "CER_UPLOAD_API_KEY environment variable not set"

```bash
export CER_UPLOAD_API_KEY="cer-prod-secret-2025"
```

### "No reports found"

Zkontrolujte, že máte reporty v `apps/prismatic_cer/cer_reports/`:

```bash
ls -la apps/prismatic_cer/cer_reports/
```

### "Upload failed: HTTP 422"

Report má chybějící data. Spusťte s `--verbose`:

```bash
mix cer.upload_reports --verbose
```

---

## Příklady výstupu

### Úspěšné nahrání

```
📤 Uploading latest report: 20251210T043442.239149Z-SUP-00014915.html
✅ Upload successful!
   Report ID: 44375e02-ab3f-4ad7-967d-d4e31e7b47c3
   Case ID: 20251210T043442.239149Z-SUP-00014915
   Uploaded at: 2025-12-10T05:28:33Z
```

### Dry run

```
📤 Found 1 reports from today
  - 20251210T043442.239149Z-SUP-00014915.html
🔍 DRY RUN - Would upload:
  HTML: apps/prismatic_cer/cer_reports/20251210T043442.239149Z-SUP-00014915.html
  JSON: apps/prismatic_cer/cer_reports/20251210T043442.239149Z-SUP-00014915.json
```

---

## Integrace s workflow

Můžete přidat do vašeho workflow:

```bash
# Vygenerovat report
mix cer.audit ico=00014915 output="./cer_reports"

# Automaticky nahrát
./bin/upload_reports
```

Nebo v jednom příkazu:

```bash
mix cer.audit ico=00014915 output="./cer_reports" && ./bin/upload_reports
```

---

**Vytvořeno**: 2025-12-10
**Účel**: Zjednodušit nahrávání CER reportů na produkci bez nutnosti schvalovat bash příkazy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

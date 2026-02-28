# CER Manuální Test - Průvodce Testováním

**Jednoduchý test celého systému: Lokální server → Upload → Webové zobrazení**

---

## 🎯 Co Budeme Testovat?

1. ✅ Lokální CER server spustí prověření
2. ✅ Upload script nahraje výsledky na Fly.io
3. ✅ Webové rozhraní zobrazí výsledky

---

## 📋 Příprava

### 1. Ujistěte se, že máte API klíč

```bash
echo $CER_UPLOAD_API_KEY
```

Pokud je prázdný:
```bash
export CER_UPLOAD_API_KEY='váš-api-klíč'
```

### 2. Zkontrolujte připojení k databázi

```bash
# Měl by fungovat (ping Fly.io PostgreSQL)
curl -I https://prismatic-prod.fly.dev/api/health
```

---

## 🧪 Test 1: Jednoduchý Upload

### Krok 1: Spusťte prověření dodavatele

```bash
./bin/cer_upload vet 28536495
```

**Očekávaný výsledek:**
```
=== CER Upload Tool ===
Case ID: CER-20251209-140530-12345

Running supplier vetting for ICO: 28536495
✓ Vetting completed

Uploading to Fly.io...
✓ Upload successful

Report ID: abc123...
Case ID:   CER-20251209-140530-12345

View results: https://prismatic-prod.fly.dev/cer/results

Local report saved: cer_reports/vet_28536495_2025-12-09_14-05-30.html
```

### Krok 2: Otevřete webové rozhraní

```bash
open https://prismatic-prod.fly.dev/cer/results
```

Nebo ručně v prohlížeči: https://prismatic-prod.fly.dev/cer/results

**Co byste měli vidět:**
- ✅ Tabulku s nahranými výsledky
- ✅ Řádek s vaším Case ID (CER-20251209-...)
- ✅ IČO: 28536495
- ✅ Typ: "Prověření dodavatele" (modrý badge)
- ✅ Datum a čas uploadu

### Krok 3: Klikněte na "Zobrazit"

**Co byste měli vidět:**
- ✅ Nadpis s Case ID
- ✅ Detailní informace (typ, IČO, datum)
- ✅ HTML obsah reportu
- ✅ Tlačítko "← Zpět na seznam"

### Krok 4: Klikněte "Zpět na seznam"

**Co byste měli vidět:**
- ✅ Zpět na tabulku se všemi výsledky

---

## 🧪 Test 2: Screening (Prověření Zaměstnance)

```bash
./bin/cer_upload screen "Jan Novák"
```

Pak otevřete:
```bash
open https://prismatic-prod.fly.dev/cer/results
```

**Co byste měli vidět:**
- ✅ Nový řádek s prověřením zaměstnance
- ✅ Zelený badge "Prověření zaměstnance"
- ✅ IČO: prázdné (u zaměstnanců není)

---

## 🧪 Test 3: Comprehensive Audit

```bash
./bin/cer_upload audit 28536495
```

**Co byste měli vidět:**
- ✅ Fialový badge "Komplexní audit"
- ✅ IČO: 28536495

---

## 🧪 Test 4: Auto-Refresh

1. Otevřete stránku: https://prismatic-prod.fly.dev/cer/results
2. V jiném terminálu spusťte:
   ```bash
   ./bin/cer_upload vet 60779713
   ```
3. Počkejte 30 sekund (auto-refresh)

**Co byste měli vidět:**
- ✅ Nový řádek se automaticky objeví (bez manuálního refreshe)

---

## 🧪 Test 5: Lokální Uložení

```bash
ls -lh cer_reports/
```

**Co byste měli vidět:**
```
vet_28536495_2025-12-09_14-05-30.html
screen_2025-12-09_14-10-15.html
audit_28536495_2025-12-09_14-15-00.html
```

Otevřete jeden lokálně:
```bash
open cer_reports/vet_28536495_*.html
```

**Co byste měli vidět:**
- ✅ HTML report se zobrazí v prohlížeči
- ✅ Obsah je stejný jako na webu

---

## ❌ Řešení Problémů

### "Upload failed (HTTP 401)"

**Problém:** Špatný API klíč

**Řešení:**
```bash
export CER_UPLOAD_API_KEY='správný-klíč'
./bin/cer_upload vet 28536495
```

### "Žádné výsledky" na webu

**Možné příčiny:**
1. Upload selhal (zkontrolujte výstup scriptu)
2. Špatná URL (zkontrolujte: https://prismatic-prod.fly.dev/cer/results)
3. Databáze je prázdná (nahrajte první report)

**Řešení:**
```bash
# Zkuste upload znovu
./bin/cer_upload vet 28536495

# Zkontrolujte, že API endpoint funguje
curl -I https://prismatic-prod.fly.dev/api/cer/health
```

### "Command not found: mix"

**Problém:** Elixir/Mix není v PATH

**Řešení:**
```bash
# Zkontrolujte instalaci
which mix

# Pokud není, nainstalujte Elixir:
brew install elixir
```

### "Connection refused" při uploadu

**Problém:** Fly.io je nedostupný

**Řešení:**
```bash
# Zkontrolujte status Fly.io
curl -I https://prismatic-prod.fly.dev/api/health

# Zkuste jiný URL (staging):
export CER_UPLOAD_URL="https://prismatic-staging.fly.dev/api/cer/reports/upload"
./bin/cer_upload vet 28536495
```

---

## ✅ Checklist Úspěšného Testu

Po provedení všech testů byste měli mít:

- [ ] Alespoň 3 nahrané reporty (vet, screen, audit)
- [ ] Všechny viditelné v tabulce na webu
- [ ] Možnost kliknout a zobrazit detail každého
- [ ] Lokální kopie všech reportů v `cer_reports/`
- [ ] Auto-refresh funguje (nové reporty se objevují)
- [ ] Tlačítko "Zpět na seznam" funguje

**Pokud ✅ všechny body → Test ÚSPĚŠNÝ! 🎉**

---

## 📊 Monitoring

### Sledování Uploadů

```bash
# Počet lokálních reportů
ls -1 cer_reports/ | wc -l

# Poslední upload
ls -lt cer_reports/ | head -2
```

### Ověření na Webu

Otevřete v prohlížeči a zkontrolujte:
- Počet řádků v tabulce = počet lokálních reportů
- Všechna IČO jsou správná
- Datumy souhlasí s časem uploadu

---

**Vytvořeno:** 2025-12-09
**Pro:** Manuální testování CER upload systému
**Autor:** ARCHER SUPREME

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

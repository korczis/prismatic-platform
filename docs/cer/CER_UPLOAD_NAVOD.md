# CER Návod: Nahrání Výsledků na Web

**Jednoduchý návod pro nahrání výsledků CER šetření z vašeho počítače na webové rozhraní.**

## 🎯 Co to dělá?

1. **Spustíte příkaz** na svém Macu (např. prověření dodavatele)
2. **Script automaticky nahraje** výsledky na Fly.io
3. **Zobrazí se na webu** na adrese: https://prismatic-prod.fly.dev/cer/results

**Žádné formuláře, žádné složitosti - jen zobrazení výsledků!**

---

## 📋 Příprava (jednou)

### 1. Nastavte API klíč

Otevřete terminál a spusťte:

```bash
export CER_UPLOAD_API_KEY='váš-api-klíč-zde'
```

**Tip:** Uložte si tento příkaz do `~/.zshrc` nebo `~/.bashrc`, aby fungoval vždycky:

```bash
echo 'export CER_UPLOAD_API_KEY="váš-api-klíč-zde"' >> ~/.zshrc
source ~/.zshrc
```

### 2. Ověřte, že to funguje

```bash
echo $CER_UPLOAD_API_KEY
```

Měl by se zobrazit váš API klíč.

---

## 🚀 Použití

### Prověření Dodavatele (Supplier Vetting)

```bash
./bin/cer_upload vet 28536495
```

Co se stane:
1. ✅ Spustí se `mix cer.vet 28536495`
2. ✅ Uloží se výsledek do `cer_reports/vet_28536495_*.html`
3. ✅ Automaticky nahraje na Fly.io
4. ✅ Zobrazí odkaz na výsledky

### Prověření Zaměstnance (Employee Screening)

```bash
./bin/cer_upload screen "Jan Novák"
```

### Komplexní Audit

```bash
./bin/cer_upload audit 28536495
```

---

## 📊 Zobrazení Výsledků

Po nahrání otevřete v prohlížeči:

**https://prismatic-prod.fly.dev/cer/results**

Uvidíte:
- ✅ Tabulku všech nahraných výsledků
- ✅ Možnost kliknout na ID případu a zobrazit detail
- ✅ Auto-refresh každých 30 sekund
- ✅ **Žádné formuláře, jen čtení!**

---

## 🔧 Nastavení (volitelné)

### Změna složky pro ukládání

```bash
export CER_REPORTS_DIR="$HOME/Documents/CER_Reports"
```

### Změna upload URL (pro staging)

```bash
export CER_UPLOAD_URL="https://prismatic-staging.fly.dev/api/cer/reports/upload"
```

---

## ❓ Řešení Problémů

### "CER_UPLOAD_API_KEY not set"

```bash
export CER_UPLOAD_API_KEY='váš-klíč'
```

### "Upload failed (HTTP 401)"

API klíč je špatný. Zkontrolujte:

```bash
echo $CER_UPLOAD_API_KEY
```

### "Upload failed (HTTP 422)"

Neplatný formát dat. Zkontrolujte výstup:

```bash
cat cer_reports/vet_*.html
```

### Výsledky se nezobrazují na webu

1. Ověřte, že upload proběhl úspěšně (měla by být zelená ✓ zpráva)
2. Obnovte stránku v prohlížeči (F5)
3. Zkontrolujte URL: https://prismatic-prod.fly.dev/cer/results

---

## 💡 Tipy

### Rychlé testování

```bash
# Test vetingu
./bin/cer_upload vet 28536495

# Otevřít výsledky v prohlížeči (macOS)
open https://prismatic-prod.fly.dev/cer/results
```

### Hromadné zpracování

```bash
# Prověřit více dodavatelů
for ico in 28536495 60779713 12345678; do
  ./bin/cer_upload vet $ico
done
```

### Kontrola lokálních reportů

```bash
ls -lh cer_reports/
```

---

## 📁 Struktura Souborů

```
cer_reports/                          # Všechny lokální reporty
├── vet_28536495_2025-12-09_14-30.html
├── screen_2025-12-09_14-35.html
└── audit_28536495_2025-12-09_14-40.html
```

---

## 🎯 Shrnutí

**Pro prověření dodavatele:**
```bash
./bin/cer_upload vet 28536495
```

**Pro zobrazení výsledků:**
```
https://prismatic-prod.fly.dev/cer/results
```

**Hotovo!** 🎉

---

*Vytvořeno: 2025-12-09*
*Pro otázky: Zkontrolujte error zprávy nebo konzultujte dokumentaci*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

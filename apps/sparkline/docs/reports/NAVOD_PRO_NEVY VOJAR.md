# 🎯 NÁVOD PRO NEVÝVOJÁŘE: Jak získat výsledek analýzy

**Tento návod je pro lidi, kteří NEJSOU programátoři.**

Dostanete finální JSON soubor s výsledkem analýzy - stačí zkopírovat a spustit příkazy níže.

---

## ✅ RYCHLÝ START (3 kroky)

### Krok 1: Otevřete terminál

**Na Macu:**
1. Stiskněte `Command + Mezerník`
2. Napište "Terminal"
3. Stiskněte Enter

**Na Windows:**
1. Stiskněte `Windows + R`
2. Napište "cmd"
3. Stiskněte Enter

### Krok 2: Přejděte do správné složky

Zkopírujte tento příkaz a vložte do terminálu (pravé tlačítko → Vložit):

```bash
cd /Users/linhnguyen/dev/prismatic-platform/sparkline
```

Stiskněte Enter.

### Krok 3: Spusťte skript

**DŮLEŽITÉ:** Nahraďte tyto hodnoty svými údaji:

- `vase@email.cz` → Váš email do systému
- `vase-heslo` → Vaše heslo
- `Text k analýze` → Text, který chcete analyzovat

---

## 📋 PŘÍKAZY PRO ZKOPÍROVÁNÍ

### Pro PRODUKČNÍ prostředí (sparkline.fly.dev)

```bash
BASE_URL=https://sparkline.fly.dev \
  EMAIL="vase@email.cz" \
  PASSWORD="vase-heslo" \
  TEXT="Text k analýze" \
  ./scripts/fetch_analysis_output.sh
```

**Co to udělá:**
1. Přihlásí se s vaším emailem a heslem
2. Vytvoří analýzu
3. Počká, až se analýza dokončí
4. Uloží výsledek do souboru `out/prod_final.json`

---

### Pro TESTOVACÍ prostředí (api.viral.expert)

```bash
BASE_URL=https://api.viral.expert \
  EMAIL="vase@email.cz" \
  PASSWORD="vase-heslo" \
  TEXT="Text k analýze" \
  ./scripts/fetch_analysis_output.sh
```

**Co to udělá:**
- Stejné jako produkční, ale výsledek uloží do `out/staging_final.json`

---

## 🖼️ BONUS: Analýza s obrázkem

Pokud chcete analyzovat obrázek, přidejte cestu k souboru:

```bash
BASE_URL=https://sparkline.fly.dev \
  EMAIL="vase@email.cz" \
  PASSWORD="vase-heslo" \
  TEXT="Prosím analyzujte tento obrázek" \
  IMAGE_PATH="/cesta/k/obrazku.jpg" \
  ./scripts/fetch_analysis_output.sh
```

---

## 📁 KDE NAJDU VÝSLEDKY?

Po spuštění skriptu najdete soubory v:

```
sparkline/out/
├── prod_final.json         ← HLAVNÍ VÝSLEDEK (produkce)
├── staging_final.json      ← HLAVNÍ VÝSLEDEK (test)
├── prod_create.json        ← Odpověď při vytvoření (produkce)
└── staging_create.json     ← Odpověď při vytvoření (test)
```

**Soubor, který potřebujete:** `out/prod_final.json` nebo `out/staging_final.json`

---

## 🎨 CO UVIDÍTE V TERMINÁLU

Když skript běží, uvidíte:

```
🔍 Discovering API endpoints from OpenAPI...
✅ Login endpoint: /api/v1/auth/login
✅ Create endpoint: /api/v1/analyze_jwt

🔐 Logging in...
✅ Logged in successfully!
✅ JWT token obtained
✅ Workspace ID: abc123def456

📝 Creating analysis...
✅ Analysis created! ID: 789xyz
📊 Permalink: https://sparkline.fly.dev/api/v1/analyses/789xyz

⏳ Polling for results...
⏱️  Attempt 1/30 - Status: pending
⏱️  Attempt 2/30 - Status: pending
✅ Analysis complete! Status: completed

💾 Saving final result to out/prod_final.json
✅ Done! Check out/prod_final.json for the result.
```

---

## ❌ CO DĚLAT, KDYŽ TO NEFUNGUJE?

### Chyba: "Permission denied"

**Řešení:** Udělte skriptu oprávnění ke spuštění:

```bash
chmod +x scripts/fetch_analysis_output.sh
```

Pak zkuste příkaz znovu.

---

### Chyba: "curl: command not found"

**Řešení na Macu:**

```bash
brew install curl jq
```

**Řešení na Windows:**
1. Stáhněte Git Bash: https://git-scm.com/download/win
2. Používejte Git Bash místo cmd

---

### Chyba: "Login failed"

**Možné příčiny:**
- ❌ Špatný email nebo heslo
- ❌ Chybí uvozovky kolem hesla (pokud obsahuje speciální znaky)

**Řešení:**
Zkontrolujte email a heslo. Ujistěte se, že jsou v uvozovkách:

```bash
EMAIL="spravny@email.cz"
PASSWORD="spravne-heslo"
```

---

### Chyba: "Analysis timed out"

**Co to znamená:** Analýza trvá déle než 60 sekund.

**Řešení:**
- Skript automaticky uloží poslední stav do souboru
- Můžete zkontrolovat `out/prod_create.json` a najít URL pro ruční kontrolu

---

## 📞 CO POSLAT TÝMU?

Pokud potřebujete poslat výsledky týmu:

**Přiložte tento soubor:**
- `out/prod_final.json` (produkční výsledek)
- NEBO `out/staging_final.json` (testovací výsledek)

**Jak poslat:**
1. Najděte soubor v `sparkline/out/`
2. Pravé tlačítko → Poslat → Email
3. Nebo ho přetáhněte do emailu

---

## 🆘 NEJČASTĚJŠÍ DOTAZY

### Otázka: "Musím být programátor?"
**Odpověď:** NE! Stačí zkopírovat příkazy a nahradit email/heslo/text.

### Otázka: "Kolikrát můžu skript spustit?"
**Odpověď:** Kolikrát chcete! Každé spuštění vytvoří novou analýzu.

### Otázka: "Jak dlouho to trvá?"
**Odpověď:** Většinou 5-15 sekund. Maximum 60 sekund.

### Otázka: "Co když zapomenu změnit email/heslo?"
**Odpověď:** Skript selže s chybou "Login failed". Stačí opravit a spustit znovu.

---

## ✅ KONTROLNÍ SEZNAM

Před spuštěním zkontrolujte:

- [ ] Jsem ve správné složce (`cd /Users/linhnguyen/dev/prismatic-platform/sparkline`)
- [ ] Změnil jsem `vase@email.cz` na můj skutečný email
- [ ] Změnil jsem `vase-heslo` na moje skutečné heslo
- [ ] Změnil jsem `Text k analýze` na text, který chci analyzovat
- [ ] Zkopíroval jsem CELÝ příkaz (všechny řádky včetně `\`)

---

## 🎯 PŘÍKLAD: Krok za krokem

**Situace:** Chci analyzovat text "Jak zvýšit engagement na Instagramu?" v produkci.

**Krok 1:** Otevřu terminál

**Krok 2:** Přejdu do složky:
```bash
cd /Users/linhnguyen/dev/prismatic-platform/sparkline
```

**Krok 3:** Spustím (s MÝMI údaji):
```bash
BASE_URL=https://sparkline.fly.dev \
  EMAIL="jan.novak@firma.cz" \
  PASSWORD="MojeHeslo123!" \
  TEXT="Jak zvýšit engagement na Instagramu?" \
  ./scripts/fetch_analysis_output.sh
```

**Krok 4:** Počkám 10 sekund

**Krok 5:** Najdu výsledek v `out/prod_final.json`

**Hotovo!** 🎉

---

## 📧 KONTAKT NA PODPORU

Pokud vám to opravdu nefunguje, pošlete týmu:

1. Celou zprávu z terminálu (zkopírujte všechno)
2. Uveďte, jaký příkaz jste spustili (BEZ hesla!)
3. Napište, na kterém kroku to selhalo

**Email:** support@sparkline.dev (příklad - nahraďte správným)

---

**Vytvořeno:** 2026-01-16
**Verze:** 1.0
**Pro:** Nevývojáře a netechnické uživatele

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

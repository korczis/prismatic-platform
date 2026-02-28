# 🚨 EMERGENCY BACKUP & RECOVERY SYSTEM

**ÚČEL**: Kompletní záloha Sparkline aplikace pro případ ztráty přístupu k Prismatic Platform

## 📋 CO OBSAHUJE ZÁLOHA

### ✅ Kompletní Kód
- Celý Sparkline projekt (Phoenix/Elixir aplikace)
- Všechny konfigurace (Fly.io, databáze, SSL)
- Historie verzí (Git historie)
- Dokumentace a README soubory

### ✅ Deployment Konfigurace
- Fly.io nastavení (`fly.toml`)
- Databázové připojení
- SSL certifikáty a konfigurace
- Environment variables

### ✅ Automatické Skripty
- Jednoklikové nasazení
- Automatická obnova databáze
- Skripty pro spuštění v novém prostředí

## 🚀 JAK OBNOVIT APLIKACI (krok za krokem)

### Krok 1: Stáhnout zálohu
```bash
# Stáhnout z GitLabu (váš vlastní repositář)
git clone https://gitlab.com/VAŠE_GITLAB_USERNAME/sparkline-backup.git
cd sparkline-backup
```

### Krok 2: Spustit automatickou obnovu
```bash
# Spustit jednoklikový skript
./RESTORE_SPARKLINE.sh
```

### Krok 3: Nastavit Fly.io (pokud potřebujete)
```bash
# Přihlásit se do Fly.io
flyctl auth login

# Nasadit aplikaci
flyctl deploy
```

## 📞 POMOC
Pokud máte problém, kontaktujte:
- E-mail: [VÁŠ EMAIL]
- GitLab Issues: https://gitlab.com/VAŠE_GITLAB_USERNAME/sparkline-backup/issues

## 📅 POSLEDNÍ AKTUALIZACE
Záloha vytvořena: $(date '+%Y-%m-%d %H:%M:%S')
Verze aplikace: $(git describe --tags --always 2>/dev/null || echo "latest")

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)

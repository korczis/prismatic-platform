#!/bin/bash

# 🚨 SPARKLINE EMERGENCY BACKUP CREATOR
# Vytvoří kompletní zálohu Sparkline aplikace

set -e  # Ukončit při první chybě

echo "🚨 SPARKLINE EMERGENCY BACKUP CREATOR"
echo "======================================"
echo ""

# Barevné výstupy
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Funkce pro barevný výstup
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[ÚSPĚCH]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[VAROVÁNÍ]${NC} $1"
}

print_error() {
    echo -e "${RED}[CHYBA]${NC} $1"
}

# Kontrola že jsme ve správném adresáři
if [[ ! -d "sparkline" ]]; then
    print_error "Nejste ve správném adresáři! Spusťte skript z /Users/linhnguyen/dev/prismatic-platform/"
    exit 1
fi

# Vytvoření záložního adresáře
BACKUP_DATE=$(date '+%Y%m%d_%H%M%S')
BACKUP_DIR="SPARKLINE_BACKUP_${BACKUP_DATE}"

print_status "Vytvářím záložní adresář: ${BACKUP_DIR}"
mkdir -p "${BACKUP_DIR}"

# 1. KOPÍROVÁNÍ CELÉHO SPARKLINE PROJEKTU
print_status "📁 Kopíruji kompletní Sparkline projekt..."
cp -r sparkline/ "${BACKUP_DIR}/"
print_success "Sparkline projekt zkopírován"

# 2. KOPÍROVÁNÍ DŮLEŽITÝCH KONFIGURAČNÍCH SOUBORŮ
print_status "⚙️ Kopíruji konfigurační soubory..."

# Kopírování root konfigurace (pokud existuje)
for file in .envrc .env docker-compose.yml Dockerfile; do
    if [[ -f "$file" ]]; then
        cp "$file" "${BACKUP_DIR}/"
        print_success "Zkopírován: $file"
    fi
done

# 3. EXPORT GIT HISTORIE
print_status "📝 Exportuji Git historii..."
cd sparkline
git log --oneline -50 > "../${BACKUP_DIR}/GIT_HISTORY.txt"
git status > "../${BACKUP_DIR}/GIT_STATUS.txt"
git branch -a > "../${BACKUP_DIR}/GIT_BRANCHES.txt"
cd ..
print_success "Git historie exportována"

# 4. KOPÍROVÁNÍ FLY.IO SECRETS (bez citlivých dat)
print_status "🔐 Exportuji Fly.io konfiguraci..."
cd sparkline
if command -v flyctl &> /dev/null; then
    flyctl status -a sparkline > "../${BACKUP_DIR}/FLY_STATUS.txt" 2>/dev/null || true
    flyctl info -a sparkline > "../${BACKUP_DIR}/FLY_INFO.txt" 2>/dev/null || true
    echo "# Fly.io secrets (BEZ HODNOT - pouze názvy)" > "../${BACKUP_DIR}/FLY_SECRETS.txt"
    flyctl secrets list -a sparkline >> "../${BACKUP_DIR}/FLY_SECRETS.txt" 2>/dev/null || true
    print_success "Fly.io konfigurace exportována"
else
    print_warning "Flyctl není nainstalován, přeskakuji Fly.io export"
fi
cd ..

# 5. VYTVOŘENÍ JEDNODUCHÝCH RECOVERY SKRIPTŮ
print_status "🛠️ Vytvářím recovery skripty..."

# Recovery skript
cat > "${BACKUP_DIR}/RESTORE_SPARKLINE.sh" << 'EOF'
#!/bin/bash

echo "🔧 SPARKLINE RECOVERY SCRIPT"
echo "============================"
echo ""

# Kontrola požadavků
echo "📋 Kontroluji požadavky..."
command -v elixir >/dev/null 2>&1 || { echo "❌ Elixir není nainstalován"; exit 1; }
command -v mix >/dev/null 2>&1 || { echo "❌ Mix není nainstalován"; exit 1; }
echo "✅ Elixir/Mix OK"

# Přesun do adresáře aplikace
cd sparkline || { echo "❌ Adresář sparkline neexistuje"; exit 1; }

echo ""
echo "📦 Instaluji závislosti..."
mix deps.get || { echo "❌ Chyba při instalaci závislostí"; exit 1; }

echo ""
echo "🔨 Kompiluji aplikaci..."
mix compile || { echo "❌ Chyba při kompilaci"; exit 1; }

echo ""
echo "✅ SPARKLINE ÚSPĚŠNĚ OBNOVEN!"
echo ""
echo "🚀 Pro spuštění aplikace:"
echo "   cd sparkline"
echo "   mix phx.server"
echo ""
echo "🌐 Aplikace bude dostupná na: http://localhost:4000"
echo ""
EOF

chmod +x "${BACKUP_DIR}/RESTORE_SPARKLINE.sh"

# Fly.io deployment skript
cat > "${BACKUP_DIR}/DEPLOY_TO_FLY.sh" << 'EOF'
#!/bin/bash

echo "🚁 FLY.IO DEPLOYMENT SCRIPT"
echo "==========================="
echo ""

# Kontrola Flyctl
command -v flyctl >/dev/null 2>&1 || {
    echo "❌ Flyctl není nainstalován"
    echo "📥 Nainstalujte: https://fly.io/docs/getting-started/installing-flyctl/"
    exit 1
}

echo "✅ Flyctl OK"
echo ""

# Přihlášení do Fly.io
echo "🔐 Přihlašte se do Fly.io:"
flyctl auth login

# Přesun do aplikace
cd sparkline || { echo "❌ Adresář sparkline neexistuje"; exit 1; }

echo ""
echo "🚀 Nasazuji aplikaci na Fly.io..."
flyctl deploy || { echo "❌ Chyba při nasazování"; exit 1; }

echo ""
echo "✅ APLIKACE ÚSPĚŠNĚ NASAZENA!"
echo ""
echo "🌐 Zkontrolujte stav: flyctl status -a sparkline"
echo "📊 Logy: flyctl logs -a sparkline"
echo ""
EOF

chmod +x "${BACKUP_DIR}/DEPLOY_TO_FLY.sh"

# 6. VYTVOŘENÍ INFORMAČNÍHO SOUBORU
print_status "📄 Vytvářím informační soubory..."

cat > "${BACKUP_DIR}/BACKUP_INFO.txt" << EOF
SPARKLINE EMERGENCY BACKUP
==========================

Datum zálohy: $(date)
Vytvořeno z: $(pwd)
Git commit: $(cd sparkline && git rev-parse HEAD 2>/dev/null || echo "unknown")
Git branch: $(cd sparkline && git branch --show-current 2>/dev/null || echo "unknown")

OBSAH ZÁLOHY:
=============
✅ sparkline/           - Kompletní aplikace
✅ fly.toml             - Fly.io konfigurace
✅ config/              - Všechny konfigurační soubory
✅ lib/                 - Zdrojový kód aplikace
✅ priv/                - Databázové migrace
✅ test/                - Testy
✅ mix.exs              - Elixir dependencies
✅ Dockerfile           - Docker konfigurace
✅ RESTORE_SPARKLINE.sh - Skript pro obnovu
✅ DEPLOY_TO_FLY.sh     - Skript pro nasazení
✅ GIT_HISTORY.txt      - Historie změn
✅ FLY_STATUS.txt       - Fly.io stav

OBNOVA APLIKACE:
===============
1. Rozbalte tuto zálohu
2. Spusťte: ./RESTORE_SPARKLINE.sh
3. Pro nasazení: ./DEPLOY_TO_FLY.sh

POŽADAVKY:
==========
- Elixir 1.15+
- Phoenix Framework
- PostgreSQL (pro lokální vývoj)
- Fly.io account (pro nasazení)

KONTAKT:
========
Tento backup vytvořil: Claude (Anthropic)
Datum: $(date)
EOF

print_success "Informační soubory vytvořeny"

# 7. VYTVOŘENÍ KOMPRIMOVANÉ ZÁLOHY
print_status "📦 Vytvářím komprimovanou zálohu..."
tar -czf "${BACKUP_DIR}.tar.gz" "${BACKUP_DIR}/"
print_success "Komprimovaná záloha: ${BACKUP_DIR}.tar.gz"

# 8. FINÁLNÍ SOUHRN
echo ""
echo "🎉 ZÁLOHA ÚSPĚŠNĚ VYTVOŘENA!"
echo "============================"
echo ""
print_success "📁 Adresář: ${BACKUP_DIR}/"
print_success "📦 Archiv: ${BACKUP_DIR}.tar.gz"
echo ""
echo "📋 CO DĚLAT DÁLE:"
echo "1. 📤 Nahrajte zálohu na váš GitLab"
echo "2. 💾 Uložte si kopii na externí disk"
echo "3. ☁️  Uložte do cloudu (Google Drive, Dropbox...)"
echo ""
echo "🔄 OBNOVA:"
echo "1. Rozbalte zálohu v novém místě"
echo "2. Spusťte ./RESTORE_SPARKLINE.sh"
echo ""
print_warning "⚠️  DŮLEŽITÉ: Pravidelně aktualizujte zálohu!"
echo ""
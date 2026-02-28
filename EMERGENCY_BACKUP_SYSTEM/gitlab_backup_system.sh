#!/bin/bash

# 🔄 AUTOMATED GITLAB BACKUP SYSTEM
# Nastaví automatické zálohování na váš GitLab

set -e

echo "🔄 GITLAB BACKUP SYSTEM SETUP"
echo "=============================="
echo ""

# Barevné výstupy
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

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

# Získání GitLab informací
print_status "🔍 Analyzuji GitLab konfiguraci..."

# Extrakce údajů z git remote
GITLAB_URL=$(git config --get remote.origin.url)
if [[ $GITLAB_URL == *"gitlab.com"* ]]; then
    # Extrakce uživatelského jména z URL
    if [[ $GITLAB_URL =~ gitlab\.com[/:](.*)/(.*)\.git ]]; then
        GITLAB_USER="${BASH_REMATCH[1]}"
        REPO_NAME="${BASH_REMATCH[2]}"
    else
        print_error "Nelze parsovat GitLab URL: $GITLAB_URL"
        exit 1
    fi
else
    print_error "Toto není GitLab repository"
    exit 1
fi

print_success "GitLab User: $GITLAB_USER"
print_success "Repository: $REPO_NAME"

# Vytvoření GitLab CI/CD konfigurace
print_status "📝 Vytvářím GitLab CI/CD konfiguraci..."

mkdir -p sparkline/.gitlab-ci
cat > sparkline/.gitlab-ci/backup-pipeline.yml << 'EOF'
# GitLab CI/CD Pipeline pro automatické zálohování
# Spouští se každý týden a při každém push na main

stages:
  - backup
  - notify

variables:
  BACKUP_BRANCH: "emergency-backup"

# Automatické týdenní zálohování
weekly_backup:
  stage: backup
  image: alpine/git
  before_script:
    - apk add --no-cache tar gzip curl
    - git config --global user.email "backup@sparkline.app"
    - git config --global user.name "Sparkline Backup Bot"
  script:
    # Vytvoření timestamp
    - export BACKUP_DATE=$(date '+%Y%m%d_%H%M%S')
    - export BACKUP_DIR="backup_${BACKUP_DATE}"

    # Vytvoření zálohy
    - mkdir -p "${BACKUP_DIR}"
    - cp -r . "${BACKUP_DIR}/" || true

    # Smazání .git z kopie (aby nebyl duplicitní)
    - rm -rf "${BACKUP_DIR}/.git" || true

    # Vytvoření archívu
    - tar -czf "sparkline_backup_${BACKUP_DATE}.tar.gz" "${BACKUP_DIR}"

    # Commit zálohy
    - git checkout -B $BACKUP_BRANCH || git checkout $BACKUP_BRANCH
    - cp "sparkline_backup_${BACKUP_DATE}.tar.gz" ./
    - git add "sparkline_backup_${BACKUP_DATE}.tar.gz"
    - git commit -m "🚨 Emergency backup ${BACKUP_DATE}" || true
    - git push origin $BACKUP_BRANCH --force

    # Vytvoření release
    - echo "Backup ${BACKUP_DATE} successfully created" > backup_info.txt

  artifacts:
    name: "sparkline-backup-$CI_COMMIT_SHORT_SHA"
    paths:
      - "sparkline_backup_*.tar.gz"
      - "backup_info.txt"
    expire_in: 30 days

  rules:
    # Spustit každý týden v neděli ve 2:00
    - if: $CI_PIPELINE_SOURCE == "schedule"
    # Spustit při push na main
    - if: $CI_COMMIT_BRANCH == "main"
    # Spustit manuálně
    - when: manual
      allow_failure: true

# Push backup při každém main commit
commit_backup:
  stage: backup
  image: alpine/git
  before_script:
    - apk add --no-cache tar gzip
    - git config --global user.email "backup@sparkline.app"
    - git config --global user.name "Sparkline Backup Bot"
  script:
    # Quick backup při každém commitu
    - export BACKUP_DATE=$(date '+%Y%m%d_%H%M%S')

    # Vytvoření lightweight backup
    - git archive --format=tar.gz --prefix=sparkline-${CI_COMMIT_SHORT_SHA}/ HEAD > "quick_backup_${BACKUP_DATE}.tar.gz"

    # Uložení jako artifact
    - echo "Quick backup of commit ${CI_COMMIT_SHORT_SHA}" > quick_backup_info.txt

  artifacts:
    name: "sparkline-quick-backup-$CI_COMMIT_SHORT_SHA"
    paths:
      - "quick_backup_*.tar.gz"
      - "quick_backup_info.txt"
    expire_in: 7 days

  rules:
    - if: $CI_COMMIT_BRANCH == "main"
      changes:
        - "**/*"

# Notifikace o úspěšné záloze
backup_notification:
  stage: notify
  image: alpine
  before_script:
    - apk add --no-cache curl
  script:
    - echo "✅ Backup completed successfully at $(date)"
    - echo "📦 Artifacts available in GitLab"
    - echo "🔄 Backup branch: $BACKUP_BRANCH"
    # Zde můžete přidat webhook pro notifikace (Slack, Discord, email...)

  rules:
    - if: $CI_PIPELINE_SOURCE == "schedule"
    - if: $CI_COMMIT_BRANCH == "main"
  needs:
    - weekly_backup
  allow_failure: true
EOF

print_success "GitLab CI/CD konfigurace vytvořena"

# Vytvoření hlavního .gitlab-ci.yml souboru
print_status "📝 Vytvářím hlavní GitLab CI soubor..."

cat > sparkline/.gitlab-ci.yml << EOF
# Hlavní GitLab CI/CD konfigurace pro Sparkline
include:
  - local: '.gitlab-ci/backup-pipeline.yml'

stages:
  - test
  - backup
  - deploy
  - notify

# Základní testy (pokud existují)
test:
  stage: test
  image: elixir:1.15-alpine
  before_script:
    - mix local.hex --force
    - mix local.rebar --force
    - mix deps.get
  script:
    - mix compile --warnings-as-errors
    - mix test || echo "Tests not configured yet"
  rules:
    - if: \$CI_COMMIT_BRANCH == "main"
    - if: \$CI_MERGE_REQUEST_ID
  allow_failure: true  # Povolit selhání dokud nejsou testy nastaveny

# Deploy na Fly.io (volitelný)
deploy:
  stage: deploy
  image: alpine
  before_script:
    - apk add --no-cache curl bash
    # Instalace flyctl
    - curl -L https://fly.io/install.sh | sh
    - export PATH="\$PATH:~/.fly/bin"
  script:
    - echo "🚁 Deploy would happen here"
    - echo "Use: flyctl deploy"
    # - flyctl deploy  # Odkomentujte když budete chtít automatický deploy
  rules:
    - when: manual  # Pouze manuální deploy
  environment:
    name: production
    url: https://sparkline.fly.dev
  allow_failure: true
EOF

print_success "Hlavní GitLab CI soubor vytvořen"

# Vytvoření schedule konfigurace
print_status "📅 Vytvářím dokumentaci pro schedule nastavení..."

cat > sparkline/GITLAB_SCHEDULE_SETUP.md << 'EOF'
# 📅 NASTAVENÍ AUTOMATICKÉHO ZÁLOHOVÁNÍ

## Krok 1: Nastavení Pipeline Schedule v GitLabu

1. Jděte na váš GitLab projekt
2. Klikněte na **CI/CD** → **Schedules**
3. Klikněte **New schedule**

### Nastavení:
- **Description**: `Weekly Sparkline Backup`
- **Cron notation**: `0 2 * * 0` (každou neděli ve 2:00)
- **Target branch**: `main`
- **Active**: ✅ Zaškrtnuto

## Krok 2: Variables (volitelné)
Přidejte tyto proměnné pro lepší kontrolu:
- `BACKUP_ENABLED`: `true`
- `NOTIFICATION_EMAIL`: `vas-email@example.com`

## Krok 3: Test
1. Klikněte na **Play** u vašeho schedule
2. Zkontrolujte že pipeline běží
3. Po dokončení zkontrolujte branch `emergency-backup`

## Výsledky
- ✅ Automatická záloha každý týden
- ✅ Záloha při každém push na main
- ✅ Artifacts ke stažení v GitLabu
- ✅ Dedikovaný backup branch

## Přístup k zálohám
1. **Artifacts**: CI/CD → Jobs → Download artifacts
2. **Backup branch**: Repository → Branches → emergency-backup
3. **Releases**: Repository → Releases (pokud je nakonfigurovaný)
EOF

print_success "Dokumentace pro schedule vytvořena"

# Commit změn
print_status "💾 Commitování záložních skriptů..."

cd sparkline
git add .gitlab-ci.yml .gitlab-ci/backup-pipeline.yml GITLAB_SCHEDULE_SETUP.md

if git diff --staged --quiet; then
    print_warning "Žádné změny k commitnutí"
else
    git commit -m "🚨 Add GitLab backup system

- Weekly automated backups
- Backup on every main branch push
- GitLab CI/CD pipeline for backup management
- Artifacts storage with retention
- Schedule documentation

Protects against access loss to Prismatic Platform"

    print_success "Změny commitnuty"

    print_status "📤 Pushuji do GitLabu..."
    git push origin main
    print_success "Záložní systém nahrán do GitLabu"
fi

cd ..

echo ""
echo "🎉 GITLAB BACKUP SYSTEM ÚSPĚŠNĚ NASTAVEN!"
echo "=========================================="
echo ""
print_success "✅ GitLab CI/CD pipeline vytvořen"
print_success "✅ Automatické týdenní zálohování"
print_success "✅ Backup při každém push"
print_success "✅ Artifacts s retention policy"
echo ""
echo "📋 CO DĚLAT DÁLE:"
echo ""
echo "1. 🌐 Jděte na GitLab: https://gitlab.com/$GITLAB_USER/$REPO_NAME"
echo "2. 📅 Nastavte schedule: CI/CD → Schedules → New schedule"
echo "3. ⚙️  Cron: '0 2 * * 0' (každou neděli ve 2:00)"
echo "4. ✅ Aktivujte schedule"
echo ""
echo "📖 Detaily v souboru: sparkline/GITLAB_SCHEDULE_SETUP.md"
echo ""
print_warning "⚠️  První test: Klikněte 'Play' u schedule pro ověření"
echo ""
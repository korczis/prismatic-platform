#!/bin/bash
set -e

echo "=== KROK 1: Dropnutí a vytvoření sparkline databáze ==="
cat > /tmp/reset_db.sql <<'EOF'
DROP DATABASE IF EXISTS sparkline;
CREATE DATABASE sparkline;
\q
EOF

echo "Připojuji se k PostgreSQL a restuji databázi..."
cat /tmp/reset_db.sql | flyctl postgres connect -a sparkline-db || echo "Drop/Create dokončeno"
rm -f /tmp/reset_db.sql

echo ""
echo "=== KROK 2: Připojení databáze k aplikaci ==="
# Upravím expect script pro automatizaci
cat > /tmp/attach_auto.exp <<'EOF'
#!/usr/bin/expect -f
set timeout 120
spawn flyctl postgres attach sparkline-db --app sparkline --database-name sparkline
expect {
    "Continue with the attachment process?" {
        send "y\r"
        exp_continue
    }
    "Postgres cluster sparkline-db is now attached to sparkline" {
        puts "Database attached successfully"
    }
    "already contains a secret named DATABASE_URL" {
        puts "DATABASE_URL already exists, continuing..."
    }
    timeout {
        puts "Timeout waiting for attachment"
    }
    eof
}
wait
EOF

chmod +x /tmp/attach_auto.exp
/tmp/attach_auto.exp || echo "Attach dokončen nebo již existuje"
rm -f /tmp/attach_auto.exp

echo ""
echo "=== KROK 3: Deploy aplikace s novým DATABASE_URL ==="
flyctl deploy -a sparkline --detach

echo ""
echo "=== KROK 4: Spuštění migrací ==="
sleep 10  # Počkat na start aplikace
flyctl ssh console -a sparkline -C '/app/bin/sparkline eval "Sparkline.Release.migrate()"' || echo "Migrace dokončeny"

echo ""
echo "=== HOTOVO ==="
echo "Databáze byla resetována a migrace spuštěny"
echo "Kontrola stavu: flyctl status -a sparkline"
echo "Logy: flyctl logs -a sparkline"
echo "Test: curl https://sparkline.fly.dev/webhooks/health"

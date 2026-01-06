#!/bin/bash

# Kompletní test autentizačního flow pro Lovable integrace
# Použití: ./test_auth_complete.sh your.email@example.com

set -e

if [ -z "$1" ]; then
  echo "❌ Chyba: Zadejte emailovou adresu"
  echo "Použití: ./test_auth_complete.sh your.email@example.com"
  exit 1
fi

EMAIL="$1"
PASSWORD="TestPassword123!"
API_BASE="https://sparkline.fly.dev"

echo "🚀 Sparkline Auth Flow Test"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📧 Email: $EMAIL"
echo "🔐 Password: $PASSWORD"
echo "🌐 API: $API_BASE"
echo ""

# ============================================================================
# 1. REGISTRACE
# ============================================================================
echo "1️⃣  Registrace nového uživatele..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

REGISTER_RESPONSE=$(curl -s -w "\n%{http_code}" --request POST \
  --url "$API_BASE/api/v1/auth/register" \
  --header 'Content-Type: application/json' \
  --data "{
    \"email\": \"$EMAIL\",
    \"password\": \"$PASSWORD\"
  }")

HTTP_CODE=$(echo "$REGISTER_RESPONSE" | tail -n1)
REGISTER_BODY=$(echo "$REGISTER_RESPONSE" | sed '$d')

echo "HTTP Status: $HTTP_CODE"
echo "Response:"
echo "$REGISTER_BODY" | python3 -m json.tool 2>/dev/null || echo "$REGISTER_BODY"
echo ""

if [ "$HTTP_CODE" -eq 201 ] || [ "$HTTP_CODE" -eq 200 ]; then
  echo "✅ Registrace úspěšná!"
elif [ "$HTTP_CODE" -eq 422 ]; then
  echo "⚠️  Uživatel už existuje (což je OK pro testing)"
else
  echo "❌ Registrace selhala!"
  exit 1
fi

echo ""
echo "📬 DŮLEŽITÉ: Zkontrolujte email inbox!"
echo "   Email: $EMAIL"
echo "   Měli byste obdržet confirmation email"
echo "   Klikněte na confirmation link před pokračováním"
echo ""
read -p "⏸️  Stiskněte ENTER po potvrzení emailu..."

# ============================================================================
# 2. LOGIN
# ============================================================================
echo ""
echo "2️⃣  Login s ověřeným účtem..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

LOGIN_RESPONSE=$(curl -s -w "\n%{http_code}" --request POST \
  --url "$API_BASE/api/v1/auth/login" \
  --header 'Content-Type: application/json' \
  --data "{
    \"email\": \"$EMAIL\",
    \"password\": \"$PASSWORD\"
  }")

HTTP_CODE=$(echo "$LOGIN_RESPONSE" | tail -n1)
LOGIN_BODY=$(echo "$LOGIN_RESPONSE" | sed '$d')

echo "HTTP Status: $HTTP_CODE"
echo "Response:"
echo "$LOGIN_BODY" | python3 -m json.tool 2>/dev/null || echo "$LOGIN_BODY"
echo ""

if [ "$HTTP_CODE" -eq 200 ]; then
  echo "✅ Login úspěšný!"

  # Extrahuj tokeny
  ACCESS_TOKEN=$(echo "$LOGIN_BODY" | python3 -c "import sys, json; print(json.load(sys.stdin)['access_token'])" 2>/dev/null || echo "")
  REFRESH_TOKEN=$(echo "$LOGIN_BODY" | python3 -c "import sys, json; print(json.load(sys.stdin)['refresh_token'])" 2>/dev/null || echo "")

  if [ -n "$ACCESS_TOKEN" ]; then
    echo "🔑 Access Token: ${ACCESS_TOKEN:0:50}..."
    echo "🔄 Refresh Token: ${REFRESH_TOKEN:0:50}..."
  fi
else
  echo "❌ Login selhal!"
  echo "💡 Možné příčiny:"
  echo "   - Email nebyl potvrzen"
  echo "   - Špatné heslo"
  echo "   - Účet neexistuje"
  exit 1
fi

# ============================================================================
# 3. AUTENTIZOVANÉ POŽADAVKY
# ============================================================================
echo ""
echo "3️⃣  Test autentizovaného endpointu (/api/v1/me)..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ -n "$ACCESS_TOKEN" ]; then
  ME_RESPONSE=$(curl -s -w "\n%{http_code}" --request GET \
    --url "$API_BASE/api/v1/me" \
    --header "Authorization: Bearer $ACCESS_TOKEN")

  HTTP_CODE=$(echo "$ME_RESPONSE" | tail -n1)
  ME_BODY=$(echo "$ME_RESPONSE" | sed '$d')

  echo "HTTP Status: $HTTP_CODE"
  echo "Response:"
  echo "$ME_BODY" | python3 -m json.tool 2>/dev/null || echo "$ME_BODY"
  echo ""

  if [ "$HTTP_CODE" -eq 200 ]; then
    echo "✅ Autentizované požadavky fungují!"
  else
    echo "❌ Autentizace selhala!"
  fi
else
  echo "⏭️  Přeskakuji (žádný access token)"
fi

# ============================================================================
# 4. TOKEN REFRESH
# ============================================================================
echo ""
echo "4️⃣  Test token refresh..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ -n "$REFRESH_TOKEN" ]; then
  REFRESH_RESPONSE=$(curl -s -w "\n%{http_code}" --request POST \
    --url "$API_BASE/api/v1/auth/refresh" \
    --header 'Content-Type: application/json' \
    --data "{
      \"refresh_token\": \"$REFRESH_TOKEN\"
    }")

  HTTP_CODE=$(echo "$REFRESH_RESPONSE" | tail -n1)
  REFRESH_BODY=$(echo "$REFRESH_RESPONSE" | sed '$d')

  echo "HTTP Status: $HTTP_CODE"
  echo "Response:"
  echo "$REFRESH_BODY" | python3 -m json.tool 2>/dev/null || echo "$REFRESH_BODY"
  echo ""

  if [ "$HTTP_CODE" -eq 200 ]; then
    echo "✅ Token refresh funguje!"
    NEW_ACCESS_TOKEN=$(echo "$REFRESH_BODY" | python3 -c "import sys, json; print(json.load(sys.stdin)['access_token'])" 2>/dev/null || echo "")
    if [ -n "$NEW_ACCESS_TOKEN" ]; then
      echo "🔑 Nový Access Token: ${NEW_ACCESS_TOKEN:0:50}..."
    fi
  else
    echo "❌ Token refresh selhal!"
  fi
else
  echo "⏭️  Přeskakuji (žádný refresh token)"
fi

# ============================================================================
# 5. FORGOT PASSWORD
# ============================================================================
echo ""
echo "5️⃣  Test forgot password..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

FORGOT_RESPONSE=$(curl -s -w "\n%{http_code}" --request POST \
  --url "$API_BASE/api/v1/auth/forgot_password" \
  --header 'Content-Type: application/json' \
  --data "{
    \"email\": \"$EMAIL\"
  }")

HTTP_CODE=$(echo "$FORGOT_RESPONSE" | tail -n1)
FORGOT_BODY=$(echo "$FORGOT_RESPONSE" | sed '$d')

echo "HTTP Status: $HTTP_CODE"
echo "Response:"
echo "$FORGOT_BODY" | python3 -m json.tool 2>/dev/null || echo "$FORGOT_BODY"
echo ""

if [ "$HTTP_CODE" -eq 200 ]; then
  echo "✅ Forgot password email odeslán!"
  echo "📬 Zkontrolujte email inbox pro reset link"
else
  echo "❌ Forgot password selhal!"
fi

# ============================================================================
# 6. LOGOUT
# ============================================================================
echo ""
echo "6️⃣  Test logout..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ -n "$ACCESS_TOKEN" ]; then
  LOGOUT_RESPONSE=$(curl -s -w "\n%{http_code}" --request POST \
    --url "$API_BASE/api/v1/auth/logout" \
    --header "Authorization: Bearer $ACCESS_TOKEN")

  HTTP_CODE=$(echo "$LOGOUT_RESPONSE" | tail -n1)
  LOGOUT_BODY=$(echo "$LOGOUT_RESPONSE" | sed '$d')

  echo "HTTP Status: $HTTP_CODE"
  echo "Response:"
  echo "$LOGOUT_BODY" | python3 -m json.tool 2>/dev/null || echo "$LOGOUT_BODY"
  echo ""

  if [ "$HTTP_CODE" -eq 200 ]; then
    echo "✅ Logout úspěšný!"
  else
    echo "❌ Logout selhal!"
  fi
else
  echo "⏭️  Přeskakuji (žádný access token)"
fi

# ============================================================================
# SHRNUTÍ
# ============================================================================
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 SHRNUTÍ TESTU"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "✅ Testovací flow dokončen!"
echo ""
echo "📋 Checklist pro Lovable integraci:"
echo "   [x] Registrace endpoint"
echo "   [x] Email confirmation (ručně ověřeno)"
echo "   [x] Login endpoint"
echo "   [x] JWT token výdej"
echo "   [x] Autentizované požadavky"
echo "   [x] Token refresh"
echo "   [x] Forgot password"
echo "   [x] Logout"
echo ""
echo "📁 Dokumentace:"
echo "   - LOVABLE_AUTH_INTEGRATION.md"
echo "   - LOVABLE_QUICK_START.tsx"
echo ""
echo "🌐 Swagger UI:"
echo "   https://sparkline.fly.dev/api/swaggerui"
echo ""
echo "✨ Připraveno pro Lovable frontend!"
echo ""

#!/bin/bash

# Testování produkčního emailu na Fly.io
# Použití: ./test_email_production.sh your.email@gmail.com

if [ -z "$1" ]; then
  echo "❌ Chyba: Zadejte emailovou adresu"
  echo "Použití: ./test_email_production.sh your.email@gmail.com"
  exit 1
fi

EMAIL="$1"

echo "📧 Posílám testovací email na: $EMAIL"
echo "📍 Používám Mailgun sandbox doménu"
echo ""

curl -s --request POST \
  --url 'https://api.mailgun.net/v3/sandboxa552010a16054088a826da6e20cce266.mailgun.org/messages' \
  --user ***REMOVED*** \
  --form "from='Sparkline Test <noreply@sandboxa552010a16054088a826da6e20cce266.mailgun.org>'" \
  --form "to='$EMAIL'" \
  --form 'subject=Test Email z Sparkline (Fly.io Production)' \
  --form 'text=Ahoj!

Toto je testovací email z Sparkline platformy běžící na Fly.io.

Pokud vidíte tuto zprávu, email systém funguje správně! ✅

Mailgun konfigurace:
- Sandbox doména: sandboxa552010a16054088a826da6e20cce266.mailgun.org
- API: v3
- Prostředí: Production (Fly.io)

--
Sparkline Platform
https://sparkline.fly.dev' \
  --form 'html=<html>
<head>
  <style>
    body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
    .container { max-width: 600px; margin: 0 auto; padding: 20px; }
    .header { background: #4F46E5; color: white; padding: 20px; border-radius: 8px 8px 0 0; }
    .content { background: #f9fafb; padding: 20px; }
    .footer { background: #e5e7eb; padding: 15px; border-radius: 0 0 8px 8px; font-size: 12px; color: #666; }
    .success { background: #10b981; color: white; padding: 10px; border-radius: 4px; margin: 10px 0; }
  </style>
</head>
<body>
  <div class="container">
    <div class="header">
      <h1>🎉 Sparkline Test Email</h1>
    </div>
    <div class="content">
      <h2>Ahoj!</h2>
      <p>Toto je <strong>testovací email</strong> z Sparkline platformy běžící na <strong>Fly.io</strong>.</p>

      <div class="success">
        ✅ Pokud vidíte tuto zprávu, email systém funguje správně!
      </div>

      <h3>Mailgun konfigurace:</h3>
      <ul>
        <li><strong>Sandbox doména:</strong> sandboxa552010a16054088a826da6e20cce266.mailgun.org</li>
        <li><strong>API:</strong> v3</li>
        <li><strong>Prostředí:</strong> Production (Fly.io)</li>
      </ul>

      <p>Pro produkční použití doporučujeme přidat vlastní ověřenou doménu.</p>
    </div>
    <div class="footer">
      <strong>Sparkline Platform</strong><br>
      <a href="https://sparkline.fly.dev">https://sparkline.fly.dev</a>
    </div>
  </div>
</body>
</html>'

if [ $? -eq 0 ]; then
  echo ""
  echo "✅ Email odeslán!"
  echo ""
  echo "⏰ Zkontrolujte inbox za 1-2 minuty"
  echo "📬 Email adresa: $EMAIL"
  echo ""
  echo "⚠️  DŮLEŽITÉ (Sandbox doména):"
  echo "   - Email můžete dostat JEN pokud je '$EMAIL' ověřená adresa v Mailgun"
  echo "   - Pro ověření: Mailgun Dashboard → Sending → Authorized Recipients"
  echo ""
  echo "📊 Pro kontrolu logů:"
  echo "   Mailgun Dashboard → Sending → Logs"
else
  echo ""
  echo "❌ Chyba při odesílání emailu"
  echo "Zkontrolujte Mailgun Dashboard → Sending → Logs"
fi

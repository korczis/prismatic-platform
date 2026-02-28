# 🎯 ТВOJE Cloudinary Setup - dmvyewcrq

**Aktuální stav tvé Cloudinary konfigurace**

---

## ✅ CO UŽ MÁŠ

### Local (.env)
```bash
CLOUDINARY_CLOUD_NAME="dmvyewcrq"
CLOUDINARY_GATEWAY_ENABLED="true"
CLOUDINARY_SECURE="true"
CLOUDINARY_TRANSFORMATIONS="w_2048,f_webp,q_auto"
```

### Fly.io (Production)
```bash
# ❌ CLOUDINARY NENÍ NA FLY.IO!
# Potřebuješ nastavit secrets
```

---

## 🚨 CO TI CHYBÍ

### Pro Upload z Lovable potřebuješ 1 z těchto:

**OPTION 1: Upload Preset** (Doporučeno - jednodušší)
- Unsigned upload
- Žádné API credentials v browseru
- Bezpečnější

**OPTION 2: API Credentials** (Komplexnější)
- Signed upload
- API Key + Secret
- Musíš je chránit

---

## 🎯 DOPORUČENÝ POSTUP - Upload Preset

### KROK 1: Přihlaš se do Cloudinary

1. **Jdi na**: https://cloudinary.com/console
2. **Cloud**: `dmvyewcrq` (tvůj existující cloud)

### KROK 2: Vytvoř Upload Preset

1. **Settings** → **Upload** → Scroll dolů na **Upload presets**
2. **Add upload preset**
3. **Konfigurace**:

```yaml
Preset Name: sparkline_uploads
Signing Mode: Unsigned ✅ DŮLEŽITÉ!
Folder: sparkline/
Use filename: Yes
Unique filename: Yes
Overwrite: No
Resource type: Auto
Access mode: Public
```

4. **Save** → Zkopíruj preset name: `sparkline_uploads`

---

## 🔧 KROK 3: Nastav ENV Proměnné

### Local (.env) - PŘIDEJ ŘÁDEK

Přidej do `/Users/linhnguyen/dev/prismatic-platform/sparkline/.env`:

```bash
export CLOUDINARY_UPLOAD_PRESET="sparkline_uploads"
```

Kompletní .env:
```bash
export ANTHROPIC_API_KEY="***REMOVED***"
export VISION_PROVIDER="anthropic"
export VISION_ALLOW_MOCK="0"
export PORT="4000"

# Cloudinary Gateway Configuration
export CLOUDINARY_CLOUD_NAME="dmvyewcrq"
export CLOUDINARY_GATEWAY_ENABLED="true"
export CLOUDINARY_SECURE="true"
export CLOUDINARY_TRANSFORMATIONS="w_2048,f_webp,q_auto"
export CLOUDINARY_UPLOAD_PRESET="sparkline_uploads"  # ← NOVÝ ŘÁDEK
```

### Fly.io Production - SET SECRETS

```bash
flyctl secrets set \
  CLOUDINARY_CLOUD_NAME="dmvyewcrq" \
  CLOUDINARY_GATEWAY_ENABLED="true" \
  CLOUDINARY_SECURE="true" \
  CLOUDINARY_TRANSFORMATIONS="w_2048,f_webp,q_auto" \
  CLOUDINARY_UPLOAD_PRESET="sparkline_uploads" \
  -a sparkline
```

---

## 🧪 KROK 4: Test Upload

### Test z Command Line

```bash
curl -X POST \
  https://api.cloudinary.com/v1_1/dmvyewcrq/image/upload \
  -F "file=@/path/to/test.jpg" \
  -F "upload_preset=sparkline_uploads"
```

**Expected Response:**
```json
{
  "secure_url": "https://res.cloudinary.com/dmvyewcrq/image/upload/v1234/sparkline/abc123.jpg",
  "public_id": "sparkline/abc123",
  "width": 1920,
  "height": 1080
}
```

---

## 📝 LOVABLE INTEGRATION CODE

### Tvoje Cloudinary Credentials pro Lovable

```typescript
// Lovable .env.local
NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME=dmvyewcrq
NEXT_PUBLIC_CLOUDINARY_UPLOAD_PRESET=sparkline_uploads
```

### Upload Function (Ready-to-Use)

```typescript
const uploadToCloudinary = async (file: File): Promise<string> => {
  const formData = new FormData();
  formData.append('file', file);
  formData.append('upload_preset', 'sparkline_uploads');

  const response = await fetch(
    'https://api.cloudinary.com/v1_1/dmvyewcrq/image/upload',
    {
      method: 'POST',
      body: formData
    }
  );

  if (!response.ok) {
    throw new Error(`Upload failed: ${response.statusText}`);
  }

  const data = await response.json();
  return data.secure_url;
};
```

### Complete Analyze Flow

```typescript
// 1. Upload image to YOUR Cloudinary
const imageUrl = await uploadToCloudinary(file);
// => https://res.cloudinary.com/dmvyewcrq/image/upload/...

// 2. Analyze with Sparkline
const response = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    content: "Amazing sunset!",
    image_url: imageUrl,  // ← Твůj Cloudinary URL
    platform: 'instagram',
    interpret: true
  })
});

const result = await response.json();
console.log(result);
```

---

## 🎯 VÝSLEDNÝ WORKFLOW

```
User v Lovable
    ↓
Vybere obrázek
    ↓
Upload na TVŮJ Cloudinary (dmvyewcrq)
    ├─ Preset: sparkline_uploads
    └─ Folder: sparkline/
    ↓
Dostane URL: https://res.cloudinary.com/dmvyewcrq/image/upload/...
    ↓
Pošle na Sparkline API:
    {
      "content": "text",
      "image_url": "https://res.cloudinary.com/dmvyewcrq/...",
      "platform": "instagram"
    }
    ↓
Sparkline:
    ├─ Přečte z tvého Cloudinary (gateway)
    ├─ Analyzuje s Claude Vision
    └─ Vrátí JSON s výsledky
    ↓
Lovable zobrazí výsledky
```

---

## ✅ CHECKLIST

- [ ] Přihlásit se do Cloudinary dashboard (dmvyewcrq)
- [ ] Vytvořit upload preset `sparkline_uploads` (unsigned)
- [ ] Přidat `CLOUDINARY_UPLOAD_PRESET` do `.env`
- [ ] Nastavit Fly.io secrets s cloudinary config
- [ ] Test upload curl commandem
- [ ] Dát Lovable teamу cloud name + preset
- [ ] Test upload z Lovable UI

---

## 🚨 DŮLEŽITÉ PRO LOVABLE TEAM

**Odpověď na jejich otázku:**

```markdown
Správný endpoint: POST /api/sparkline/v1/analyze

REQUEST FORMAT:
{
  "content": "text content (optional)",
  "image_url": "https://res.cloudinary.com/dmvyewcrq/image/upload/...",
  "platform": "instagram",
  "interpret": true
}

CLOUDINARY UPLOAD CREDENTIALS:
Cloud Name: dmvyewcrq
Upload Preset: sparkline_uploads
Upload URL: https://api.cloudinary.com/v1_1/dmvyewcrq/image/upload

WORKFLOW:
1. Upload image to Cloudinary (unsigned, client-side)
2. Get Cloudinary URL back
3. Send URL + text to Sparkline API (JSON)
4. Display rich analysis results

NO MULTIPART! Use JSON with image_url field.
```

---

## 🔒 Security Note

Upload preset je **unsigned** = bezpečný pro browser:
- ✅ Žádné API credentials v klientovi
- ✅ Pouze upload do předem definované složky
- ✅ Omezení na image files only
- ✅ Public read access

---

**NEXT STEP**: Vytvoř ten upload preset v Cloudinary dashboardu a dej vědět!

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

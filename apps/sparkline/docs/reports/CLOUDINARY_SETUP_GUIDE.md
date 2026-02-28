# 🎨 Cloudinary Setup Guide pro Sparkline

**Kompletní návod jak nastavit Cloudinary pro upload obrázků**

---

## 📋 Co potřebuješ

Pro integraci Cloudinary potřebuješ **3 věci**:

1. **Cloud Name** - Jméno tvého Cloudinary cloudu
2. **Upload Preset** - Preset pro unsigned uploads (doporučeno)
3. **API credentials** - API Key + Secret (alternativa k presetu)

---

## 🚀 KROK 1: Získej Cloudinary účet

### Registrace (pokud ještě nemáš)

1. Jdi na: https://cloudinary.com/users/register_free
2. Zaregistruj se (Free tier: 25GB storage, 25 credits/měsíc)
3. Verify email
4. Přihlaš se do dashboardu

### Dashboard Info

Po přihlášení uvidíš na **Dashboard** hlavní údaje:

```
Account Details
├── Cloud name: your-cloud-name-123
├── API Key: 123456789012345
└── API Secret: ***REMOVED***
```

**CLOUD NAME** je to hlavní co potřebuješ! ✅

---

## 🔧 KROK 2: Vytvoř Upload Preset (Doporučeno)

**Upload Preset** umožňuje unsigned uploads = bez API credentials v klientovi.

### Vytvoření Presetu

1. **Jdi do Settings** → **Upload**
2. Scroll dolů na **Upload presets**
3. Klikni **Add upload preset**

### Konfigurace Presetu

```yaml
Preset Name: sparkline_uploads
Signing Mode: Unsigned  ✅ (DŮLEŽITÉ!)
Folder: sparkline/
Use filename: Yes
Unique filename: Yes
Overwrite: No
Resource type: Auto
Access mode: Public

Transformations (optional):
  - Width: 2048 (max)
  - Quality: Auto
  - Format: Auto (WebP/AVIF when supported)
```

4. **Save** → Získáš **Preset name**: `sparkline_uploads`

---

## 🎯 KROK 3: Nastav ENV proměnné

### Pro Local Development (.env)

Vytvoř `.env` soubor ve Sparkline root:

```bash
# Cloudinary Configuration
CLOUDINARY_CLOUD_NAME=your-cloud-name-123
CLOUDINARY_UPLOAD_PRESET=sparkline_uploads
CLOUDINARY_GATEWAY_ENABLED=true
CLOUDINARY_SECURE=true
CLOUDINARY_TRANSFORMATIONS=w_2048,f_auto,q_auto
```

### Pro Fly.io Production

```bash
# Nastav secrets na Fly.io
flyctl secrets set \
  CLOUDINARY_CLOUD_NAME="your-cloud-name-123" \
  CLOUDINARY_UPLOAD_PRESET="sparkline_uploads" \
  CLOUDINARY_GATEWAY_ENABLED="true" \
  -a sparkline
```

---

## 📝 KROK 4: Test Upload (Frontend)

### Unsigned Upload z Lovable (Doporučeno)

```javascript
// Upload image přímo z browser do Cloudinary
async function uploadToCloudinary(file) {
  const formData = new FormData();
  formData.append('file', file);
  formData.append('upload_preset', 'sparkline_uploads'); // Tvůj preset

  const response = await fetch(
    'https://api.cloudinary.com/v1_1/your-cloud-name-123/image/upload',
    {
      method: 'POST',
      body: formData
    }
  );

  const data = await response.json();
  return data.secure_url; // Cloudinary URL
}

// Použití v Lovable
const handleImageUpload = async (event) => {
  const file = event.target.files[0];

  // 1. Upload do Cloudinary
  const cloudinaryUrl = await uploadToCloudinary(file);

  // 2. Pošli URL + text na Sparkline
  const analysis = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      content: textContent,
      image_url: cloudinaryUrl, // ✅ Cloudinary URL
      platform: 'instagram',
      interpret: true
    })
  });

  const result = await analysis.json();
  console.log(result);
};
```

---

## 🔐 ALTERNATIVA: Signed Upload (s API credentials)

**Pokud nechceš použít preset**, můžeš použít signed upload:

### ENV Setup

```bash
# Místo presetu použij API credentials
CLOUDINARY_CLOUD_NAME=your-cloud-name-123
CLOUDINARY_API_KEY=123456789012345
CLOUDINARY_API_SECRET=***REMOVED***
CLOUDINARY_GATEWAY_ENABLED=true
```

### Backend Upload (Sparkline)

```elixir
# Sparkline může uploadovat přímo
alias Sparkline.Image.CloudinaryUploader

{:ok, url} = CloudinaryUploader.upload("/path/to/image.jpg")
# => {:ok, "https://res.cloudinary.com/your-cloud/image/upload/v123/abc123.jpg"}
```

**⚠️ Poznámka**: API credentials drž tajné! Neposílej je do frontendu.

---

## 🧪 Test že to funguje

### Test 1: Upload z příkazové řádky

```bash
curl -X POST \
  https://api.cloudinary.com/v1_1/your-cloud-name-123/image/upload \
  -F "file=@/path/to/test.jpg" \
  -F "upload_preset=sparkline_uploads"
```

Odpověď:
```json
{
  "secure_url": "https://res.cloudinary.com/.../image.jpg",
  "public_id": "sparkline/abc123",
  "width": 1920,
  "height": 1080
}
```

### Test 2: Zkontroluj Media Library

1. Jdi do Cloudinary Dashboard
2. Klikni **Media Library**
3. Měl bys vidět uploadnutý obrázek ve složce `sparkline/`

---

## 📊 Cloudinary URL Format

Tvoje obrázky budou dostupné na:

```
https://res.cloudinary.com/{cloud-name}/image/upload/{transformations}/{public-id}

Příklad:
https://res.cloudinary.com/my-cloud/image/upload/w_2048,f_auto,q_auto/sparkline/abc123.jpg
```

### Transformace v URL

Můžeš měnit transformace přímo v URL:

```
/w_1024,h_1024,c_fill  → Crop to 1024x1024
/f_auto                 → Auto format (WebP)
/q_auto                 → Auto quality
/e_blur:300            → Blur effect
```

---

## ✅ Checklist

- [ ] Cloudinary účet vytvořen
- [ ] Cloud name zkopírován
- [ ] Upload preset vytvořen (`sparkline_uploads`)
- [ ] ENV proměnné nastaveny (local + Fly.io)
- [ ] Test upload úspěšný
- [ ] Obrázek viditelný v Media Library
- [ ] URL funguje v prohlížeči

---

## 🚨 Troubleshooting

### Upload fails - "Invalid upload preset"

**Řešení**: Zkontroluj že preset je **Unsigned** v Settings → Upload.

### Upload fails - "Cloud name not found"

**Řešení**: Zkontroluj že CLOUDINARY_CLOUD_NAME je správně nastavený.

### CORS error při uploadu z browseru

**Řešení**: Cloudinary má CORS enabled by default. Zkontroluj že používáš `https://` endpoint.

### Image URL nefunguje

**Řešení**: Zkontroluj že `Access mode` v presetu je nastavený na **Public**.

---

## 💰 Free Tier Limits

Cloudinary Free tier:

- **Storage**: 25GB
- **Bandwidth**: 25GB/měsíc
- **Transformations**: 25 credits/měsíc
- **Unlimited** requests

**Tip**: Pro production doporučuji Cloudinary Plus ($99/měsíc) nebo Pro ($224/měsíc).

---

## 🎯 Summary pro Lovable Integration

```javascript
// 1. User vybere obrázek v UI
const file = event.target.files[0];

// 2. Upload přímo do Cloudinary (z browseru)
const cloudinaryUrl = await uploadToCloudinary(file);

// 3. Pošli URL na Sparkline API
const analysis = await analyzeContent({
  content: "Amazing photo!",
  image_url: cloudinaryUrl,
  platform: "instagram"
});

// 4. Zobraz výsledky v UI
displayResults(analysis);
```

**Výhody:**
- ✅ Fast upload (přímo z browseru)
- ✅ No server-side processing
- ✅ Automatic image optimization
- ✅ CDN delivery (rychlé načítání)

---

**Ready to go!** 🚀

Pokud máš problémy, dej vědět a pomohu s debuggingem.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

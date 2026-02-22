# 📨 Odpověď pro Lovable Team

**Re: API specifikace - `/api/v1/analyze` vs `/api/sparkline/v1/analyze`**

---

## ✅ SPRÁVNÁ ODPOVĚĎ

Máte pravdu že je tam confusion v API spec! Tady je **správné řešení**:

### ❌ NEPOUŽÍVEJTE: `/api/v1/analyze`
- Legacy endpoint
- Pouze multipart/form-data
- Jen OCR z obrázku
- Žádná full analýza

### ✅ POUŽIJTE: `/api/sparkline/v1/analyze`
- Modern JSON endpoint
- Support pro text + image URL
- Full CORE analýza + LLM interpretation
- Žádná auth pro testing

---

## 🎯 KOMPLETNÍ WORKFLOW

### 1️⃣ Upload Image → Cloudinary (Client-Side)

```javascript
// Lovable uploaduje přímo z browseru do Cloudinary
const uploadToCloudinary = async (file) => {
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

  const data = await response.json();
  return data.secure_url;
};
```

### 2️⃣ Analyze → Sparkline (s Cloudinary URL)

```javascript
// Pošlete Cloudinary URL + text na Sparkline
const analyzeContent = async (textContent, cloudinaryUrl) => {
  const response = await fetch(
    'https://sparkline.fly.dev/api/sparkline/v1/analyze',
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        content: textContent,        // Text od usera
        image_url: cloudinaryUrl,    // URL z Cloudinary
        platform: 'instagram',       // nebo 'x', 'linkedin', atd.
        interpret: true              // Dostanete LLM interpretation
      })
    }
  );

  return await response.json();
};
```

### 3️⃣ Complete Example

```javascript
// User vybere obrázek + napíše text
const handleAnalyze = async (file, textContent) => {
  try {
    // Step 1: Upload do Cloudinary
    const imageUrl = await uploadToCloudinary(file);
    console.log('Uploaded:', imageUrl);

    // Step 2: Analyze přes Sparkline
    const result = await analyzeContent(textContent, imageUrl);
    console.log('Analysis:', result);

    // Step 3: Display results
    displayResults(result);
  } catch (error) {
    console.error('Error:', error);
  }
};
```

---

## 📋 CLOUDINARY CREDENTIALS

Pro upload z Lovable potřebujete:

```javascript
// .env.local v Lovable projektu
NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME=dmvyewcrq
NEXT_PUBLIC_CLOUDINARY_UPLOAD_PRESET=sparkline_uploads
```

### Upload Endpoint
```
POST https://api.cloudinary.com/v1_1/dmvyewcrq/image/upload
```

### Body (FormData)
```
file: <File object>
upload_preset: sparkline_uploads
```

---

## 📊 REQUEST/RESPONSE FORMAT

### Request Structure

```typescript
interface SparklineAnalyzeRequest {
  content?: string;      // Text content (optional)
  image_url?: string;    // Cloudinary URL (optional)
  platform?: string;     // 'instagram' | 'x' | 'linkedin' | 'facebook'
  interpret?: boolean;   // true = get LLM explanation (adds 2-5s)
}
```

### Response Structure

```typescript
interface SparklineAnalyzeResponse {
  analysis: {
    epistemic_confidence: number;  // 0-100
    engagement_score: number;      // 0-100
    virality_potential: string;    // 'low' | 'medium' | 'high' | 'viral'
    platform_fit: number;          // 0-100
    // ... more metrics
  };
  vision?: {
    scene_description: string;
    detected_objects: string[];
    text_extracted: string;
    confidence: number;
  };
  interpretation: string;  // Natural language explanation
}
```

---

## 🎨 UI IMPLEMENTATION

### Text Only (No Image)

```javascript
const result = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    content: "Amazing sunset at the beach! 🌅",
    platform: 'instagram',
    interpret: true
  })
});
```

### Image Only (No Text)

```javascript
const imageUrl = await uploadToCloudinary(file);

const result = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    image_url: imageUrl,
    platform: 'instagram',
    interpret: true
  })
});
```

### Text + Image (Combined)

```javascript
const imageUrl = await uploadToCloudinary(file);

const result = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    content: "Check out this amazing view!",
    image_url: imageUrl,
    platform: 'instagram',
    interpret: true
  })
});
```

---

## ⏱️ TIMING EXPECTATIONS

| Operation | Duration |
|-----------|----------|
| Upload to Cloudinary | 1-3 seconds |
| Sparkline Analysis (text only) | 8-10 seconds |
| Sparkline Analysis (with image) | 10-15 seconds |
| With `interpret=true` | +2-5 seconds |

**Total**: ~15-20 seconds for full text+image analysis with interpretation

---

## 🚨 ERROR HANDLING

```javascript
try {
  const result = await analyzeContent(text, imageUrl);

  if (result.error) {
    // API returned error
    console.error('Analysis error:', result.error);
    showError(result.error);
  } else {
    // Success
    displayResults(result);
  }
} catch (error) {
  // Network or other error
  console.error('Request failed:', error);
  showError('Unable to connect to Sparkline API');
}
```

### Common Errors

| Error | Reason | Solution |
|-------|--------|----------|
| `invalid_image_url` | Cloudinary URL malformed | Check URL format |
| `image_download_failed` | Cloudinary image not accessible | Check public access |
| `missing_content` | Both content and image_url missing | Provide at least one |
| `timeout` | Analysis took too long | Retry request |

---

## ✅ TESTING CHECKLIST

- [ ] Upload test image to Cloudinary
- [ ] Verify Cloudinary URL works in browser
- [ ] Test text-only analysis
- [ ] Test image-only analysis
- [ ] Test combined text+image
- [ ] Test with `interpret=true`
- [ ] Test error handling
- [ ] Test loading states in UI

---

## 💡 PRO TIPS

### 1. Show Progress

```javascript
setStatus('Uploading image...');
const url = await uploadToCloudinary(file);

setStatus('Analyzing content...');
const result = await analyzeContent(text, url);

setStatus('Complete!');
```

### 2. Preview Upload

```javascript
// Show preview after upload
const imageUrl = await uploadToCloudinary(file);
setPreviewUrl(imageUrl);  // Display uploaded image
```

### 3. Cache Results

```javascript
const cacheKey = `${content}-${imageUrl}`;
if (cache.has(cacheKey)) {
  return cache.get(cacheKey);
}
```

---

## 🔗 FULL INTEGRATION CODE

Check `LOVABLE_INTEGRATION_CODE.md` for:
- Complete React component
- TypeScript types
- Error handling
- UI/UX best practices
- Mobile responsive design

---

## 📞 SUPPORT

Pokud máte otázky:
1. OpenAPI spec: https://sparkline.fly.dev/api/openapi
2. Swagger UI: https://sparkline.fly.dev/api/swaggerui
3. Health check: https://sparkline.fly.dev/health

---

## 🎯 SUMMARY

**CO DĚLAT:**
1. ✅ Upload image → Cloudinary (client-side, unsigned)
2. ✅ Get Cloudinary URL
3. ✅ Send JSON to `/api/sparkline/v1/analyze` with `image_url`
4. ✅ Display rich results

**CO NEDĚLAT:**
1. ❌ Nepoužívat `/api/v1/analyze` (legacy)
2. ❌ Neposílat multipart/form-data
3. ❌ Neuploadovat přes Sparkline backend

---

**Ready to integrate!** 🚀

Cloudinary credentials jsou nahoře, API endpoint je ready, stačí implementovat ten upload flow.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

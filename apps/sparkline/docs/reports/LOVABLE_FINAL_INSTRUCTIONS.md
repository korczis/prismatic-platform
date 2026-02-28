# 🚀 Sparkline API - Final Instructions for Lovable

## ✅ All Issues Fixed (2026-01-05)

- ✅ **503 Cloudinary Error**: RESOLVED
- ✅ **500 Internal Error**: RESOLVED
- ✅ **401 LLM Error**: RESOLVED
- ✅ **Nonsense Detection**: DEPLOYED

**Production URL**: https://sparkline.fly.dev

---

## 📋 How to Call the API

### Required Endpoint

```
POST https://sparkline.fly.dev/api/sparkline/v1/analyze?interpret=true
```

**⚠️ ALWAYS use `interpret=true` parameter!**

### Request Format

```javascript
const response = await fetch(
  'https://sparkline.fly.dev/api/sparkline/v1/analyze?interpret=true',
  {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json'
    },
    body: JSON.stringify({
      content: "Your text content here",
      image_url: "https://your-cloudinary-image-url.jpg",  // optional
      platform: "instagram"  // or "linkedin", "x", "tiktok"
    })
  }
);

const result = await response.json();
```

### Required Fields

| Field | Type | Required | Options |
|-------|------|----------|---------|
| `content` | string | Optional* | Text content to analyze |
| `image_url` | string | Optional* | Cloudinary image URL |
| `platform` | string | Yes | `instagram`, `linkedin`, `x`, `tiktok` |

*At least one of `content` or `image_url` must be provided

---

## 📊 Response Format

### Success Response (200 OK)

```json
{
  "analysis": {
    "decision": "post",
    "confidence": 0.72,
    "score": 72.5
  },
  "interpretation": {
    "headline": "Strong engagement potential detected",
    "summary": "Content shows high viral indicators...",
    "what_is_happening": "Content analysis completed",
    "why_this_limits": "Engagement factors identified"
  },
  "meta": {
    "warnings": []
  }
}
```

### Nonsense Input Response (200 OK)

```json
{
  "analysis": {
    "decision": "needs_revision"
  },
  "interpretation": {
    "headline": "Repetitive character pattern detected",
    "summary": "Please provide actual content with real words and meaning for analysis"
  },
  "meta": {
    "warnings": [
      {
        "code": "nonsense_input",
        "message": "Input appears to be nonsense or meaningless text"
      }
    ]
  }
}
```

---

## 🧪 Test Examples

### Test 1: Text Only

```javascript
const response = await fetch(
  'https://sparkline.fly.dev/api/sparkline/v1/analyze?interpret=true',
  {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      content: "Exciting announcement! Our platform just hit 10K users!",
      platform: "linkedin"
    })
  }
);
```

### Test 2: Image + Text

```javascript
const response = await fetch(
  'https://sparkline.fly.dev/api/sparkline/v1/analyze?interpret=true',
  {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      content: "Beautiful sunset view",
      image_url: "https://res.cloudinary.com/your-cloud/image/upload/v123/photo.jpg",
      platform: "instagram"
    })
  }
);
```

### Test 3: Image Only

```javascript
const response = await fetch(
  'https://sparkline.fly.dev/api/sparkline/v1/analyze?interpret=true',
  {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      image_url: "https://res.cloudinary.com/your-cloud/image/upload/v123/photo.jpg",
      platform: "instagram"
    })
  }
);
```

---

## ⚠️ Error Handling

### Nonsense Input (200 OK, but needs revision)

```javascript
if (result.analysis.decision === "needs_revision" &&
    result.meta.warnings.some(w => w.code === "nonsense_input")) {
  // Show user: "Please provide meaningful content"
}
```

### API Errors (400/500)

```javascript
if (!response.ok) {
  const error = await response.json();
  console.error("API Error:", error.error);
}
```

---

## 🎯 Summary

**✅ DO:**
- Always use `?interpret=true` parameter
- Handle `needs_revision` decision for nonsense input
- Use Cloudinary URLs for images

**❌ DON'T:**
- Don't send gibberish (will get `needs_revision`)
- Don't omit `interpret=true` parameter
- Don't use non-Cloudinary image URLs

---

**Status**: ✅ **PRODUCTION READY**
**Last Updated**: 2026-01-05
**Contact**: If issues arise, provide full error response

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

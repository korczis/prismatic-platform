# Lovable API Integration Clarification 🎯

## Executive Summary
Lovable, máš pravdu být confused! Máme 2 různé API endpointy a každý dělá něco jiného. Tady je kompletní vysvětlení co používat a jak to všechno funguje.

## 🚨 THE CORRECT ENDPOINT FOR YOU

**USE THIS**: `/api/sparkline/v1/analyze`
- **Method**: POST
- **Content-Type**: `application/json`
- **Full analysis**: Text + Image + AI interpretation
- **No authentication required** (for now)

**DO NOT USE**: `/api/v1/analyze`
- This is the legacy multipart/form-data endpoint
- Requires authentication
- Limited to OCR only for images

---

## Complete API Structure

### 1. Modern Sparkline Endpoint (✅ USE THIS)
```
POST https://sparkline.fly.dev/api/sparkline/v1/analyze
Content-Type: application/json
```

**Features:**
- Full CORE engine analysis
- Text AND/OR image analysis
- Epistemic validation
- Monte Carlo simulation
- Platform-specific optimization
- LLM interpretation (optional)
- **NO AUTHENTICATION REQUIRED**

### 2. Legacy V1 Endpoint (❌ DON'T USE)
```
POST https://sparkline.fly.dev/api/v1/analyze
Content-Type: multipart/form-data
Authorization: Bearer <token>
```

**Limitations:**
- Requires authentication (API key or JWT)
- Only basic OCR for images
- No advanced analysis features
- Being deprecated

---

## 🖼️ Cloudinary Image Workflow

Přesně jak jsi chtěl: "obrazek at se hned nahraje do cloudinary a my jen zpracujeme v llm odkaz"

### How It Works:

1. **User uploads image in Lovable UI**
2. **Lovable uploads to Cloudinary** (your account)
3. **Lovable gets Cloudinary URL** (e.g., `https://res.cloudinary.com/your-cloud/image/upload/v123/abc.jpg`)
4. **Lovable sends URL to Sparkline API**
5. **Sparkline processes through our Cloudinary** (for optimization)
6. **Sparkline analyzes with Anthropic Vision**
7. **Sparkline returns JSON for Lovable to display**

### Request Format:

```json
{
  "content": "Check out this amazing product launch!",
  "image_url": "https://res.cloudinary.com/lovable/image/upload/v123/user-upload.jpg",
  "platform": "linkedin",
  "interpret": true
}
```

### Response Format:

```json
{
  "meta": {
    "engine_version": "1.3.0",
    "request_id": "550e8400-e29b-41d4",
    "processing_time_ms": 8234,
    "input_type": "combined",
    "vision_analyzed": true,
    "vision": {
      "status": "success",
      "provider": "anthropic",
      "confidence": 0.85,
      "duration_ms": 1234
    }
  },
  "analysis": {
    "score": 0.72,
    "confidence": 0.85,
    "decision": "post",
    "decision_label": "Post Now",
    "epistemic_status": "high_confidence"
  },
  "interpretation": {
    "headline": "Strong Viral Potential Detected",
    "what_is_happening": "Your content combines compelling visuals with engaging text...",
    "why_this_matters": "LinkedIn's algorithm favors product launches with visual proof...",
    "summary": "This content has a 72% chance of viral engagement..."
  },
  "platform_intelligence": {
    "primary_platform": "linkedin",
    "scores": {
      "linkedin": 0.85,
      "x": 0.62,
      "instagram": 0.45
    },
    "optimization_tips": [
      "Add 3-5 relevant hashtags",
      "Post between 7-9 AM EST",
      "Tag relevant people"
    ]
  },
  "counterfactuals": [
    {
      "change": "add_emoji",
      "delta": 0.15,
      "explanation": "Adding 2-3 emojis could improve engagement by 15%",
      "confidence": 0.8
    }
  ]
}
```

---

## 📝 Text-Only Analysis

If user only provides text (no image):

```json
{
  "content": "Just launched our AI platform! 🚀",
  "platform": "x"
}
```

Response will have `meta.input_type: "text"` and `meta.vision_analyzed: false`

---

## 🖼️ Image-Only Analysis

If user only provides image:

```json
{
  "image_url": "https://res.cloudinary.com/lovable/image/upload/v123/screenshot.jpg",
  "platform": "instagram"
}
```

Response will have `meta.input_type: "image"` and full vision analysis.

---

## 🔄 Combined Text + Image

Most powerful analysis:

```json
{
  "content": "Our new dashboard is live! Check out these metrics 📊",
  "image_url": "https://res.cloudinary.com/lovable/image/upload/v123/dashboard.png",
  "platform": "linkedin",
  "interpret": true
}
```

---

## 🎨 Lovable UI Integration

### Recommended Flow:

1. **Upload Component**:
```javascript
// When user selects image
const handleImageUpload = async (file) => {
  // Upload to YOUR Cloudinary
  const cloudinaryUrl = await uploadToCloudinary(file);

  // Store URL for analysis
  setImageUrl(cloudinaryUrl);

  // Show preview
  setImagePreview(cloudinaryUrl);
};
```

2. **Analysis Request**:
```javascript
const analyzeContent = async () => {
  const payload = {
    content: textContent || undefined,
    image_url: imageUrl || undefined,
    platform: selectedPlatform,
    interpret: true // For natural language explanations
  };

  const response = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  });

  const result = await response.json();
  displayResults(result);
};
```

3. **Display Results**:
```javascript
const displayResults = (data) => {
  // Show decision with color coding
  showDecision(data.analysis.decision_label); // "Post Now", "Revise Content", etc.

  // Show score as percentage
  showScore(data.analysis.score * 100); // 72%

  // Show interpretation
  showInterpretation(data.interpretation);

  // Show platform scores
  showPlatformScores(data.platform_intelligence.scores);

  // Show improvement suggestions
  showCounterfactuals(data.counterfactuals);
};
```

---

## ⚠️ Error Handling

Common errors and how to handle:

### Image Too Large
```json
{
  "error": {
    "code": "image_too_large_bytes",
    "message": "Image file too large",
    "details": "Maximum image size is 10MB"
  }
}
```
**Solution**: Resize in Cloudinary before sending

### Invalid Image URL
```json
{
  "error": {
    "code": "invalid_image_url",
    "message": "Invalid image URL provided",
    "details": "URL must be valid HTTPS and publicly accessible"
  }
}
```
**Solution**: Ensure Cloudinary URL is public

### Content Too Long
```json
{
  "error": {
    "code": "content_too_long",
    "message": "Content exceeds maximum length",
    "details": "Content must be 10,000 characters or less"
  }
}
```
**Solution**: Truncate or summarize content

---

## 🚀 Quick Start Code

```javascript
// Complete working example for Lovable
async function analyzePost() {
  const API_URL = 'https://sparkline.fly.dev/api/sparkline/v1/analyze';

  // Prepare request
  const request = {
    content: document.getElementById('post-text').value,
    platform: document.getElementById('platform').value || 'linkedin'
  };

  // Add image if uploaded
  const imageUrl = document.getElementById('cloudinary-url').value;
  if (imageUrl) {
    request.image_url = imageUrl;
  }

  // Enable LLM interpretation
  request.interpret = true;

  try {
    const response = await fetch(API_URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(request)
    });

    if (!response.ok) {
      const error = await response.json();
      console.error('API Error:', error);
      showError(error.error.message);
      return;
    }

    const result = await response.json();
    console.log('Analysis Result:', result);

    // Display results in UI
    displayAnalysisResults(result);

  } catch (error) {
    console.error('Network error:', error);
    showError('Failed to connect to analysis API');
  }
}
```

---

## 📊 Testing the API

### Using cURL:

```bash
# Text only
curl -X POST https://sparkline.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Testing Sparkline API integration!",
    "platform": "x"
  }'

# With image
curl -X POST https://sparkline.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Check out our new feature!",
    "image_url": "https://images.unsplash.com/photo-1516035069371-29a1b244cc32",
    "platform": "linkedin",
    "interpret": true
  }'
```

### Using Swagger UI:

1. Navigate to: https://sparkline.fly.dev/api/swaggerui
2. Find: `/api/sparkline/v1/analyze`
3. Click "Try it out"
4. Use example payloads
5. Click "Execute"

---

## 🎯 Key Differences Summary

| Feature | `/api/sparkline/v1/analyze` (✅) | `/api/v1/analyze` (❌) |
|---------|----------------------------------|------------------------|
| **Authentication** | None required | API key required |
| **Content Type** | `application/json` | `multipart/form-data` |
| **Text Analysis** | Full CORE engine | Basic analysis |
| **Image Analysis** | Anthropic Vision + traits | OCR only |
| **Response** | Rich JSON with interpretation | Basic scores |
| **Platform Intel** | Yes, with optimization tips | Limited |
| **Counterfactuals** | Yes, with improvements | No |
| **LLM Interpretation** | Yes (optional) | No |
| **Processing Time** | ~8 seconds | ~2 seconds |

---

## 💡 Pro Tips for Lovable

1. **Always use `/api/sparkline/v1/analyze`** - it's the modern, full-featured endpoint
2. **Upload images to Cloudinary first** - then send us the URL
3. **Include `interpret: true`** - for human-readable explanations
4. **Platform matters** - always specify target platform for best results
5. **Handle all input types** - text-only, image-only, or combined
6. **Show confidence** - use `analysis.confidence` to indicate reliability
7. **Display counterfactuals** - show users how to improve their content

---

## 🤝 Support

If you need any clarification or run into issues:
1. Check the Swagger UI: https://sparkline.fly.dev/api/swaggerui
2. Test with cURL first to verify the API is working
3. Check error codes and messages - they're designed to be helpful
4. The API is public (no auth) for testing, but will require auth in production

---

**Takže to je jasné?** Používej `/api/sparkline/v1/analyze` s JSON, upload obrazky do Cloudinary první, a my ti vrátíme pěkný JSON který můžeš zobrazit v UI. No víc auth, no víc multipart/form-data confusion! 🚀

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# Vision Analysis API Documentation

## Overview

The Sparkline API now supports vision analysis for images, allowing you to analyze visual content with epistemic validation, truth laundering detection, and confidence fusion.

## Endpoints

### POST /api/v1/analyze

Enhanced to support image analysis alongside text analysis.

#### Request Formats

##### Image-Only Analysis
```json
{
  "image_url": "https://example.com/chart.png",
  "caption": "Q4 2024 Growth Chart",
  "platform": "linkedin",
  "metadata": {
    "source": "marketing"
  }
}
```

##### Combined Text + Image Analysis
```json
{
  "content": "Look at these amazing results!",
  "image_url": "https://example.com/infographic.png",
  "caption": "Annual performance metrics",
  "platform": "x"
}
```

##### Text-Only Analysis (unchanged)
```json
{
  "content": "This is a text-only analysis",
  "platform": "instagram"
}
```

#### Response Format

The response includes vision-specific data when an image is analyzed:

```json
{
  "data": {
    "id": "analysis-uuid",
    "status": "completed",
    "input": {
      "type": "image",  // or "combined" for text+image
      "metadata": {
        "has_vision": true,
        "vision_caption": "Q4 2024 Growth Chart"
      }
    },
    "result": {
      "confidence_score": 0.72,
      "vision_analysis": {
        "confidence": 0.65,
        "cost": 0.23,
        "warnings": [
          "Low text clarity in image",
          "Unsourced statistics detected"
        ],
        "perception": {
          "visible_text": "Growth: 45%",
          "visual_elements": {
            "charts": true,
            "logos": false
          },
          "persuasion_cues": ["statistics", "visual_authority"],
          "image_type": "chart_screenshot"
        },
        "truth_laundering": {
          "detected": true,
          "score": 0.72,
          "evidence_quality": "low",
          "specific_issues": [
            "Visual authority used without supporting evidence"
          ]
        },
        "epistemic_assessment": {
          "confidence": 0.45,
          "warnings": [
            "High visual polish masking weak evidence"
          ],
          "coherence": {
            "coherent": false,
            "reason": "Visual confidence exceeds data quality"
          }
        }
      },
      "recommendations": [
        "Add verifiable data sources",
        "Include methodology transparency"
      ]
    }
  }
}
```

## Vision Analysis Features

### 1. Perception Layer
- **OCR**: Extracts text from images
- **Vision LLM**: Analyzes visual elements, layout, and context
- **Cost**: ~$0.15-0.20 per image

### 2. Hallucination Guard
- Marks unreadable regions
- Prevents invention of non-existent text
- Validates extracted content

### 3. Truth Laundering Detection
- Identifies when visual authority masks weak evidence
- Detects unsourced statistics in charts
- Evaluates evidence quality

### 4. Confidence Fusion
- Never increases confidence beyond base epistemic level
- Adjusts for visual quality issues
- Transparent confidence provenance

### 5. Cost Management
- Maximum $0.30 per analysis
- Real-time cost tracking
- Graceful degradation when approaching limits

## Input Types

- **text**: Standard text analysis (unchanged)
- **image**: Image-only analysis
- **combined**: Both text and image analysis
- **url**: URL content analysis (unchanged)

## Cost Breakdown

Vision analysis includes detailed cost tracking:

```json
{
  "vision_analysis": {
    "cost": {
      "ocr": 0.05,
      "vision_llm": 0.18,
      "total": 0.23,
      "currency": "USD"
    }
  }
}
```

## Confidence Calculation

For combined text+image analysis:
- Text confidence weight: 70%
- Vision confidence weight: 30%
- Final confidence = (text_conf * 0.7) + (vision_conf * 0.3)

For image-only analysis:
- Confidence derived entirely from vision analysis
- Capped by epistemic assessment

## Error Handling

### Vision-Specific Errors

```json
{
  "error": {
    "message": "Vision service unavailable",
    "details": {
      "stage": "perception",
      "provider": "openai",
      "error": "timeout"
    }
  }
}
```

### Cost Limit Exceeded

```json
{
  "error": {
    "message": "Cost limit exceeded",
    "details": {
      "estimated_cost": 0.35,
      "limit": 0.30
    }
  }
}
```

## Best Practices

1. **Image URLs**: Use publicly accessible HTTPS URLs
2. **Image Size**: Keep images under 10MB for optimal performance
3. **Formats**: Supported formats: JPG, PNG, GIF, WebP, BMP
4. **Captions**: Provide context via the `caption` field
5. **Platform**: Specify target platform for better analysis

## Migration Guide

Existing integrations continue to work without changes. To add vision analysis:

1. Add `image_url` to your request
2. Optionally add `caption` for context
3. Handle `vision_analysis` in the response
4. Monitor `cost` field for budget tracking

## Rate Limits

Vision analysis shares the same rate limits as text analysis:
- 100 requests per minute
- 10 concurrent analyses
- 1000 analyses per day

## Examples

### Analyzing a Chart
```bash
curl -X POST https://api.sparkline.com/api/v1/analyze \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "image_url": "https://example.com/sales-chart.png",
    "caption": "Q4 sales performance",
    "platform": "linkedin"
  }'
```

### Combined Analysis
```bash
curl -X POST https://api.sparkline.com/api/v1/analyze \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Our growth is exponential!",
    "image_url": "https://example.com/growth.png",
    "platform": "x"
  }'
```

## LiveView Interface

A web interface is available at `/vision` for testing vision analysis with drag-and-drop upload support.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

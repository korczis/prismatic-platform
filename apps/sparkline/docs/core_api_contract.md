# SPARKLINE CORE Engine API Contract v1.0.0

## ⚠️ FROZEN API CONTRACT

**Status**: FROZEN (2024-12-29)
**Version**: 1.0.0
**Breaking Changes**: Require 6 months notice

This API contract is FROZEN to enable parallel UI development. Any changes require:
1. Version bump (v1.1.0, v2.0.0, etc.)
2. 6 months deprecation notice
3. Migration guide documentation

## Overview

The CORE engine extends SPARKLINE's LITE analysis with advanced deterministic features:

- **Early Distribution Simulator**: Monte Carlo simulations with deterministic seeds
- **Platform Decision Gates**: Multi-platform optimization (LinkedIn, X, Instagram, TikTok)
- **Counterfactual Engine**: Top 2 improvement scenarios
- **Audience Resonance Modeling**: Abstract archetype analysis
- **Epistemic Confidence Split**: Separate content vs model confidence

## Deterministic Guarantee

**ABSOLUTE**: Same input ALWAYS produces same output.

- All randomness uses deterministic seeds
- No time-dependent behavior
- No environment-dependent behavior
- Full traceability and reproducibility

## Performance Targets

| Mode | Target | Actual |
|------|--------|--------|
| LITE | < 2 seconds | ~100ms |
| **CORE** | **< 10 seconds** | **~3-8 seconds** |
| PRO | < 30 seconds | ~10-25 seconds |

## API Endpoint

```
POST /api/v1/analyze
Content-Type: application/json
X-API-Key: {***REMOVED***}
```

## Request Schema

```json
{
  "content": "string (required, max 10000 chars)",
  "platform": "enum (required): x|twitter|linkedin|instagram|tiktok|threads|facebook",
  "analysis_type": "enum (optional): lite|core|pro - default: core",
  "deterministic_seed": "integer (required, >= 0)",
  "target_audience": "enum (optional): general|professional|technical|creative - default: general",
  "content_goal": "enum (optional): engagement|education|conversion|awareness - default: engagement",
  "simulation_iterations": "integer (optional, 100-10000) - default: 1000",
  "counterfactual_depth": "integer (optional, 1-5) - default: 2",
  "audience_archetypes": ["array of strings (optional)"],
  "platform_priorities": {
    "x": 0.8,
    "linkedin": 0.6,
    "instagram": 0.4
  },
  "time_constraints": {
    "earliest_post_time": "ISO 8601 datetime",
    "latest_post_time": "ISO 8601 datetime",
    "timezone": "string"
  },
  "workspace_id": "uuid (optional)",
  "input_metadata": "object (optional)"
}
```

## Response Schema

```json
{
  "api_version": "1.0.0",
  "analysis_mode": "core",
  "processing_time_ms": 3245,
  "deterministic_seed": 12345,
  "timestamp": "2024-12-29T10:30:00Z",

  // LITE-compatible fields
  "confidence_score": 0.85,
  "top_reasons": [
    "High viral potential (32.5% probability)",
    "Optimized for linkedin (score: 0.91)",
    "Add trending hashtags could improve by 25%"
  ],
  "weak_signals": [
    {
      "type": "timing",
      "impact": "positive",
      "confidence": 0.7,
      "description": "Time-sensitive content may drive immediate engagement"
    }
  ],
  "epistemic": {
    "confidence": 0.82,
    "uncertainty": 0.18,
    "signals_strength": "strong"
  },
  "recommendations": {
    "immediate_actions": ["Post first on linkedin", "Add 3-5 trending hashtags"],
    "platform_strategy": {...},
    "improvement_opportunities": [...]
  },

  // CORE-specific fields
  "distribution_simulation": {
    "iterations_run": 1000,
    "convergence_achieved": true,
    "early_hours_performance": {
      "hour_0_1": 0.8,
      "hour_1_2": 0.7,
      "hour_2_3": 0.6,
      "hour_3_4": 0.5,
      "hour_4_5": 0.4,
      "hour_5_6": 0.4,
      "cumulative_6h": 3.4
    },
    "peak_performance_window": {
      "start_hour": 9,
      "end_hour": 11,
      "expected_engagement": 2.8
    },
    "viral_probability": 0.325,
    "engagement_distribution": {
      "p10": 0.2,
      "p25": 0.5,
      "p50": 1.0,
      "p75": 2.1,
      "p90": 4.5
    },
    "reach_forecast": {
      "hour_1": 100,
      "hour_6": 450,
      "hour_24": 1200,
      "day_3": 2500,
      "day_7": 3200,
      "day_30": 4000
    }
  },

  "platform_gates": {
    "primary_platform": "linkedin",
    "platform_scores": {
      "linkedin": 0.91,
      "x": 0.75,
      "instagram": 0.62,
      "tiktok": 0.45,
      "threads": 0.68
    },
    "cross_posting_strategy": {
      "primary": "linkedin",
      "secondary": "x",
      "tertiary": "threads",
      "timing": {
        "primary_delay": 0,
        "secondary_delay": 60,
        "tertiary_delay": 240
      },
      "adaptations_needed": true
    },
    "platform_specific_edits": {
      "linkedin": ["Add professional context", "Include industry insights"],
      "x": ["Shorten to 280 characters", "Consider thread format"],
      "instagram": ["Add 5-10 relevant hashtags", "Include call-to-action"]
    },
    "optimal_sequence": ["linkedin", "x", "threads"]
  },

  "counterfactuals": {
    "scenario_count": 2,
    "scenarios": [
      {
        "description": "Add trending hashtags",
        "modification_type": "hashtag_optimization",
        "predicted_improvement": 0.25,
        "confidence": 0.8,
        "specific_changes": [
          "Add 3-5 trending hashtags",
          "Research platform-specific tags"
        ]
      },
      {
        "description": "Strengthen opening hook",
        "modification_type": "hook_improvement",
        "predicted_improvement": 0.35,
        "confidence": 0.7,
        "specific_changes": [
          "Shorten first sentence",
          "Lead with question or bold statement"
        ]
      }
    ]
  },

  "audience_resonance": {
    "primary_archetype": "pragmatist",
    "archetype_scores": {
      "innovator": 0.6,
      "pragmatist": 0.85,
      "skeptic": 0.4,
      "enthusiast": 0.7,
      "minimalist": 0.3
    },
    "resonance_factors": [
      "engagement_triggers",
      "direct_address",
      "questions"
    ],
    "cultural_signals": [
      "community_focused",
      "trend_aware"
    ],
    "generational_alignment": {
      "gen_z": 0.6,
      "millennial": 0.8,
      "gen_x": 0.7,
      "boomer": 0.5
    }
  },

  "epistemic_split": {
    "content_confidence": 0.78,
    "model_confidence": 0.88,
    "total_confidence": 0.82,
    "uncertainty_sources": [
      "insufficient_hashtags"
    ],
    "confidence_factors": {
      "content_quality": 0.75,
      "signal_strength": 0.8,
      "feature_completeness": 0.875,
      "pattern_clarity": 0.667
    }
  }
}
```

## Example Requests

### Basic CORE Analysis

```bash
curl -X POST https://api.sparkline.app/api/v1/analyze \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ***REMOVED***" \
  -d '{
    "content": "Excited to announce our new AI-powered content analysis tool! #innovation #tech",
    "platform": "linkedin",
    "deterministic_seed": 42
  }'
```

### Advanced CORE Analysis with Options

```bash
curl -X POST https://api.sparkline.app/api/v1/analyze \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ***REMOVED***" \
  -d '{
    "content": "Breaking: Our startup just hit 1M users! 🚀",
    "platform": "x",
    "deterministic_seed": 12345,
    "target_audience": "technical",
    "content_goal": "awareness",
    "simulation_iterations": 5000,
    "counterfactual_depth": 3,
    "platform_priorities": {
      "x": 1.0,
      "linkedin": 0.8,
      "instagram": 0.3
    }
  }'
```

## SDK Examples

### JavaScript/TypeScript

```typescript
interface CoreAnalysisInput {
  content: string;
  platform: 'x' | 'linkedin' | 'instagram' | 'tiktok' | 'threads';
  deterministic_seed: number;
  target_audience?: 'general' | 'professional' | 'technical' | 'creative';
  content_goal?: 'engagement' | 'education' | 'conversion' | 'awareness';
  simulation_iterations?: number;
  counterfactual_depth?: number;
}

async function analyzeCORE(input: CoreAnalysisInput) {
  const response = await fetch('https://api.sparkline.app/api/v1/analyze', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-API-Key': process.env.SPARKLINE_API_KEY
    },
    body: JSON.stringify(input)
  });

  return response.json();
}
```

### Python

```python
import requests

def analyze_core(content, platform='x', seed=42):
    """Analyze content with SPARKLINE CORE engine."""
    response = requests.post(
        'https://api.sparkline.app/api/v1/analyze',
        headers={
            'X-API-Key': os.environ['SPARKLINE_API_KEY']
        },
        json={
            'content': content,
            'platform': platform,
            'deterministic_seed': seed
        }
    )
    return response.json()
```

## Migration from LITE

The CORE engine is fully backward compatible with LITE. To migrate:

1. Add `analysis_type: "core"` to your request
2. Add required `deterministic_seed` field
3. The response includes all LITE fields plus CORE extensions

```diff
{
  "content": "Your content here",
  "platform": "x",
+ "analysis_type": "core",
+ "deterministic_seed": 12345
}
```

## Error Responses

```json
{
  "error": "Invalid CORE input",
  "details": {
    "content": ["content too long (max 10000 chars)"],
    "deterministic_seed": ["is required"]
  }
}
```

## Rate Limits

- **LITE**: 1000 req/minute
- **CORE**: 100 req/minute
- **PRO**: 10 req/minute

## Support

- Documentation: https://sparkline.app/docs/api
- Status Page: https://status.sparkline.app
- Support: api@sparkline.app

## Change Log

### v1.0.0 (2024-12-29)
- Initial FROZEN release
- CORE engine with deterministic guarantees
- Monte Carlo simulations
- Platform decision gates
- Counterfactual scenarios
- Audience resonance modeling
- Epistemic confidence splitting

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

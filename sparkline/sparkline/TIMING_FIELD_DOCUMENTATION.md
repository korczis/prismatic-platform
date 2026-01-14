# Sparkline API Timing Field Documentation

## Overview

The `timing` field in the Sparkline analyze API allows you to specify when you plan to post your content. This affects the analysis by optimizing recommendations based on platform-specific peak engagement times.

## Valid Timing Values

The `timing` field accepts the following string values:

| Value | Description | Converted Hour (UTC) | Use Case |
|-------|-------------|---------------------|----------|
| `"now"` | Current time | Current hour (dynamic) | Immediate posting, real-time analysis |
| `"morning"` | Morning posting time | 9 (9:00 AM UTC) | Business hours, professional content |
| `"evening"` | Evening posting time | 18 (6:00 PM UTC) | After-work engagement, leisure content |
| Any other value | Default fallback | 14 (2:00 PM UTC) | General midday posting |

**Note**: The timing value is case-sensitive and should be provided as a lowercase string.

## How Timing Affects Analysis

### 1. Platform-Specific Optimization

Each platform has defined peak engagement hours when content performs better:

#### X (Twitter)
- **Peak Hours**: 9 AM, 12 PM, 5 PM, 6 PM UTC
- **Peak Days**: Monday, Tuesday, Wednesday, Thursday
- **Multiplier**: 1.20x engagement boost during peak hours
- **Confidence**: 85%

#### LinkedIn
- **Peak Hours**: 7 AM, 12 PM, 5 PM UTC
- **Peak Days**: Tuesday, Wednesday, Thursday
- **Multiplier**: 1.18x engagement boost
- **Confidence**: 88%

#### Instagram
- **Peak Hours**: 6 AM, 12 PM, 5 PM UTC
- **Peak Days**: Tuesday, Thursday
- **Multiplier**: 1.25x engagement boost
- **Confidence**: 0.80

#### TikTok
- **Peak Hours**: 6 AM, 2 PM, 7 PM, 8 PM UTC
- **Peak Days**: Friday, Saturday, Sunday
- **Multiplier**: 1.30x engagement boost
- **Confidence**: 82%

#### Facebook/Threads
- **Facebook Peak Hours**: 1 PM, 3 PM, 4 PM UTC
- **Facebook Peak Days**: Thursday, Friday
- **Threads Peak Hours**: 12 PM, 5 PM, 7 PM UTC
- **Threads Peak Days**: Wednesday, Thursday, Friday
- **Multiplier**: 1.10-1.15x engagement boost

### 2. Counterfactual Recommendations

When your specified timing is NOT during peak hours for the platform, the analysis will generate a counterfactual recommendation suggesting:

1. **Timing Optimization**: "Post at peak time (e.g., 5 PM)" with expected engagement improvement
2. **Specific Changes**: Shows before/after comparison (e.g., "Posted at 2 PM" → "Schedule for 5 PM")
3. **Impact Prediction**: Quantifies potential improvement (e.g., +20% engagement)

### 3. Cross-Platform Timing Strategy

The analysis may recommend different posting times for different platforms in the `cross_posting_strategy`:

```json
{
  "platform_intelligence": {
    "cross_posting_strategy": {
      "timing": {
        "linkedin": "morning",
        "x": "evening",
        "instagram": "afternoon"
      }
    }
  }
}
```

## API Request Examples

### Example 1: Morning Posting (Professional Content)
```json
{
  "content": "Excited to announce our new enterprise solution...",
  "platform": "linkedin",
  "timing": "morning"
}
```
**Effect**: Optimizes for 9 AM UTC posting, aligns with LinkedIn's business hours peak.

### Example 2: Evening Posting (Lifestyle Content)
```json
{
  "content": "Check out this amazing sunset from my adventure!",
  "platform": "instagram",
  "timing": "evening"
}
```
**Effect**: Optimizes for 6 PM UTC posting, targets after-work leisure browsing.

### Example 3: Real-Time Posting
```json
{
  "content": "Breaking: Major tech announcement...",
  "platform": "x",
  "timing": "now"
}
```
**Effect**: Uses current hour for analysis, may suggest waiting for peak time if not optimal.

## Response Impact

The timing affects these response fields:

1. **`analysis.score`**: Engagement score adjusted based on timing optimization
2. **`counterfactuals`**: May include timing optimization suggestions
3. **`platform_intelligence.decision_gates`**: Platform-specific timing gates evaluation
4. **`platform_intelligence.timing`**: Recommended timing per platform
5. **`explanations.why`**: May include timing-based reasoning

### Example Response with Timing Optimization

```json
{
  "counterfactuals": [
    {
      "change": "timing_optimization",
      "delta": 0.20,
      "explanation": "Post at peak time (5 PM) could improve engagement by 20%",
      "confidence": 0.85
    }
  ],
  "platform_intelligence": {
    "timing": {
      "linkedin": "morning",
      "x": "evening"
    }
  }
}
```

## Best Practices

1. **Professional/B2B Content**: Use `"morning"` for LinkedIn posts
2. **Consumer/Lifestyle Content**: Use `"evening"` for Instagram/TikTok
3. **Breaking News/Real-Time**: Use `"now"` for X (Twitter)
4. **Testing**: Try different timing values to see optimization recommendations
5. **Scheduling**: Use the counterfactual recommendations to plan posting schedule

## Technical Implementation Details

### Internal Processing Flow

1. **Input Parsing**: `timing` string → hour conversion via `timing_to_hour/1`
2. **Metadata Storage**: Converted hour stored as `current_hour` in `input_metadata`
3. **Counterfactual Engine**: Checks if current hour is in platform's peak hours
4. **Recommendation Generation**: If not peak time, suggests next available peak hour
5. **Score Adjustment**: Applies multiplier based on timing alignment

### Hour Conversion Logic (from `input.ex`)

```elixir
defp timing_to_hour("morning"), do: 9
defp timing_to_hour("evening"), do: 18
defp timing_to_hour("now"), do: DateTime.utc_now().hour
defp timing_to_hour(_), do: 14  # Default fallback
```

### Platform-Specific Peak Hours (from `counterfactual_engine.ex`)

The system maintains a comprehensive timing database for each platform, including:
- Peak engagement hours (UTC)
- Confidence levels for predictions
- Expected engagement multipliers
- Optimal posting days

## Notes and Limitations

1. **UTC Timezone**: All times are in UTC. Consider your target audience's timezone.
2. **Dynamic Updates**: Peak hours may be updated based on platform algorithm changes.
3. **Content Type Priority**: Some content types (breaking news) may override timing optimization.
4. **Platform Variations**: Different platforms have different engagement patterns.
5. **Confidence Levels**: Timing predictions have 70-88% confidence depending on platform.

## Future Enhancements

- Support for specific hour input (e.g., "15" for 3 PM)
- Timezone-aware recommendations
- Day-of-week optimization
- Seasonal adjustments
- Industry-specific timing patterns
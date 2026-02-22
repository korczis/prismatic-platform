# Sparkline CORE Test Harness

Local test harness for Sparkline CORE content analysis without UI. Tests determinism, measures performance, and provides human-readable summaries.

## Quick Start

```bash
# 1. Run CORE analysis with sample data
mix sparkline.core_test --input ./sparkline_samples/sample1.json --runs 5 --mode core

# 2. Check results
cat ./tmp/sparkline_core_last.json

# 3. Test LITE mode
mix sparkline.core_test --input ./sparkline_samples/sample1.json --runs 3 --mode lite
```

## Requirements

- **No external services required** - Pure Elixir CORE analysis
- **No database required** - In-memory processing only
- Prismatic application must be compilable (standard Elixir/Phoenix setup)

## Command Reference

### Basic Usage

```bash
mix sparkline.core_test --input <json_file> [options]
```

### Options

| Option | Description | Default | Example |
|--------|-------------|---------|---------|
| `--input`, `-i` | JSON input file path | **Required** | `./sparkline_samples/sample1.json` |
| `--runs`, `-r` | Number of runs for determinism check | `3` | `10` |
| `--mode`, `-m` | Analysis mode: `lite` or `core` | `core` | `lite` |

### Examples

```bash
# Test determinism with 10 runs
mix sparkline.core_test -i ./sparkline_samples/sample1.json -r 10

# Quick LITE mode test
mix sparkline.core_test -i ./sparkline_samples/sample1.json -m lite -r 5

# Single run (no determinism check)
mix sparkline.core_test -i ./sparkline_samples/sample1.json -r 1
```

## Input Format

JSON file with the following structure:

### Required Fields

```json
{
  "text": "Content to analyze (string, required)"
}
```

### Optional Fields

```json
{
  "text": "Your content here...",
  "mode": "core",
  "author": "author_id",
  "context": {
    "platform": "x",
    "confidence_score": 0.8,
    "expected_engagement": 2500,
    "follower_count": 5000,
    "current_hour": 14,
    "target_audience": "professional",
    "content_goal": "engagement",
    "iterations": 1000,
    "target_archetypes": ["builders", "managers"]
  },
  "options": []
}
```

### Supported Values

- **platform**: `"x"`, `"twitter"`, `"linkedin"`, `"instagram"`, `"tiktok"`, `"threads"`, `"facebook"`
- **target_audience**: `"general"`, `"professional"`, `"technical"`, `"creative"`
- **content_goal**: `"engagement"`, `"education"`, `"conversion"`, `"awareness"`
- **target_archetypes**: Array from `["builders", "managers", "skeptics", "lurkers"]`

## Output Format

### Console Output

```
🧪 Sparkline CORE Test Harness
Input: ./sparkline_samples/sample1.json
Runs: 5
Mode: core

🚀 Starting dependencies...
✅ Prismatic application started
📁 Loading input from ./sparkline_samples/sample1.json...
✅ Input loaded and validated (1247 chars)
🔄 Running CORE analysis 5 times...
  Run 1/5...
    ✅ Completed in 8234ms
  Run 2/5...
    ✅ Completed in 7891ms
...
🏁 All runs completed in 41250ms
🔍 Checking determinism across 5 runs...
✅ Determinism check PASSED - all runs identical

📊 === SUMMARY ===
Mode: core
Runs: 5
Total time: 41250ms
Avg time per run: 8250.0ms
Confidence score: 0.85
Top scenarios:
  1. headline_optimization: +23.0%
  2. timing_optimization: +25.0%
  3. format_optimization: +15.0%
Platform gates: ["viral_gate", "reach_gate", "engagement_gate"]
Determinism: ✅ PASS

💾 Raw output saved to ./tmp/sparkline_core_last.json
```

### Raw JSON Output

Full analysis results saved to `./tmp/sparkline_core_last.json`:

```json
{
  "mode": "core",
  "request_id": "sparkline_abc123",
  "timestamp": "2025-01-01T00:00:00Z",
  "orchestration_time_ms": 8.5,
  "lite_results": {
    "confidence_score": 0.85,
    "credibility": "high",
    "epistemic_factors": {...},
    "truth_claims": [...],
    "uncertainty_markers": [...]
  },
  "core_results": {
    "distribution": {...},
    "platform": {...},
    "counterfactual": {...},
    "audience": {...}
  },
  "summary": {
    "confidence_score": 0.85,
    "recommendation": "High confidence content..."
  },
  "metadata": {},
  "errors": [],
  "run_duration_ms": 8234
}
```

## Performance Expectations

| Mode | Expected Duration | Timeout |
|------|-------------------|---------|
| **LITE** | ~100ms | 2s |
| **CORE** | ~8s | 30s |

### Component Breakdown (CORE mode)

| Component | Target | Description |
|-----------|---------|-------------|
| Epistemic Confidence | <25ms | Content vs model confidence split |
| Distribution Simulator | <100ms | Monte Carlo engagement prediction |
| Platform Gates | <50ms | Algorithmic gate analysis |
| Counterfactual Engine | <150ms | "What if" scenario analysis |
| Audience Resonance | <50ms | Archetype modeling |

## Determinism Verification

The test harness runs the same input N times and verifies identical outputs:

- ✅ **PASS**: All runs produce identical results (excluding timing fields)
- ❌ **FAIL**: Results differ between runs (indicates non-deterministic behavior)

### What's Excluded from Comparison

Timing fields that are expected to vary:
- `run_duration_ms`
- `timestamp`
- `orchestration_time_ms`
- `metadata.start_time`, `metadata.end_time`, `metadata.processing_time`

### Debugging Non-Determinism

If determinism fails:

1. **Check for random number generation** without seeded state
2. **Verify timestamp usage** - should not affect core logic
3. **Review concurrent operations** - ensure proper synchronization
4. **Examine external data sources** - should be mocked or controlled

## Sample Files

### sample1.json

Content optimization platform launch announcement with:
- Rich formatting (emojis, bullet points)
- Technical terminology (AI, machine learning)
- Engagement hooks (statistics, benefits)
- Clear call-to-action
- Relevant hashtags
- Platform: X/Twitter
- Target: Professional audience

## Troubleshooting

### Common Issues

**"Input file not found"**
```bash
# Check file path
ls -la ./sparkline_samples/
# Ensure you're in the repository root
pwd
```

**"Failed to start Prismatic application"**
```bash
# Check dependencies
mix deps.get
mix compile
```

**"Invalid JSON"**
```bash
# Validate JSON syntax
cat ./sparkline_samples/sample1.json | jq .
```

**"Determinism check FAILED"**
- Expected behavior for some components during development
- Check console output for hints about non-deterministic sources
- Run with `--runs 1` to skip determinism check

### Performance Issues

**CORE mode timeout (>30s)**
- Check system resources (CPU, memory)
- Try LITE mode first: `--mode lite`
- Reduce iterations in context: `"iterations": 100`

**Memory usage**
- Monitor with: `mix sparkline.core_test --input file.json --runs 1`
- Large text inputs (>10KB) may require more memory

## Development Notes

- **CORE Contract**: Uses frozen v1.0.0 API (`Sparkline.Core.Orchestrator.analyze/1`)
- **No UI Dependencies**: Pure backend analysis without Phoenix LiveView
- **Zero Configuration**: No database setup or external services required
- **Seeded Randomization**: Ensures deterministic results for same inputs
- **Performance Monitoring**: Built-in timing and resource tracking

---

## 🌐 OpenAPI Testing Interface

**Alternative to CLI**: Browser-based testing with Swagger UI for non-developers

### Quick Access

```bash
# Start Sparkline server
cd ../sparkline
PORT=4002 mix phx.server

# Access interfaces in browser
# OpenAPI Specification: http://localhost:4002/api/openapi
# Swagger UI:           http://localhost:4002/api/swaggerui
```

### Features

- **Frozen v1.0.0 API Contract**: Single endpoint `POST /api/sparkline/v1/analyze`
- **Interactive Testing**: Browser-based Swagger UI for manual testing
- **Non-Developer Friendly**: No code required, user-friendly error messages
- **Deterministic Results**: Same input always produces identical output
- **LITE Mode**: ✅ Fast epistemic confidence analysis (~100ms) - **FULLY FUNCTIONAL**
- **CORE Mode**: ⚠️ Full system simulation (~8s) - **KNOWN LIMITATION** (CORE engine has structural issue)

### Endpoint Details

| Method | Endpoint | Description |
|--------|----------|-------------|
| `POST` | `/api/sparkline/v1/analyze` | Main analysis endpoint |
| `GET` | `/api/openapi` | OpenAPI 3.0 specification (JSON) |
| `GET` | `/api/swaggerui` | Interactive Swagger UI interface |

### Request Format

```json
{
  "content": "Content to analyze (1-10,000 characters)",
  "platform": "x",                    // Optional: x, linkedin, instagram, tiktok
  "timing": "evening",                // Optional: now, morning, evening
  "mode": "lite"                      // lite (working) or core (limited)
}
```

### Response Format

```json
{
  "meta": {
    "request_id": "sparkline_abc123",
    "engine_version": "1.0.0",
    "mode": "lite",
    "timestamp": "2025-12-29T18:51:37Z",
    "processing_time_ms": 0
  },
  "summary": {
    "confidence": 0.85,
    "warnings": ["Low confidence: 0.16 - results may be unreliable"],
    "top_scenario": "LITE mode - epistemic analysis only",
    "platform_gate": "Not available in LITE mode"
  },
  "raw": {
    "mode": "lite",
    "confidence_score": 0.85,
    "epistemic": {...},
    "recommendations": {...},
    "weak_signals": [...]
  }
}
```

### Browser Testing Steps

1. **Start Server**:
   ```bash
   cd ../sparkline && PORT=4002 mix phx.server
   ```

2. **Open Swagger UI**: Navigate to http://localhost:4002/api/swaggerui

3. **Test LITE Mode**:
   - Click on `POST /api/sparkline/v1/analyze`
   - Click "Try it out"
   - Replace example with:
   ```json
   {
     "content": "🚀 Just launched our new AI-powered content optimization platform! Built with cutting-edge machine learning algorithms.",
     "mode": "lite",
     "platform": "x"
   }
   ```
   - Click "Execute"
   - ✅ **Expected**: 200 response with epistemic analysis

4. **Verify Determinism**: Run the same request multiple times and confirm identical results

### Testing Examples

#### Example 1: Professional Content (LITE Mode)
```json
{
  "content": "🚀 Just launched our new AI-powered content optimization platform! After 18 months of development, we're finally ready to help content creators 10x their engagement. Built with cutting-edge machine learning algorithms that analyze millions of viral posts to predict what resonates with your audience.",
  "platform": "x",
  "timing": "evening",
  "mode": "lite"
}
```

#### Example 2: Short Content Test
```json
{
  "content": "Test content for analysis",
  "mode": "lite"
}
```

#### Example 3: LinkedIn Professional Post
```json
{
  "content": "Excited to share insights from our latest research on AI-driven content optimization. Key findings: personalization increases engagement by 73%, timing optimization can boost reach by 45%, and authentic storytelling remains the strongest predictor of viral potential. What strategies are you using to optimize your content? #ContentStrategy #AIOptimization",
  "platform": "linkedin",
  "mode": "lite"
}
```

### Known Limitations

| Mode | Status | Details |
|------|--------|---------|
| **LITE** | ✅ **FULLY FUNCTIONAL** | Epistemic confidence, weak signals, recommendations |
| **CORE** | ⚠️ **KNOWN LIMITATION** | UndefinedFunctionError in counterfactual engine |

**CORE Mode Issue**: The CORE engine has a structural bug where it tries to use Access behavior on a struct that doesn't implement it. This is a known limitation in the frozen v1.0.0 API.

**Recommendation**: Use LITE mode for all testing. LITE mode provides:
- Epistemic confidence analysis
- Content vs model confidence split
- Truth claims extraction
- Uncertainty markers identification
- Platform-specific recommendations
- Engagement prediction scoring

### Error Handling

The API provides user-friendly error messages:

```json
{
  "error": {
    "code": "invalid_content",
    "message": "Content field is required and must be a non-empty string",
    "details": "Provide content text between 1 and 10,000 characters"
  }
}
```

### Performance

| Mode | Expected Duration | Status |
|------|-------------------|--------|
| **LITE** | ~100ms | ✅ Reliable |
| **CORE** | ~8s | ❌ Crashes |

### Use Cases

- ✅ **Manual Testing**: Non-developers can test content via browser
- ✅ **Epistemic Validation**: Verify confidence and uncertainty detection
- ✅ **Determinism Verification**: Confirm consistent outputs
- ✅ **API Contract Testing**: Validate request/response format
- ✅ **Platform Optimization**: Test different platforms and timing
- ❌ **Full System Simulation**: Not available due to CORE mode limitation

### Integration Notes

This OpenAPI interface serves as the **SINGLE SOURCE OF TRUTH** for:
- Manual testing workflows
- Future UI integration validation
- API contract verification
- Non-developer content analysis testing

The browser-based interface complements the CLI testing harness documented above, providing different interaction patterns for different user types.

---

## Related Documentation

- [Sparkline Core Architecture](../apps/prismatic/lib/sparkline/core/orchestrator.ex)
- [Main Platform README](../CLAUDE.md)
- [Epistemic Confidence Module](../apps/prismatic/lib/sparkline/core/epistemic_confidence.ex)
- [Counterfactual Engine](../apps/prismatic/lib/sparkline/core/counterfactual_engine.ex)
- [OpenAPI Controller](../sparkline/lib/sparkline_web/controllers/sparkline_analyze_controller.ex)
- [OpenAPI Schemas](../sparkline/lib/sparkline_web/schemas/sparkline_analyze_api.ex)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

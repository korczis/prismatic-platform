# STRATEGIC LLM ALWAYS-ON BENCHMARKING PLAN

## 1. CURRENT STATE ANALYSIS

### 1.1 Interpretation Triggering Mechanism
**Current Implementation:**
- **Parameter:** `interpret=true` in request body
- **Processing:** Extracted in controller, passed to `ResponseFormatter.format_response/3`
- **Backend:** `InterpretationLLM.interpret/1` called conditionally
- **Default:** Interpretation is OFF by default (interpret=false)

### 1.2 Request Flow
```bash
# Current smoke.sh request
curl -X POST "$BASE_URL/api/v1/analyze_jwt" \
  -d '{
    "content": "$content",
    "image_url": "$image_url",
    "metadata": {...},
    "platform": "$platform",
    "title": "$title"
    # NO interpret flag - defaults to false
  }'
```

### 1.3 Response Structure
- **Without interpretation:** Template-based fallback
- **With interpretation:** LLM-generated explanations
- **Evidence:** `meta.warnings` contains `interpretation_llm_used` or `interpretation_fallback`

## 2. STRATEGIC PLAN: ALWAYS-ON INTERPRETATION

### 2.1 Implementation Approach
**PHASE 1: Script-Level Always-On (NO BACKEND CHANGES)**
```bash
# Modified request with interpretation flag
PAYLOAD=$(jq -n \
  --arg content "$CONTENT" \
  --arg image_url "$IMAGE_URL" \
  --arg platform "$PLATFORM" \
  --arg title "$TITLE" \
  --arg campaign "$CAMPAIGN" \
  '{
    content: $content,
    image_url: $image_url,
    metadata: { campaign: $campaign },
    platform: $platform,
    title: $title,
    interpret: true  # ALWAYS-ON INTERPRETATION
  }')
```

### 2.2 Evidence-Based Validation
**Response Indicators:**
```json
{
  "meta": {
    "warnings": [
      {
        "code": "interpretation_llm_used",    // SUCCESS
        "message": "LLM interpretation was used for this response",
        "details": {"provider": "anthropic"}
      }
    ]
  },
  "interpretation": {
    "headline": "...",      // LLM-generated
    "summary": "...",       // LLM-generated
    "what_is_happening": "...",  // LLM-generated
    "why_this_limits": "..."     // LLM-generated
  }
}
```

**Fallback Indicators:**
```json
{
  "meta": {
    "warnings": [
      {
        "code": "interpretation_fallback",  // FALLBACK
        "message": "LLM interpretation unavailable, using template-based fallback",
        "details": {"reason": "..."}
      }
    ]
  }
}
```

## 3. BATCH BENCHMARK ARCHITECTURE

### 3.1 Design Principles
- **Pure JSON stdout:** No contamination with progress messages
- **Stderr for metadata:** Progress, stats, summaries
- **Evidence-driven:** Track LLM success/failure rates
- **Backward compatible:** Works with existing smoke.sh

### 3.2 Implementation Design

#### 3.2.1 Benchmark Script (`scripts/benchmark_llm.sh`)
```bash
#!/bin/bash

# Input: CSV or JSON file with test cases
# Output: JSON array to stdout, summary to stderr

set -e

# Configuration
SMOKE_SCRIPT="./scripts/smoke.sh"
BENCHMARK_DIR="./scripts/_benchmark_runs"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

# Parse arguments
INPUT_FILE="${1:-benchmark_cases.json}"
PARALLEL="${2:-1}"  # Sequential by default

# Create benchmark directory
mkdir -p "$BENCHMARK_DIR"

# Main benchmark logic
run_benchmark() {
    local results=()
    local total=0
    local llm_success=0
    local llm_failure=0

    # Read test cases
    while IFS= read -r test_case; do
        content=$(echo "$test_case" | jq -r '.content')
        image_url=$(echo "$test_case" | jq -r '.image_url // empty')
        platform=$(echo "$test_case" | jq -r '.platform // "linkedin"')

        # Run smoke test with interpretation
        response=$($SMOKE_SCRIPT "$content" \
            ${image_url:+--image-url "$image_url"} \
            --platform "$platform" \
            --interpret 2>/dev/null)

        # Extract evidence
        interpretation_code=$(echo "$response" | jq -r '.meta.warnings[] | select(.code | startswith("interpretation")) | .code')

        # Track statistics
        ((total++))
        if [[ "$interpretation_code" == "interpretation_llm_used" ]]; then
            ((llm_success++))
        else
            ((llm_failure++))
        fi

        # Add to results
        results+=("$response")

        # Progress to stderr
        echo "Progress: $total processed, $llm_success LLM success, $llm_failure fallback" >&2
    done < <(jq -c '.[]' "$INPUT_FILE")

    # Output JSON array to stdout
    printf '%s\n' "${results[@]}" | jq -s '.'

    # Summary to stderr
    echo "=== BENCHMARK COMPLETE ===" >&2
    echo "Total: $total" >&2
    echo "LLM Success: $llm_success ($(bc -l <<< "scale=2; $llm_success*100/$total")%)" >&2
    echo "Fallbacks: $llm_failure ($(bc -l <<< "scale=2; $llm_failure*100/$total")%)" >&2
}

# Execute benchmark
run_benchmark
```

### 3.3 Test Case Structure
```json
[
  {
    "id": "test_001",
    "content": "Breaking: New AI breakthrough changes everything",
    "image_url": "https://example.com/image.jpg",
    "platform": "linkedin",
    "expected_interpretation_type": "llm",
    "tags": ["tech", "breaking_news"]
  },
  {
    "id": "test_002",
    "content": "Check out our latest product update",
    "platform": "twitter",
    "expected_interpretation_type": "llm",
    "tags": ["product", "update"]
  }
]
```

## 4. MODIFIED SMOKE.SH FOR ALWAYS-ON

### 4.1 Required Changes
```diff
+ # Add --interpret flag support
+ INTERPRET=false  # Default off for backward compatibility
+
  while [ $# -gt 0 ]; do
      case "$1" in
+         --interpret)
+             INTERPRET=true
+             shift
+             ;;
          --summary)
              SHOW_SUMMARY=true
              shift
              ;;

  PAYLOAD=$(jq -n \
      --arg content "$CONTENT" \
      --arg image_url "$IMAGE_URL" \
      --arg platform "$PLATFORM" \
      --arg title "$TITLE" \
      --arg campaign "$CAMPAIGN" \
+     --argjson interpret "$INTERPRET" \
      '{
          content: $content,
          image_url: $image_url,
          metadata: { campaign: $campaign },
          platform: $platform,
          title: $title,
+         interpret: $interpret
      }')
```

### 4.2 Evidence Extraction
```bash
# Extract interpretation evidence
INTERPRETATION_STATUS=$(echo "$ANALYSIS_RESPONSE" | \
    jq -r '.meta.warnings[] | select(.code | startswith("interpretation")) | .code' 2>/dev/null)

if [ "$SHOW_SUMMARY" = true ]; then
    if [ "$INTERPRETATION_STATUS" = "interpretation_llm_used" ]; then
        echo -e "${GREEN}✅ LLM Interpretation Active${NC}" >&2
    else
        echo -e "${YELLOW}⚠️ Using Fallback Interpretation${NC}" >&2
    fi
fi
```

## 5. RISK ASSESSMENT & MITIGATION

### 5.1 Identified Risks
| Risk | Impact | Mitigation |
|------|--------|------------|
| API Key Missing | LLM fails, fallback used | Monitor fallback rate |
| Timeout (5s) | Delayed responses | Track timeout frequency |
| Cost Increase | Higher Anthropic bills | Monitor usage metrics |
| Backward Compatibility | Existing scripts break | Default interpret=false |

### 5.2 Rollback Strategy
1. **Feature Flag:** Keep interpret parameter optional
2. **Default Off:** Maintain current default behavior
3. **Gradual Rollout:** Test with subset first
4. **Monitoring:** Track LLM success rates

## 6. IMPLEMENTATION TIMELINE

### Phase 1: Script Enhancement (Day 1)
- [ ] Add --interpret flag to smoke.sh
- [ ] Test with single requests
- [ ] Verify evidence in responses

### Phase 2: Benchmark Framework (Day 2-3)
- [ ] Create benchmark_llm.sh
- [ ] Design test case format
- [ ] Build initial test suite

### Phase 3: Validation & Metrics (Day 4-5)
- [ ] Run benchmark suite
- [ ] Analyze LLM success rates
- [ ] Document findings

### Phase 4: Production Rollout (Day 6-7)
- [ ] Update documentation
- [ ] Deploy to staging
- [ ] Monitor metrics

## 7. SUCCESS CRITERIA

### 7.1 Technical Metrics
- **LLM Success Rate:** >80% of requests use LLM interpretation
- **Response Time:** <6s p95 (within timeout)
- **Fallback Rate:** <20% template fallbacks
- **Error Rate:** <1% failures

### 7.2 Quality Metrics
- **Interpretation Quality:** Human-readable, contextual
- **Consistency:** Similar inputs → similar interpretations
- **Relevance:** Interpretations match viral analysis

## 8. MONITORING & OBSERVABILITY

### 8.1 Key Metrics to Track
```bash
# Extract metrics from batch run
jq '[.[] | .meta.warnings[] | select(.code | startswith("interpretation")) | .code] |
    group_by(.) |
    map({code: .[0], count: length}) |
    map({(.code): .count}) |
    add' benchmark_results.json
```

### 8.2 Alert Conditions
- LLM success rate drops below 70%
- Average response time exceeds 7s
- Anthropic API errors spike

## 9. FUTURE ENHANCEMENTS

### 9.1 Advanced Features
- **Caching:** Cache LLM interpretations by content hash
- **Batch API:** Use Anthropic batch endpoints for cost savings
- **A/B Testing:** Compare template vs LLM quality
- **Custom Models:** Fine-tune for viral analysis domain

### 9.2 Cost Optimization
- **Request Batching:** Group similar requests
- **Smart Routing:** Use LLM only for high-value requests
- **Model Selection:** Use Haiku for simple, Opus for complex

## 10. CONCLUSION

This strategic plan enables always-on LLM interpretation with:
- **Zero backend changes** required
- **Full backward compatibility** maintained
- **Evidence-based validation** throughout
- **Gradual, safe rollout** strategy

The approach prioritizes:
1. **Immediate value:** Script-level implementation today
2. **Measurability:** Clear success/failure signals
3. **Safety:** Default-off with opt-in activation
4. **Scalability:** Batch processing architecture ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

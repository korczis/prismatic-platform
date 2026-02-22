# STAGING-FAITHFUL LOCAL ANALYSIS IMPLEMENTATION PLAN

## Executive Summary
Complete implementation plan for LOCAL staging-faithful end-to-end analysis capability with Anthropic interpretation and Cloudinary image handling, WITHOUT adding HTTP endpoints or altering authentication behavior.

## 1. STAGING PIPELINE MAPPING (Evidence-Based)

| Component | Location | Purpose |
|-----------|----------|---------|
| **Route Definition** | `router.ex:307` | POST `/api/v1/analyze_jwt` - JWT-based analysis endpoint |
| **Controller Action** | `analysis_controller.ex:388-466` | `create_jwt/2` - Main entry point |
| **Service Modules** | | |
| - Analysis Creation | `lib/sparkline/analysis.ex:15-82` | `create_analysis/1` - Creates and starts async processing |
| - Analysis Execution | `lib/sparkline/analysis.ex:87-176` | `execute_analysis_safe/1` - Safe pipeline execution |
| - Core Analyzer | `lib/sparkline/analysis/analyzer.ex:33-64` | `analyze/1` - Main orchestration |
| - Core Engine | `lib/sparkline/analysis/analyzer.ex:72-150` | `analyze_core/1` - Core mode processing |
| **Cloudinary Processing** | | |
| - Gateway | `lib/sparkline/image/cloudinary_gateway.ex:45-92` | URL transformation through CDN |
| - Uploader | `lib/sparkline/image/cloudinary_uploader.ex:33-40` | Direct upload capability |
| - Controller Integration | `sparkline_analyze_controller.ex:905-975` | `ingest_and_analyze_image/2` |
| **Anthropic Integration** | | |
| - Vision Analysis | `lib/sparkline/vision/analyzer.ex:148-200` | Main vision pipeline |
| - Perception Layer | `lib/sparkline/vision/perception.ex:41-55` | OCR + Vision LLM coordination |
| - Anthropic Provider | `lib/sparkline/vision/providers/anthropic.ex` | Claude Vision API |
| - Interpretation LLM | `lib/sparkline/analysis/interpretation_llm.ex:46-84` | Claude text interpretation |
| **Response Formatting** | | |
| - Main Formatter | `sparkline_analyze_controller.ex:1322-1433` | `format_response/3` |
| - Interpretation Layer | `sparkline_analyze_controller.ex:1365-1394` | LLM vs template fallback |

## 2. STAGING ENVIRONMENT REQUIREMENTS

### Required Environment Variables

| Variable | Read Location | Purpose | Format |
|----------|--------------|---------|--------|
| **ANTHROPIC_API_KEY** | `interpretation_llm.ex:90`, `config/runtime.exs:3-4` | Claude API access | `sk-ant-api03-XXX` |
| **CLOUDINARY_CLOUD_NAME** | `cloudinary_gateway.ex:45`, `cloudinary_uploader.ex:45-49` | CDN namespace | String (e.g., "mycloud") |
| **CLOUDINARY_UPLOAD_PRESET** | `cloudinary_uploader.ex:100-101` | Unsigned upload config | String |
| **CLOUDINARY_API_KEY** | `cloudinary_uploader.ex:104-107` | Signed upload (optional) | String |
| **CLOUDINARY_API_SECRET** | `cloudinary_uploader.ex:105-107` | Signed upload (optional) | String |

### Safe Defaults When Missing

```elixir
# Vision Analysis (analyzer.ex:84-130)
- Falls back to text-only analysis if ANTHROPIC_API_KEY missing
- Returns {:error, :anthropic_api_key_missing} status

# Cloudinary Gateway (cloudinary_gateway.ex:45-52)
- Returns {:error, :cloudinary_not_configured} if CLOUDINARY_CLOUD_NAME missing
- Staging gracefully degrades to direct URL fetch

# Interpretation LLM (interpretation_llm.ex:66-84)
- Returns {:error, :api_key_missing} if ANTHROPIC_API_KEY missing
- Controller falls back to template-based interpretation (sparkline_analyze_controller.ex:1373-1389)
```

## 3. LOCAL RUNNER DESIGN (Mix Task Approach - RECOMMENDED)

### Option A: Mix Task Implementation ✅

**File**: `lib/mix/tasks/analyze_local.ex`

```elixir
defmodule Mix.Tasks.AnalyzeLocal do
  use Mix.Task

  @shortdoc "Run staging-faithful analysis locally"

  @moduledoc """
  Runs complete analysis pipeline locally, matching staging behavior exactly.

  ## Usage
      mix analyze_local --content "text" [--image-url URL] [--interpret]
      mix analyze_local --file content.json [--interpret]

  ## Options
      --content     Text content to analyze
      --image-url   Optional image URL for vision analysis
      --image-file  Local image file path
      --platform    Target platform (linkedin, x, instagram, etc.)
      --interpret   Enable LLM interpretation (requires ANTHROPIC_API_KEY)
      --file        JSON file with full request body
      --workspace   Workspace ID (defaults to test workspace)
  """

  def run(args) do
    # Start application
    Mix.Task.run("app.start")

    # Parse arguments
    {opts, _, _} = OptionParser.parse(args,
      switches: [
        content: :string,
        image_url: :string,
        image_file: :string,
        platform: :string,
        interpret: :boolean,
        file: :string,
        workspace: :string
      ]
    )

    # Build input matching controller structure
    input = build_input_from_opts(opts)

    # Execute through exact same pipeline as staging
    result = execute_staging_faithful_analysis(input, opts)

    # Output formatted result
    output_result(result, opts)
  end

  defp execute_staging_faithful_analysis(input, opts) do
    # 1. Input validation (same as controller)
    with {:ok, validated_input} <- Sparkline.Analysis.Input.validate(input),

         # 2. Validity gate check
         validity_result <- Sparkline.Analysis.ValidityGateIntegration.check_content_validity(validated_input),
         :ok <- handle_validity_result(validity_result),

         # 3. Image processing if present (exact staging logic)
         {:ok, enriched_input} <- process_image_if_present(validated_input),

         # 4. Build analysis struct
         analysis <- build_analysis_from_input(enriched_input),

         # 5. Execute core analysis (synchronous for local)
         {:ok, result} <- Sparkline.Analysis.Analyzer.analyze(analysis) do

      # 6. Format response (exact staging format)
      format_response(result, enriched_input, opts[:interpret])
    end
  end

  defp process_image_if_present(input) do
    if Sparkline.Analysis.Input.requires_vision?(input) do
      # Handle local file upload to Cloudinary if needed
      enriched = case input do
        %{image_file: file_path} when not is_nil(file_path) ->
          {:ok, url} = Sparkline.Image.CloudinaryUploader.upload(file_path)
          %{input | image_url: url, image_file: nil}

        %{image_url: url} when not is_nil(url) ->
          # Transform through Cloudinary gateway (staging behavior)
          {:ok, cdn_url} = Sparkline.Image.CloudinaryGateway.transform_url(url)
          %{input | image_url: cdn_url}

        _ -> input
      end

      # Run vision analysis
      analyze_vision_locally(enriched)
    else
      {:ok, input}
    end
  end
end
```

### Option B: Local Phoenix Bypass (Not Recommended)

Would require:
- Creating parallel controller paths
- Duplicating authentication logic
- Risk of drift from staging behavior

## 4. STAGING-FAITHFULNESS GUARANTEES

### Entrypoint Enforcement
```elixir
# Use exact same service modules as staging:
- Sparkline.Analysis.Input.validate/1 (input validation)
- Sparkline.Analysis.ValidityGateIntegration.check_content_validity/1 (3-tier validity)
- Sparkline.Analysis.Analyzer.analyze_core/1 (core engine)
- Sparkline.Analysis.InterpretationLLM.interpret/1 (LLM interpretation)
```

### Config Resolution Matching
```elixir
# Read from same sources in same priority:
1. System.get_env("ANTHROPIC_API_KEY")
2. Application.get_env(:sparkline, :anthropic_api_key)
3. Fallback to template interpretation
```

### Provider Module Usage
```elixir
# Exact provider resolution logic:
- Sparkline.Vision.ProviderResolver.resolve_provider/1
- Enforces Anthropic-only for vision (analyzer.ex:92-116)
- No OpenAI fallback allowed
```

### Drift Risk Assessment

| Risk Area | Mitigation |
|-----------|------------|
| Input validation logic | Reuse `Sparkline.Analysis.Input` module directly |
| Analysis pipeline | Call `Analyzer.analyze_core/1` unchanged |
| Response formatting | Use controller's `format_response/3` helper |
| Config reading | Use same env var names and fallback logic |

## 5. IMPLEMENTATION DESIGN DIFFS

### New Files Required

1. **Mix Task**: `lib/mix/tasks/analyze_local.ex` (~300 lines)
   - Argument parsing
   - Input building
   - Pipeline orchestration
   - Result formatting

2. **Local Helper Module**: `lib/sparkline/local/analysis_runner.ex` (~200 lines)
   - Shared logic between mix task and tests
   - Image file handling
   - Result comparison utilities

### Modified Files

**NONE** - All existing HTTP/auth code remains untouched

### Dependencies on Existing Modules

```elixir
# Direct usage without modification:
- Sparkline.Analysis.Input
- Sparkline.Analysis.Analyzer
- Sparkline.Analysis.ValidityGateIntegration
- Sparkline.Analysis.InterpretationLLM
- Sparkline.Image.CloudinaryGateway
- Sparkline.Image.CloudinaryUploader
- Sparkline.Vision.Analyzer
```

## 6. EQUIVALENCE TEST DESIGN

### Test Suite Structure

```elixir
defmodule Sparkline.Local.EquivalenceTest do
  use ExUnit.Case

  describe "entrypoint verification" do
    test "uses same Input.validate/1 as staging" do
      # Verify module loading and function signatures
    end

    test "uses same Analyzer.analyze_core/1 as staging" do
      # Verify pipeline steps match
    end
  end

  describe "provider invocation" do
    test "Anthropic vision called with same params" do
      # Mock and verify API calls
    end

    test "Cloudinary gateway transforms URLs identically" do
      # Test URL transformation logic
    end
  end

  describe "JSON output validation" do
    test "response structure matches staging exactly" do
      # Deep comparison of JSON shapes
    end

    test "semantic fields have equivalent values" do
      # Verify scores, decisions, interpretations
    end
  end
end
```

### Validation Commands

```bash
# Run local analysis
mix analyze_local --content "Test content" --interpret

# Compare with staging (requires staging API key)
./scripts/compare_staging_local.sh "Test content"

# Run full equivalence test suite
mix test test/sparkline/local/equivalence_test.exs
```

## 7. IMPLEMENTATION PRIORITY

### Phase 1: Core Pipeline (Day 1)
- [ ] Create mix task skeleton
- [ ] Implement input building
- [ ] Wire up analysis pipeline
- [ ] Add basic output formatting

### Phase 2: Image Support (Day 2)
- [ ] Add Cloudinary integration
- [ ] Implement local file upload
- [ ] Test vision analysis flow

### Phase 3: Interpretation (Day 3)
- [ ] Add LLM interpretation flag
- [ ] Handle fallback gracefully
- [ ] Test with/without API key

### Phase 4: Testing (Day 4)
- [ ] Create equivalence tests
- [ ] Add comparison script
- [ ] Document usage

## 8. USAGE EXAMPLES

### Basic Text Analysis
```bash
mix analyze_local --content "Just launched our AI platform!" --platform linkedin
```

### With Image URL
```bash
mix analyze_local --content "Check this out!" \
  --image-url "https://example.com/image.jpg" \
  --platform instagram \
  --interpret
```

### With Local Image
```bash
mix analyze_local --content "Amazing sunset" \
  --image-file "/path/to/sunset.jpg" \
  --platform instagram
```

### From JSON File
```bash
cat > request.json << EOF
{
  "content": "Test content",
  "image_url": "https://example.com/test.jpg",
  "platform": "linkedin",
  "interpret": true
}
EOF

mix analyze_local --file request.json
```

## 9. SUCCESS CRITERIA

✅ **Functional Requirements**
- Runs complete analysis pipeline locally
- Supports text, image, and combined analysis
- Includes Anthropic interpretation when configured
- Processes images through Cloudinary when available

✅ **Non-Functional Requirements**
- ZERO changes to HTTP endpoints
- ZERO changes to authentication
- Exact same JSON response structure
- Graceful degradation when services unavailable

✅ **Testing Requirements**
- Automated equivalence tests pass
- Manual comparison with staging shows <5% variance
- All existing tests continue passing

## CONCLUSION

This plan provides a complete, evidence-based implementation strategy for local staging-faithful analysis. The Mix task approach ensures:

1. **Complete isolation** from HTTP/auth layers
2. **Direct reuse** of staging service modules
3. **Exact fidelity** to staging behavior
4. **Zero risk** to production code

The implementation can be completed in 4 days with comprehensive testing and documentation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# DECISION LAYER MISSING FIX - ROOT CAUSE AND SOLUTION

## ROOT CAUSE IDENTIFIED

The extensions.decision_layer field is missing for JWT endpoints due to incorrect data being passed to DecisionLayerV2.interpret in the add_decision_layer_extension function.

### The Bug

In `lib/sparkline_web/controllers/api/v1/analysis_json.ex` line 1511:

```elixir
# WRONG - passing raw result_data
decision_layer_data = Sparkline.Analysis.DecisionLayerV2.interpret(analysis.result_data)
```

Should be:

```elixir
# CORRECT - passing the formatted response
decision_layer_data = Sparkline.Analysis.DecisionLayerV2.interpret(response)
```

### Why This Happens

1. **API Key Path (WORKS)**:
   - SparklineAnalyzeController → ResponseFormatter.format_response
   - ResponseFormatter builds extensions correctly with the formatted data

2. **JWT Path (BROKEN)**:
   - AnalysisController → AnalysisJSON.canonical
   - add_decision_layer_extension tries to use raw analysis.result_data
   - DecisionLayerV2.interpret can't find the required fields

## THE FIX

Three changes needed:

1. **Fix add_decision_layer_extension to pass response not raw data**
2. **Ensure ResponseFormatter is always used for completed analyses**
3. **Add proper tests to prevent regression**

## Files to Modify

1. `lib/sparkline_web/controllers/api/v1/analysis_json.ex` - Fix decision layer function
2. `lib/sparkline/analysis/response_formatter.ex` - Ensure conn passthrough
3. Test file to verify fix works

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

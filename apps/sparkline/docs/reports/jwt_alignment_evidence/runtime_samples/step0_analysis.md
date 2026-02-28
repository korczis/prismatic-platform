# Step 0 Analysis: Pre-State Runtime JSON Evidence

## Timestamp: 2026-01-16 14:12:00 UTC

## 1. Current State Analysis

### Runtime JSON Output Location
- **File**: `docs/reports/samples/runtime_text.json`
- **Current Format**:
  ```json
  {
    "meta": {
      "input_type": "text"  // STRING value
    }
  }
  ```

### Code Location for Fix
- **Primary File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- **Line 280**: `input_type: meta["input_type"],`
- **Line 299**: `input_type: meta["input_type"],` (duplicate in second render_meta function)

## 2. Golden Standard Requirements

Based on JWT contract specification, `meta.input_type` must be an integer enum:
- `0` = text
- `1` = image
- `2` = combined (text + image)

## 3. Current vs Required Mapping

| Current String Value | Required Integer Value |
|---------------------|----------------------|
| "text"              | 0                    |
| "image"             | 1                    |
| "combined"          | 2                    |

## 4. Evidence Files Captured

### Golden Standard
- **Location**: `docs/reports/samples/golden.json`
- **Status**: EXISTS and verified
- **Note**: Golden standard shows JWT analyzer format but doesn't include input_type field

### Runtime Samples
- `runtime_text.json`: Shows `"input_type": "text"` (string)
- `runtime_image.json`: Shows `"input_type": "image"` (string)
- `runtime_rejected_image.json`: Shows `"input_type": "image"` (string)

## 5. Failed Capture Attempts

### JWT Analysis Test
- **Command**: `mix test test/sparkline_web/controllers/api/v1/jwt_analysis_test.exs`
- **Result**: File does not exist
- **Timestamp**: 2026-01-16 14:11:00

### Canonical Output Test
- **Command**: `mix test test/sparkline_web/controllers/api/v1/canonical_output_test.exs`
- **Result**: Tests failed due to workspace constraint errors
- **Timestamp**: 2026-01-16 14:11:15

## 6. Target Implementation

The fix must be implemented in `analysis_json.ex` at lines 280 and 299 where the function needs to:

1. Take the string value from `meta["input_type"]`
2. Map it to integer enum:
   - "text" → 0
   - "image" → 1
   - "combined" → 2
3. Return the integer value in the JSON response

## 7. Verification Requirements

After implementation, the runtime JSON should output:
```json
{
  "meta": {
    "input_type": 0  // INTEGER for text
  }
}
```

Instead of:
```json
{
  "meta": {
    "input_type": "text"  // STRING
  }
}
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

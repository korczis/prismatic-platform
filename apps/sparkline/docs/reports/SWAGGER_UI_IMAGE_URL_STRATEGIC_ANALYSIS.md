# Strategic Analysis: SwaggerUI Image URL Enhancement

## Mission Overview
Enhance Sparkline's SwaggerUI to support image analysis testing with `image_url` field and ready-to-click examples for TEXT/IMAGE/COMBINED modes.

## Current State Analysis

### A. Architecture Discovery

#### 1. OpenApiSpex Structure
- **Controller**: `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex`
  - Uses `OpenApiSpex.ControllerSpecs`
  - Operation defined with `operation(:analyze, ...)`
  - Request body references `SparklineAnalyzeRequest` schema

#### 2. Schema Definition
- **Location**: `/lib/sparkline_web/schemas/sparkline_analyze_api.ex`
  - Module: `SparklineAnalyzeApi.AnalyzeRequest`
  - Current structure uses `oneOf` for validation modes (lines 32-58)
  - Has `image_url` and `image_base64` defined in schema BUT NOT rendered in JSON

#### 3. OpenAPI Spec Serving
- **Spec Module**: `/lib/sparkline_web/api_spec.ex`
  - Registers schemas in `components.schemas`
  - Schema reference: `SparklineAnalyzeApi.AnalyzeRequest.schema()`

#### 4. Static JSON Generation
- **Mix Task**: `mix sparkline.openapi.generate`
- **Output**: `/priv/static/openapi.json`
- **SwaggerUI Route**: `GET /api/swaggerui` → reads `/api/openapi`

### B. Current Problems Identified

1. **Missing Image Fields in JSON**
   - The schema DEFINES `image_url` and `image_base64` (lines 69-80)
   - But generated `openapi.json` DOES NOT include these fields
   - Root cause: `oneOf` structure is not being properly rendered

2. **Complex oneOf Schema**
   - Current schema uses `oneOf` with 3 variants (text-only, image-only, combined)
   - This causes SwaggerUI rendering issues
   - The `oneOf` is evaluated server-side but not client-side in SwaggerUI

3. **No Request Examples**
   - No `examples` defined in requestBody
   - Only a single `example` in the schema
   - SwaggerUI cannot show different input modes

### C. Controller Validation
The controller properly handles:
- `image_url` validation (lines 151-161)
- `image_base64` validation (lines 229-249)
- XOR validation (lines 251-260)
- Processing via `Input.from_params()` and `Input.validate()`

## Strategic Solution Design

### Phase 1: Simplify Schema Structure

**Problem**: The `oneOf` structure prevents proper field rendering in SwaggerUI.

**Solution**: Flatten the schema with optional fields and document constraints.

```elixir
# SparklineAnalyzeApi.AnalyzeRequest - SIMPLIFIED STRUCTURE
OpenApiSpex.schema(%{
  title: "SparklineAnalyzeRequest",
  description: """
  Content analysis request for Sparkline CORE engine with optional image support.

  Supports three modes:
  - TEXT ONLY: Provide 'content' field only
  - IMAGE ONLY: Provide 'image_url' OR 'image_base64' only
  - COMBINED: Provide 'content' AND ('image_url' OR 'image_base64')

  Note: image_url and image_base64 are mutually exclusive.
  """,
  type: :object,
  properties: %{
    content: %Schema{...},      # Optional
    image_url: %Schema{...},    # Optional
    image_base64: %Schema{...}, # Optional
    platform: %Schema{...},
    timing: %Schema{...}
  },
  # No required fields at schema level - controller validates modes
  required: []
})
```

### Phase 2: Add Request Examples

**Location**: Controller operation definition

```elixir
operation(:analyze,
  # ...
  request_body: {
    "Content analysis request",
    "application/json",
    %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineAnalyzeRequest"},
    examples: %{
      "text_only" => %{
        summary: "Text-only analysis",
        description: "Analyze text content for virality and engagement",
        value: %{
          content: "🚀 Just launched our new AI platform!",
          platform: "linkedin"
        }
      },
      "image_only_url" => %{
        summary: "Image-only analysis via URL",
        description: "Analyze image from HTTPS URL",
        value: %{
          image_url: "https://images.unsplash.com/photo-1516035069371-29a1b244cc32",
          platform: "instagram"
        }
      },
      "combined_text_and_image_url" => %{
        summary: "Combined text + image analysis",
        description: "Analyze both text and image together",
        value: %{
          content: "Check out this amazing sunset! 🌅",
          image_url: "https://images.unsplash.com/photo-1506905925346-21bda4d32df4",
          platform: "instagram"
        }
      }
    }
  }
)
```

### Phase 3: Update Schema with Better Examples

```elixir
properties: %{
  image_url: %Schema{
    type: :string,
    description: """
    URL of image to analyze (HTTPS required).
    Limits: max 10MB, max 4096x4096, max 12MP.
    Formats: PNG, JPEG, WebP only (no GIFs).
    Mutually exclusive with image_base64.
    """,
    pattern: "^https://.*",
    example: "https://images.unsplash.com/photo-1516035069371-29a1b244cc32"
  }
}
```

## Implementation Plan

### Step 1: Update Schema Definition
**File**: `/lib/sparkline_web/schemas/sparkline_analyze_api.ex`

1. Remove the `oneOf` structure (lines 32-58)
2. Make all fields in `properties` with no `required` array
3. Add clear XOR documentation in description
4. Keep existing field definitions (lines 60-95)

### Step 2: Fix Request Body Examples
**File**: `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex`

1. Modify `operation(:analyze)` definition (lines 49-92)
2. Change `request_body` to include `examples` map
3. Add 3 example configurations

### Step 3: Regenerate OpenAPI JSON
```bash
# Clear any caching
rm priv/static/openapi.json

# Regenerate
mix sparkline.openapi.generate

# Verify fields are present
jq '.components.schemas.SparklineAnalyzeRequest.properties | keys' priv/static/openapi.json
# Should show: ["content", "image_base64", "image_url", "platform", "timing"]
```

### Step 4: Test in SwaggerUI
```bash
# Start server
mix phx.server

# Open SwaggerUI
open http://localhost:4000/api/swaggerui

# Verify:
# 1. All fields visible in schema
# 2. Examples dropdown appears
# 3. Each example populates correctly
# 4. Requests work with 200/400 responses
```

## Risk Mitigation

### 1. Backward Compatibility
- Controller validation logic unchanged
- Same error responses
- API behavior identical

### 2. SwaggerUI Rendering
- Simplified schema avoids complex oneOf
- Standard optional fields render reliably
- Examples provide clear usage patterns

### 3. Validation Consistency
- Controller-side validation remains authoritative
- Schema documents constraints but doesn't enforce
- Clear error messages guide users

## Test Strategy

### 1. Schema Validation
```elixir
# Test that schema includes all fields
test "schema includes image_url field" do
  schema = SparklineAnalyzeApi.AnalyzeRequest.schema()
  assert Map.has_key?(schema.properties, :image_url)
  assert Map.has_key?(schema.properties, :image_base64)
end
```

### 2. Example Testing
```bash
# Test each example via curl
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{"image_url": "https://images.unsplash.com/photo-1516035069371-29a1b244cc32", "platform": "instagram"}'
```

### 3. SwaggerUI Manual Testing
- [ ] Text-only example works
- [ ] Image URL example works
- [ ] Combined example works
- [ ] XOR validation shows proper errors
- [ ] Schema displays all fields

## Success Metrics

1. **SwaggerUI Usability**
   - All 5 fields visible in request schema
   - 3 examples selectable from dropdown
   - JSON editor shows proper structure

2. **API Functionality**
   - 200 responses for valid requests
   - 400 responses with clear error messages
   - Existing tests continue passing

3. **Developer Experience**
   - No manual JSON editing needed
   - Click example → immediate testing
   - Clear documentation in UI

## Recommended Approach

**RECOMMENDED: Simplify Schema + Add Examples**

This approach:
1. Removes complex `oneOf` that causes rendering issues
2. Uses standard optional fields that SwaggerUI handles well
3. Provides clear examples for each mode
4. Maintains all validation in controller (unchanged)
5. Documents constraints in descriptions

The key insight is that OpenApiSpex's `oneOf` is meant for code generation/validation, but SwaggerUI needs simpler schemas for proper rendering. By moving complexity to the controller (already there) and keeping the schema simple, we get the best of both worlds.

## Next Steps

1. **Implement schema simplification** (remove oneOf, keep properties)
2. **Add request examples** to operation definition
3. **Regenerate OpenAPI JSON** and verify structure
4. **Test in SwaggerUI** with all three modes
5. **Update tests** if needed to match new schema structure

This strategic approach ensures SwaggerUI becomes a powerful testing tool for the image analysis features while maintaining API compatibility and clear documentation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

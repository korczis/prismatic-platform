# OpenAPI Schema Validation

## Overview

This document describes the OpenAPI schema contract testing and validation process for the Sparkline API.

## Contract Tests

Comprehensive contract tests are located in `test/sparkline_web/openapi_contract_test.exs`. These tests ensure:

### 1. Schema Generation
- OpenAPI spec generation succeeds without errors
- Spec can be serialized to valid JSON
- Performance requirement: generation completes within 5 seconds

### 2. Schema Type Validation
- Critical schemas (SparklineAnalyzeResponse, PlatformIntelligence, etc.) have proper object definitions
- No schemas are self-referential (circular reference prevention)
- Response schemas contain appropriate structure

### 3. Schema Documentation
- All schemas have descriptions or titles
- Request schemas include meaningful examples
- At least 15 schemas have comprehensive examples

### 4. Format Specifications
- UUID fields have `format: uuid` specification
- DateTime fields have `format: date-time` specification
- Email fields have `format: email` specification
- Enums are used for constrained value fields (e.g., platform)

### 5. Anti-Regression Tests
- SparklineAnalyzeResponse maintains full object structure
- PlatformIntelligence schema is properly structured
- No schemas are reduced to simple string types
- All required fields actually exist in properties

## Running Tests

### Contract Tests
```bash
cd sparkline
mix test test/sparkline_web/openapi_contract_test.exs
```

### Generate OpenAPI Spec
```bash
cd sparkline
mix sparkline.openapi.generate
# Output: priv/static/openapi.json
```

## CI Integration

### Pre-commit Hook
A pre-commit hook is available at `.git/hooks/pre-commit-openapi-validation` that:
1. Detects changes to schema files
2. Runs contract tests
3. Validates OpenAPI spec generation
4. Checks for schema regressions
5. Blocks commit if validation fails

To install:
```bash
chmod +x .git/hooks/pre-commit-openapi-validation
# Add to your pre-commit chain or use directly
```

### Environment Variables
- `SKIP_OPENAPI_VALIDATION=1` - Bypass validation (NOT RECOMMENDED)

## Common Issues and Solutions

### Issue: Circular References
**Symptom**: Schemas referencing themselves
**Solution**: Ensure schemas call `.schema()` method in api_spec.ex

### Issue: Generic String Types
**Symptom**: Response schemas showing as simple strings
**Solution**: Ensure schemas have `type: :object` and defined properties

### Issue: Missing Examples
**Symptom**: Less than 15 schemas have examples
**Solution**: Add example field to schema definitions or property examples

### Issue: Missing Format Specifications
**Symptom**: UUID/datetime/email fields without format
**Solution**: Add appropriate format specification to field definitions

## Performance Requirements

- **Spec Generation**: < 5 seconds
- **Contract Tests**: All pass
- **Schema Count**: > 40 schemas
- **Examples**: > 15 schemas with examples

## Validation Workflow

1. **Development**: Make changes to schemas
2. **Test Locally**: Run contract tests
3. **Pre-commit**: Automatic validation hook
4. **CI Pipeline**: Full validation suite
5. **Production**: Generated spec serves API documentation

## Success Metrics

✅ **All 17 contract tests passing**
✅ **Zero circular references**
✅ **Critical schemas properly typed**
✅ **Performance threshold met**
✅ **Documentation complete**

---

Last validated: 2025-01-01
Test suite version: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

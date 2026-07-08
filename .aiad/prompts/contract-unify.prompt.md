# Route Contract Unification Template

> **Specialized Template**: API contract standardization and unification
> **Parent Template**: route-align.prompt.md
> **Focus**: Request/response schemas, API consistency, contract enforcement

## Contract Unification Context

You are unifying API contracts for route `{{route}}` with platform standards.

**Contract Goals**:
- **API version**: {{api_version | default: "current"}}
- **Contract format**: {{contract_format | default: "OpenAPI 3.0"}}
- **Schema standard**: {{schema_standard | default: "JSON Schema Draft 7"}}
- **Validation level**: {{validation_level | default: "strict"}}

**Unification Scope**:
- **Request schemas**: {{request_schemas | default: "enabled"}}
- **Response schemas**: {{response_schemas | default: "enabled"}}
- **Error contracts**: {{error_contracts | default: "enabled"}}
- **Documentation**: {{documentation_sync | default: "required"}}

## Enhanced Contract Framework

### Phase 1: Contract Inventory and Analysis
Systematically catalog existing API contracts:

1. **Request Contract Mapping**
   - Parameter definitions (path, query, body)
   - Content-Type requirements
   - Authentication/authorization requirements
   - Rate limiting and throttling rules

2. **Response Contract Mapping**
   - Success response schemas
   - Status code definitions
   - Content-Type specifications
   - Header requirements and standards

3. **Error Contract Mapping**
   - Error response formats
   - Error code definitions
   - Error message standards
   - Exception handling patterns

4. **Security Contract Mapping**
   - Authentication mechanisms
   - Authorization scopes
   - Input validation rules
   - Output sanitization requirements

### Phase 2: Contract Consistency Analysis
Compare target route contracts with platform standards:

**Schema Consistency Analysis**:
- **Data type alignment**: Standard types across all endpoints
- **Property naming**: Consistent naming conventions (camelCase vs snake_case)
- **Validation rules**: Standard validation patterns and error messages
- **Optional/required fields**: Consistent optionality patterns

**Response Format Analysis**:
- **Success envelope**: Consistent success response wrapping
- **Error envelope**: Standard error response format
- **Pagination patterns**: Consistent pagination metadata and structure
- **Status code usage**: Standard HTTP status code patterns

**Documentation Consistency Analysis**:
- **Schema documentation**: Complete and accurate schema descriptions
- **Example coverage**: Realistic examples for requests and responses
- **Error documentation**: Comprehensive error scenario coverage
- **Integration guides**: Clear usage instructions and best practices

### Phase 3: Contract Standardization Strategy
Develop comprehensive standardization approach:

1. **Schema Unification Approach**
   - Define common base schemas
   - Establish composition patterns
   - Create reusable schema fragments
   - Implement validation inheritance

2. **Response Format Standardization**
   - Standardize success response wrapper
   - Unify error response format
   - Establish pagination patterns
   - Define metadata conventions

3. **Validation Rule Harmonization**
   - Consolidate validation logic
   - Standardize error messages
   - Unify input sanitization
   - Align output formatting

4. **Documentation Generation Strategy**
   - Automate schema extraction
   - Generate consistent examples
   - Synchronize with OpenAPI specs
   - Maintain version compatibility

### Phase 4: Contract Migration Planning
Plan safe migration to unified contracts:

1. **Backwards Compatibility Strategy**
   - Maintain existing API versions
   - Provide migration timeline
   - Support parallel contract formats
   - Plan deprecation schedule

2. **Validation Implementation**
   - Implement request validation
   - Add response schema validation
   - Integrate with error handling
   - Configure development vs production modes

3. **Client Impact Assessment**
   - Identify breaking changes
   - Plan client communication
   - Provide migration tools
   - Support gradual adoption

## Contract Quality Gates

### Schema Quality Standards
Each unified contract must provide:
- **Completeness**: All fields documented with types and constraints
- **Accuracy**: Schemas match actual implementation behavior
- **Consistency**: Follows platform-wide naming and structure conventions
- **Validation**: Runtime validation matches schema definitions

### API Consistency Standards
Unified contracts must ensure:
- **Status code alignment**: Consistent HTTP status code usage across endpoints
- **Error format unity**: Standard error response format and error codes
- **Authentication harmony**: Consistent auth requirements and scopes
- **Rate limiting alignment**: Standard rate limiting headers and behavior

### Documentation Quality Standards
Contract documentation must include:
- **Complete examples**: Realistic request/response examples for all scenarios
- **Error scenario coverage**: Documented error cases with example responses
- **Integration guidance**: Clear instructions for client implementation
- **Version migration**: Documentation for moving between API versions

## Template Variables

```yaml
# Contract context
api_version: "current" # v1 | v2 | current | latest
contract_format: "OpenAPI 3.0" # OpenAPI 2.0 | OpenAPI 3.0 | JSON Schema | GraphQL
schema_standard: "JSON Schema Draft 7" # Draft 4 | Draft 7 | Draft 2019-09 | Custom
validation_level: "strict" # loose | moderate | strict | paranoid

# Unification scope
request_schemas: "enabled" # enabled | disabled | partial
response_schemas: "enabled" # enabled | disabled | partial
error_contracts: "enabled" # enabled | disabled | partial
documentation_sync: "required" # optional | recommended | required

# Quality requirements
schema_completeness: "comprehensive" # basic | standard | comprehensive
example_coverage: "realistic" # minimal | basic | realistic | comprehensive
error_documentation: "complete" # minimal | standard | complete
version_compatibility: "backward" # none | backward | forward | bidirectional

# Implementation preferences
breaking_changes: "documented" # forbidden | documented | communicated | planned
migration_support: "comprehensive" # none | basic | comprehensive
validation_mode: "development" # none | development | staging | production
client_impact: "assessed" # ignored | tracked | assessed | minimized
```

## Contract Unification Protocol

### Pre-Unification Assessment
1. **Contract audit**: Document all existing API contracts and their variations
2. **Client usage analysis**: Understand how current contracts are used
3. **Breaking change impact**: Assess potential impact of contract changes
4. **Platform standard review**: Understand target contract patterns

### Unification Implementation
1. **Schema standardization**: Implement unified schemas with validation
2. **Response format alignment**: Standardize success and error responses
3. **Documentation generation**: Auto-generate consistent API documentation
4. **Validation integration**: Implement runtime contract validation

### Post-Unification Validation
1. **Contract compliance**: Verify all endpoints follow unified contracts
2. **Client compatibility**: Test existing clients against new contracts
3. **Documentation accuracy**: Verify generated documentation matches implementation
4. **Performance impact**: Ensure validation doesn't significantly impact performance

## Success Criteria

### Contract Unification Quality
- ✅ All API endpoints follow consistent contract patterns
- ✅ Request/response schemas are well-defined and validated
- ✅ Error responses follow standard format and provide clear messages
- ✅ Documentation is complete, accurate, and automatically generated

### API Consistency Achievement
- ✅ HTTP status codes used consistently across all endpoints
- ✅ Authentication and authorization patterns standardized
- ✅ Pagination and filtering follow platform conventions
- ✅ Rate limiting and throttling applied consistently

### Developer Experience Improvement
- ✅ API contracts are discoverable and well-documented
- ✅ Client code generation works reliably from schemas
- ✅ Error messages provide actionable guidance
- ✅ Migration path from old contracts is clear and supported

---

**Template Specialization**: API Contract Unification  
**Quality Level**: Production API with comprehensive contract enforcement  
**Compliance**: OpenAPI standards with platform consistency requirements
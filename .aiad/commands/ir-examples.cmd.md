# /ir-examples - Interactive Examples and Templates

**Command**: `/ir-examples`
**Agent**: `ir-generator`
**Domain**: Documentation & Learning
**Version**: 1.0.0

## Command Specification

```yaml
command-spec:
  name: "ir-examples"
  description: "Interactive examples, templates, and learning resources for IR workflow development"
  agent: "ir-generator"
  domain: "documentation"
  version: "1.0.0"

  parameters:
    - name: "category"
      type: "enum"
      required: false
      default: "all"
      values: ["all", "data", "api", "ml", "etl", "validation"]
      description: "Example category filter"

    - name: "generate"
      type: "string"
      required: false
      description: "Generate example based on template name"

    - name: "interactive"
      type: "boolean"
      required: false
      default: false
      description: "Interactive example browser"

    - name: "output"
      type: "string"
      required: false
      description: "Output path for generated example"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

```bash
# Browse all examples
/ir-examples

# Filter data processing examples
/ir-examples --category data

# Generate specific example
/ir-examples --generate "user_data_pipeline" --output example.ir

# Interactive example browser
/ir-examples --interactive
```

## Example Categories

### Data Processing Examples
- **CSV Processing**: Read, validate, transform CSV data
- **Database Operations**: CRUD operations with validation
- **Data Validation**: Complex validation rules and error handling
- **ETL Pipelines**: Extract, transform, load workflows

### API Integration Examples
- **REST API Calls**: HTTP requests with error handling
- **GraphQL Queries**: Complex GraphQL operations
- **Webhook Processing**: Incoming webhook validation and processing
- **API Rate Limiting**: Rate-limited API interaction patterns

### Machine Learning Examples
- **Feature Engineering**: Data preparation for ML
- **Model Inference**: Running ML model predictions
- **Batch Processing**: Large-scale data processing
- **Real-time Scoring**: Low-latency prediction workflows

---

**Command Status**: ✅ **PRODUCTION READY**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

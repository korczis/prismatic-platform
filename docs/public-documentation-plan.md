# Prismatic Platform Public Documentation Plan

**Version**: 1.0.0
**Created**: 2026-02-21
**Status**: Design Phase

## Overview

This document outlines the strategy for extracting and creating comprehensive public documentation for Prismatic Platform while protecting proprietary implementation details and competitive intelligence.

## Public Documentation Repository Structure

```
prismatic-docs/
├── README.md                           # Repository overview and quick start
├── CONTRIBUTING.md                     # Contribution guidelines
├── LICENSE.md                          # Documentation license
├── CODE_OF_CONDUCT.md                  # Community guidelines
├── .github/
│   ├── workflows/
│   │   ├── docs-build.yml              # Documentation build and deployment
│   │   ├── api-docs-sync.yml           # Automated API docs sync
│   │   └── link-check.yml              # Dead link detection
│   ├── ISSUE_TEMPLATE/
│   │   ├── bug_report.md
│   │   ├── feature_request.md
│   │   └── documentation_improvement.md
│   └── pull_request_template.md
├── docs/
│   ├── getting-started/
│   │   ├── README.md                   # Getting started overview
│   │   ├── installation.md             # SDK installation guide
│   │   ├── quickstart.md               # 5-minute tutorial
│   │   ├── first-osint-query.md        # Tutorial: First OSINT investigation
│   │   ├── authentication.md           # API authentication setup
│   │   └── troubleshooting.md          # Common issues and solutions
│   ├── api-reference/
│   │   ├── README.md                   # API reference overview
│   │   ├── openapi.json                # Generated OpenAPI 3.0 spec
│   │   ├── authentication.md           # API authentication methods
│   │   ├── rate-limits.md              # Rate limiting and quotas
│   │   ├── pagination.md               # Pagination patterns
│   │   ├── error-handling.md           # Error response format
│   │   ├── webhooks.md                 # Webhook endpoints
│   │   └── endpoints/
│   │       ├── osint/                  # OSINT endpoints
│   │       ├── perimeter/              # EASM endpoints
│   │       ├── labs/                   # Sandbox endpoints
│   │       ├── dd/                     # Due diligence endpoints
│   │       └── search/                 # Search endpoints
│   ├── sdk/
│   │   ├── README.md                   # SDK overview
│   │   ├── python/
│   │   │   ├── README.md               # Python SDK guide
│   │   │   ├── installation.md         # Python installation
│   │   │   ├── quickstart.md           # Python quick start
│   │   │   ├── examples/               # Code examples
│   │   │   └── api-reference.md        # Python SDK API reference
│   │   ├── javascript/
│   │   │   ├── README.md               # JavaScript SDK guide
│   │   │   ├── installation.md         # NPM installation
│   │   │   ├── quickstart.md           # JS quick start
│   │   │   ├── examples/               # Code examples
│   │   │   └── api-reference.md        # JS SDK API reference
│   │   ├── elixir/
│   │   │   ├── README.md               # Elixir SDK guide
│   │   │   ├── installation.md         # Hex installation
│   │   │   ├── quickstart.md           # Elixir quick start
│   │   │   ├── examples/               # Code examples
│   │   │   └── api-reference.md        # Elixir SDK API reference
│   │   └── curl/
│   │       ├── README.md               # cURL examples
│   │       └── examples/               # cURL command examples
│   ├── guides/
│   │   ├── README.md                   # Guides overview
│   │   ├── osint-investigations/
│   │   │   ├── README.md               # OSINT guide overview
│   │   │   ├── entity-research.md      # Entity research patterns
│   │   │   ├── email-intelligence.md   # Email investigation techniques
│   │   │   ├── domain-analysis.md      # Domain and DNS analysis
│   │   │   ├── social-media.md         # Social media intelligence
│   │   │   └── reporting.md            # Investigation reporting
│   │   ├── security-assessment/
│   │   │   ├── README.md               # Security assessment guide
│   │   │   ├── attack-surface.md       # Attack surface mapping
│   │   │   ├── vulnerability-scanning.md # Vulnerability assessment
│   │   │   ├── compliance-checks.md    # Compliance validation
│   │   │   └── risk-scoring.md         # Risk assessment
│   │   ├── due-diligence/
│   │   │   ├── README.md               # Due diligence guide
│   │   │   ├── entity-verification.md  # Entity verification process
│   │   │   ├── ownership-analysis.md   # Ownership structure analysis
│   │   │   ├── sanctions-screening.md  # Sanctions and PEP screening
│   │   │   └── risk-profiling.md       # Risk profile creation
│   │   ├── plugin-development/
│   │   │   ├── README.md               # Plugin development guide
│   │   │   ├── plugin-architecture.md  # Plugin system architecture
│   │   │   ├── creating-plugins.md     # Creating custom plugins
│   │   │   ├── testing-plugins.md      # Plugin testing strategies
│   │   │   ├── publishing.md           # Publishing plugins
│   │   │   └── examples/               # Example plugins
│   │   └── integrations/
│   │       ├── README.md               # Integration guide overview
│   │       ├── webhook-integration.md  # Webhook integration guide
│   │       ├── siem-integration.md     # SIEM integration patterns
│   │       ├── crm-integration.md      # CRM integration guide
│   │       └── custom-integrations.md  # Building custom integrations
│   ├── architecture/
│   │   ├── README.md                   # Architecture overview
│   │   ├── system-design.md            # High-level system design
│   │   ├── data-flow.md                # Data processing pipeline
│   │   ├── security-model.md           # Security architecture
│   │   ├── scalability.md              # Scalability considerations
│   │   └── technology-stack.md         # Technology choices
│   ├── best-practices/
│   │   ├── README.md                   # Best practices overview
│   │   ├── osint/
│   │   │   ├── ethical-guidelines.md   # Ethical OSINT practices
│   │   │   ├── data-validation.md      # Data validation techniques
│   │   │   ├── source-verification.md  # Source verification methods
│   │   │   └── privacy-protection.md   # Privacy protection measures
│   │   ├── security/
│   │   │   ├── secure-coding.md        # Secure coding practices
│   │   │   ├── data-protection.md      # Data protection guidelines
│   │   │   ├── api-security.md         # API security best practices
│   │   │   └── incident-response.md    # Security incident response
│   │   ├── performance/
│   │   │   ├── optimization.md         # Performance optimization
│   │   │   ├── caching-strategies.md   # Effective caching
│   │   │   ├── rate-limiting.md        # Rate limiting strategies
│   │   │   └── monitoring.md           # Performance monitoring
│   │   └── reliability/
│   │       ├── error-handling.md       # Robust error handling
│   │       ├── retry-strategies.md     # Retry and backoff strategies
│   │       ├── circuit-breakers.md     # Circuit breaker patterns
│   │       └── health-checks.md        # Health check implementation
│   └── community/
│       ├── README.md                   # Community overview
│       ├── contributing/
│       │   ├── README.md               # Contributing guide
│       │   ├── code-style.md           # Code style guidelines
│       │   ├── testing.md              # Testing requirements
│       │   ├── documentation.md        # Documentation standards
│       │   └── pull-requests.md        # Pull request process
│       ├── support/
│       │   ├── README.md               # Getting support
│       │   ├── faq.md                  # Frequently asked questions
│       │   ├── known-issues.md         # Known issues and workarounds
│       │   └── contact.md              # Contact information
│       └── showcase/
│           ├── README.md               # Community showcase
│           ├── case-studies/           # Real-world case studies
│           ├── plugins/                # Community plugins
│           └── integrations/           # Community integrations
├── examples/
│   ├── README.md                       # Examples overview
│   ├── osint-investigations/           # OSINT example projects
│   ├── security-assessments/           # Security assessment examples
│   ├── due-diligence-reports/          # DD report examples
│   ├── plugin-examples/                # Plugin development examples
│   └── integration-examples/           # Integration examples
├── tools/
│   ├── openapi-sync/                   # OpenAPI spec sync tools
│   ├── content-sanitizer/              # Content sanitization tools
│   ├── link-checker/                   # Documentation link checker
│   └── example-generator/              # Automated example generation
└── static/
    ├── images/                         # Documentation images
    ├── diagrams/                       # Architecture diagrams
    ├── css/                            # Custom CSS
    └── js/                             # Custom JavaScript
```

## Content Extraction Strategy

### 1. Architecture Documentation (SAFE)

**Source**: `/docs/architecture/` and `/sites/promo/content/architecture/`

**Safe to Extract**:
- High-level system design principles
- Technology stack rationale (Elixir/OTP, PostgreSQL, etc.)
- API design patterns
- Security model overview
- Scalability approaches
- Data flow diagrams (high-level)

**MUST SANITIZE**:
- Internal module names and paths
- Specific implementation details
- Performance metrics from production
- Internal service discovery mechanisms
- Database schemas and table structures

**Example Sanitization**:
```markdown
# BEFORE (Internal)
The platform uses `PrismaticOsint.Core.Czech.AresAdapter` to query the ARES registry...

# AFTER (Public)
The platform uses specialized adapters to query Czech business registries...
```

### 2. API Documentation (AUTO-GENERATED)

**Source**: OpenAPI specs from `/apps/prismatic_api/`

**Generation Strategy**:
- Extract OpenAPI 3.0 spec from running platform
- Filter endpoints by public visibility
- Sanitize internal references
- Generate SDK documentation automatically

**Public API Categories**:
- OSINT Investigation APIs
- Security Assessment APIs
- Due Diligence APIs
- Search and Query APIs
- Webhook APIs

**EXCLUDE from Public Docs**:
- Admin endpoints (`/admin/*`)
- Internal health checks (`/internal/*`)
- Debug endpoints (`/debug/*`)
- System configuration endpoints

### 3. Best Practices (CURATED)

**Source**: Platform experience and methodology

**Extract Pattern-Based Knowledge**:
- OSINT investigation methodologies
- Entity verification techniques
- Risk assessment frameworks
- Security assessment approaches
- Data validation strategies

**AVOID Specifics**:
- Internal tool names
- Proprietary scoring algorithms
- Client-specific methodologies
- Competitive intelligence techniques

### 4. SDK and Integration Guides (NEW CONTENT)

**Create from Scratch**:
- Python SDK with examples
- JavaScript SDK with examples
- Elixir SDK with examples
- Webhook integration patterns
- Common integration scenarios

## Automated Content Pipeline

### 1. OpenAPI Sync Pipeline

```yaml
# .github/workflows/api-docs-sync.yml
name: API Documentation Sync
on:
  schedule:
    - cron: '0 2 * * *'  # Daily at 2 AM
  workflow_dispatch:

jobs:
  sync-api-docs:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Fetch OpenAPI Spec
        run: |
          curl -H "Authorization: Bearer ${{ secrets.API_TOKEN }}" \
               https://api.prismatic-platform.io/openapi.json > api-spec.json
      - name: Sanitize Spec
        run: node tools/openapi-sync/sanitize-spec.js
      - name: Generate Documentation
        run: node tools/openapi-sync/generate-docs.js
      - name: Create Pull Request
        uses: peter-evans/create-pull-request@v5
        with:
          title: 'docs: update API documentation'
          body: 'Automated API documentation sync'
```

### 2. Content Sanitization Tools

```javascript
// tools/content-sanitizer/sanitizer.js
const SANITIZATION_RULES = {
  // Remove internal module references
  moduleReferences: /Prismatic[A-Z][a-zA-Z]*\.[A-Z][a-zA-Z.]*/g,

  // Remove file paths
  filePaths: /apps\/[a-z_]+\/lib\/[a-z_\/]+\.ex/g,

  // Remove internal URLs
  internalUrls: /https?:\/\/(localhost|127\.0\.0\.1|.*\.internal|.*-staging\.fly\.dev)/g,

  // Remove performance metrics
  performanceMetrics: /\d+(\.\d+)?(ms|μs|MB|GB|req\/s)/g,

  // Remove internal configuration
  internalConfig: /config\/[a-z]+\.exs/g
};

function sanitizeContent(content) {
  let sanitized = content;

  for (const [rule, regex] of Object.entries(SANITIZATION_RULES)) {
    sanitized = sanitized.replace(regex, '[REDACTED]');
  }

  return sanitized;
}
```

### 3. Link Validation

```yaml
# .github/workflows/link-check.yml
name: Link Check
on:
  push:
    paths: ['docs/**/*.md']
  pull_request:
    paths: ['docs/**/*.md']
  schedule:
    - cron: '0 6 * * 1'  # Weekly on Monday

jobs:
  link-check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: gaurav-nelson/github-action-markdown-link-check@v1
        with:
          config-file: '.github/link-check-config.json'
```

## Documentation Site Technology

### Static Site Generator: Zola

**Rationale**:
- Fast build times (seconds for 1000+ pages)
- Built-in search functionality
- Excellent Markdown support
- Similar to current promo site technology

**Theme**:
- Clean, professional documentation theme
- Mobile-responsive design
- Dark/light mode support
- Excellent code highlighting
- Built-in search

### Deployment

**Primary**: GitHub Pages
- Automatic deployment from `main` branch
- Custom domain: `docs.prismatic-platform.io`
- SSL certificate via GitHub Pages
- CDN via GitHub's infrastructure

**Backup**: Netlify
- Alternative deployment for redundancy
- Preview deployments for pull requests
- Form handling for contact/feedback

## Content Quality Standards

### Writing Standards

| Aspect | Requirement |
|--------|-------------|
| **Clarity** | Technical content accessible to developers |
| **Completeness** | All examples must be runnable |
| **Accuracy** | All code examples tested automatically |
| **Currency** | Content updated within 30 days of API changes |
| **Consistency** | Consistent terminology and formatting |

### Code Examples

```python
# All examples must be complete and runnable
import prismatic_sdk

# Initialize client with API key
client = prismatic_sdk.Client(api_key="prism_your_api_key_here")

# Perform entity search
result = client.osint.search_entity("Acme Corporation")

# Handle response
if result.success:
    for entity in result.entities:
        print(f"Found: {entity.name} ({entity.type})")
else:
    print(f"Error: {result.error}")
```

### Testing Requirements

- All code examples tested in CI/CD
- All links validated automatically
- All OpenAPI examples validated against spec
- Documentation builds tested on every commit

## Security and Privacy

### Content Review Process

1. **Automated Sanitization**: Remove obvious internal references
2. **Human Review**: Security team reviews architecture content
3. **Legal Review**: Legal team approves before publication
4. **Community Review**: Open source community feedback

### Information Classification

| Classification | Description | Examples |
|----------------|-------------|----------|
| **Public** | Safe for open publication | API schemas, public architecture |
| **Internal** | Internal use only | Module names, file paths, metrics |
| **Confidential** | Competitive advantage | Algorithms, proprietary techniques |
| **Restricted** | Security-sensitive | Internal URLs, credentials |

## Launch Plan

### Phase 1: Foundation (Week 1-2)
- Set up repository structure
- Implement sanitization pipeline
- Create basic getting-started guides
- Set up CI/CD for documentation

### Phase 2: API Documentation (Week 3-4)
- Generate complete API reference from OpenAPI spec
- Create SDK documentation for Python, JavaScript, Elixir
- Build interactive API explorer
- Add comprehensive code examples

### Phase 3: Guides and Tutorials (Week 5-6)
- Create OSINT investigation guides
- Write security assessment tutorials
- Build due diligence workflow documentation
- Add plugin development guides

### Phase 4: Community Features (Week 7-8)
- Add contribution guidelines
- Create community showcase
- Build feedback and issue templates
- Set up community support channels

### Phase 5: Advanced Features (Week 9-10)
- Add interactive tutorials
- Create video documentation
- Build advanced integration guides
- Implement usage analytics

## Success Metrics

### Engagement Metrics
- Monthly unique visitors
- Page views per session
- Time spent on documentation
- Search query success rate

### Developer Success Metrics
- SDK download/install rates
- API adoption rate
- Community contributions
- Support ticket reduction

### Content Quality Metrics
- Content freshness (% updated in last 30 days)
- Link health (% of working links)
- Example success rate (% of runnable examples)
- User satisfaction ratings

## Maintenance and Updates

### Automated Updates
- Daily OpenAPI spec sync
- Weekly link validation
- Monthly content freshness audit
- Quarterly security review

### Manual Reviews
- Quarterly content strategy review
- Semi-annual user feedback analysis
- Annual complete content audit
- Ongoing community feedback integration

---

This plan provides a comprehensive framework for creating high-quality public documentation while protecting proprietary information and maintaining security standards.
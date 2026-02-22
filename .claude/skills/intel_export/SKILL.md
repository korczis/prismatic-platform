---
name: intel_export
description: Generate comprehensive intelligence packages for external LLM analysis from the complete Prismatic Platform knowledge base.
---

# /intel-export - Intelligence Export Command

**Command Type**: Intelligence Operations
**Authority Level**: Archer Supreme
**Classification**: TACTICAL INTELLIGENCE EXPORT

Generate comprehensive intelligence packages for external LLM analysis from the complete Prismatic Platform knowledge base.

## Command Syntax

```
/intel-export [scope] [format] [options]
```

## Parameters

### Scope (Required)
- `full` - Complete intelligence export (1,262+ files, all categories)
- `recent` - Recent intelligence (last 30 days modifications)
- `agents` - Agent systems only (180+ agent definitions and coordination)
- `reports` - Reports & strategic intelligence (tactical and strategic documents)
- `osint` - OSINT & intelligence operations (European sources, providers)
- `monetization` - Business intelligence (revenue optimization, business strategy)

### Format (Required)
- `llm-optimized` - Optimized for Claude/GPT analysis with context awareness
- `markdown` - Human-readable format with rich formatting and navigation
- `json` - Structured data format for programmatic analysis

### Options (Optional)
- `--model=<model>` - Target LLM model (claude, gpt4_turbo, gpt4)
- `--sensitive` - Include sensitive content (use with extreme caution)
- `--focus=<focus>` - Analysis focus (comprehensive, architecture, business, security)
- `--prioritize=<categories>` - Prioritize specific categories (comma-separated)

## Examples

### Basic Usage
```bash
# Complete export optimized for Claude analysis
/intel-export full llm-optimized

# Recent intelligence in markdown format
/intel-export recent markdown

# Agent systems for programmatic analysis
/intel-export agents json
```

### Advanced Usage
```bash
# Business-focused export for GPT-4 analysis
/intel-export monetization llm-optimized --model=gpt4_turbo --focus=business

# Comprehensive security analysis with architecture priority
/intel-export full llm-optimized --model=claude --focus=security --prioritize=agents,osint

# Complete export with sensitive content (admin only)
/intel-export full llm-optimized --sensitive --model=claude
```

## Output Formats

### LLM-Optimized Format
- **Target Models**: Claude Sonnet/Opus (200K), GPT-4 Turbo (128K), GPT-4 (32K)
- **Features**: Context-aware chunking, hierarchical summarization, cross-reference preservation
- **Optimization**: Token counting, chunk splitting, analysis recommendations
- **Content**: Executive summary, analysis guide, detailed intelligence, cross-references

### Markdown Format
- **Target Audience**: Human analysts, documentation, GitHub/GitLab
- **Features**: Rich formatting, table of contents, hierarchical structure
- **Navigation**: Cross-links, searchable content, category breakdowns
- **Content**: Comprehensive documentation with metadata and previews

### JSON Format
- **Target Audience**: Automated analysis, API integration, data processing
- **Features**: Structured metadata, searchable indexes, statistical analysis
- **Programming**: API-ready format with complete metadata
- **Content**: Machine-readable intelligence with statistics and relationships

## Intelligence Categories

### Agents (180+ Assets)
- Supreme commanders and strategic coordinators
- Tactical specialists and domain experts
- Elite commandos and rapid response teams
- Agent coordination protocols and hierarchies

### Reports (50+ Assets)
- Strategic intelligence assessments
- Tactical operation reports
- Performance analysis and metrics
- Executive briefings and summaries

### OSINT Providers (European Focus)
- EU country intelligence sources
- Czech Republic business and legal intelligence
- Financial forensics and regulatory compliance
- Cybersecurity threat intelligence

### Monetization Systems
- Revenue optimization strategies
- Business intelligence frameworks
- Market analysis and competitive positioning
- Financial services and cryptocurrency compliance

### Knowledge Base (835+ Documents)
- Technical architecture and patterns
- Business strategy and market intelligence
- Operational procedures and workflows
- Reference materials and documentation

## Security & Access Control

### Access Requirements
- **Minimum Level**: Admin access required
- **Command Authority**: Archer Supreme operations clearance
- **Audit Trail**: All exports logged with user attribution
- **Rate Limiting**: Maximum 3 concurrent exports per user

### Sensitive Content Handling
- **Default Behavior**: Sensitive content automatically redacted
- **Override Option**: `--sensitive` flag (requires elevated permissions)
- **Detection**: Automatic scanning for API keys, credentials, secrets
- **Compliance**: Export logs maintained for audit purposes

### Export Security
- **Storage**: Encrypted storage with 90-day retention
- **Access**: Download links with expiration (24 hours)
- **Audit**: Complete export history with metadata
- **Cleanup**: Automatic cleanup of expired exports

## Processing Workflow

### Phase 1: Intelligence Aggregation (0-30 seconds)
- Scan .claude/ directory tree (1,262+ files)
- Categorize by intelligence type and domain
- Extract metadata and content analysis
- Generate intelligence inventory

### Phase 2: Scope Filtering (5-15 seconds)
- Apply scope restrictions (full/recent/category-specific)
- Filter by modification date or category
- Validate content access permissions
- Generate filtered intelligence set

### Phase 3: Format Processing (10-60 seconds)
- Apply target format processing
- Generate format-specific optimizations
- Build indexes and cross-references
- Create download packages

### Phase 4: Quality Assurance (5-10 seconds)
- Validate export completeness
- Verify format integrity
- Generate checksums and metadata
- Create audit records

## Real-time Progress

The command provides real-time progress updates through the web interface:

- **Phase Progress**: Current processing phase with percentage
- **File Processing**: Individual file analysis progress
- **Estimated Time**: Dynamic time estimation based on scope
- **Live Updates**: Real-time status via Phoenix PubSub

## Export Management

### Web Interface Access
- **Dashboard**: `/admin/intelligence-export`
- **Export History**: `/admin/intelligence-export/history`
- **Preview**: `/admin/intelligence-export/preview/:id`

### API Access
- **List Exports**: `GET /api/intel-export`
- **Download**: `GET /api/intel-export/:id/download`
- **Status**: `GET /api/intel-export/:id/status`
- **Create**: `POST /api/intel-export`

### Export Lifecycle
- **Creation**: Immediate response with export ID
- **Processing**: Real-time progress updates
- **Completion**: Notification with download link
- **Retention**: 90-day automatic cleanup
- **History**: Complete export audit trail

## Agent Coordination

### MCP Integration
- **Protocol**: Model Context Protocol for agent coordination
- **Coordination**: Multi-agent workflow orchestration
- **Events**: Export progress broadcast to agent network
- **Artifacts**: Shared intelligence artifacts via blackboard

### Agent Participation
- **Intelligence Aggregator**: File discovery and metadata extraction
- **Export Formatter**: Format-specific processing and optimization
- **Quality Assurance**: Validation and verification procedures
- **Distribution**: Secure delivery and access management

## Performance Specifications

### Processing Capacity
- **Throughput**: 1,000+ files per minute
- **Concurrent Exports**: Up to 3 simultaneous exports
- **Memory Usage**: Streaming processing to minimize memory footprint
- **Storage**: Temporary export storage with automatic cleanup

### Scaling Characteristics
- **Linear Scaling**: Processing time scales linearly with file count
- **Parallel Processing**: Multi-core utilization for large exports
- **Cache Optimization**: Intelligent caching for repeated exports
- **Resource Management**: Automatic resource throttling and management

## Error Handling

### Common Scenarios
- **File Access Errors**: Graceful handling with detailed error reporting
- **Format Failures**: Fallback to alternative formats with notification
- **Resource Exhaustion**: Automatic retry with exponential backoff
- **Network Issues**: Resilient processing with progress preservation

### Recovery Procedures
- **Automatic Retry**: Intelligent retry for transient failures
- **Partial Recovery**: Resume from last successful checkpoint
- **Manual Intervention**: Admin override for complex failure scenarios
- **Rollback**: Safe rollback procedures for failed exports

## Integration Examples

### Claude Analysis Integration
```bash
# Generate Claude-optimized export
/intel-export full llm-optimized --model=claude --focus=comprehensive

# The generated export is optimized for:
# - 200K token context window
# - Strategic analysis workflows
# - Cross-domain intelligence correlation
# - Executive decision support
```

### API Integration
```bash
# Programmatic export creation
curl -X POST /api/intel-export \
  -H "Authorization: Bearer $API_TOKEN" \
  -d '{"scope": "agents", "format": "json", "options": {"include_sensitive": false}}'

# Monitor export progress
curl -X GET /api/intel-export/$EXPORT_ID/status \
  -H "Authorization: Bearer $API_TOKEN"

# Download completed export
curl -X GET /api/intel-export/$EXPORT_ID/download \
  -H "Authorization: Bearer $API_TOKEN" \
  -o intelligence-export.json
```

### Workflow Integration
```bash
# Multi-stage intelligence analysis workflow
/intel-export agents llm-optimized --model=claude --focus=architecture
# → Analyze agent coordination patterns

/intel-export monetization markdown --focus=business
# → Business strategy analysis

/intel-export osint json --prioritize=reports,strategic
# → OSINT capability assessment
```

## Success Metrics

### Export Quality
- **Completeness**: 100% file discovery and categorization
- **Accuracy**: Zero data corruption or loss
- **Consistency**: Consistent formatting across all exports
- **Usability**: High LLM analysis success rate

### Performance Targets
- **Response Time**: < 2 seconds for export initiation
- **Processing Speed**: < 5 minutes for full export
- **Availability**: 99.9% command availability
- **Reliability**: < 0.1% export failure rate

### User Experience
- **Ease of Use**: Single command for complete intelligence export
- **Flexibility**: Multiple formats and scoping options
- **Transparency**: Real-time progress and detailed status
- **Reliability**: Consistent, predictable export generation

## Command Authority

This command operates under **Archer Supreme** authority with unlimited resource allocation for intelligence operations. It represents the complete knowledge extraction capability of the Prismatic Platform and enables comprehensive intelligence analysis by external systems.

**Classification**: TACTICAL INTELLIGENCE EXPORT
**Clearance Level**: COSMIC
**Operational Status**: ACTIVE
**Last Updated**: 2025-10-30

---

Generated by Archer Supreme Intelligence Export System
Prismatic Platform - Ultimate Intelligence Operations

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/czech-autocrawler-supreme`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# Czech Autocrawler Supreme Command

**Command**: `/czech-autocrawler-supreme`
**Type**: supreme_coordination
**Domain**: Czech Business Registry Intelligence
**Status**: Production Ready

## Command Specification

```yaml
command-spec:
  name: czech-autocrawler-supreme
  version: "1.0.0"
  type: supreme_coordination
  authority: supreme
  domain: czech_business_intelligence
  description: "3NL Czech Registry Autocrawler with AIAD Integration"
  agents:
    primary: czech-autocrawler-supreme
    coordination:
      - l1-pattern-engine
      - l2-entity-resolver
      - l3-strategy-optimizer
  capabilities:
    - autonomous_crawling
    - multi_registry_integration
    - real_time_indexing
    - quality_enforcement
    - relationship_mapping
  parameters:
    mode:
      type: enum
      values: [discovery, enrichment, validation, full]
      default: discovery
      required: true
    sources:
      type: array
      values: [ares, justice, cuzk]
      default: [ares, justice, cuzk]
      required: false
    batch_size:
      type: integer
      min: 1
      max: 500
      default: 100
      required: false
    indexing:
      type: enum
      values: [realtime, batch, disabled]
      default: realtime
      required: false
    quality_threshold:
      type: float
      min: 0.0
      max: 1.0
      default: 0.8
      required: false

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Command Overview

Supreme command for orchestrating the complete Czech Registry Autocrawler system. Implements 3NL (3-Layer Neural Learning) architecture with AIAD agent coordination for autonomous business intelligence gathering from Czech government registries.

### Primary Functions

#### 1. Autonomous Registry Crawling
- **Multi-source Integration**: ARES, Justice.cz, CUZK simultaneous crawling
- **Intelligent Scheduling**: Adaptive crawling based on registry patterns
- **Rate Limit Optimization**: Dynamic adjustment to avoid blocking
- **Error Recovery**: Automatic retry with exponential backoff

#### 2. 3NL Processing Pipeline
- **L1 Pattern Recognition**: Czech validation, HTML parsing, quality assessment
- **L2 Knowledge Synthesis**: Entity resolution, deduplication, relationship mapping
- **L3 Meta-Learning**: Strategy optimization, performance prediction, anomaly detection

#### 3. Real-time Indexing
- **Meilisearch Integration**: Real-time search index updates
- **Schema Management**: Automatic field mapping and optimization
- **Conflict Resolution**: Intelligent handling of duplicate entries
- **Performance Monitoring**: Index health and search quality tracking

## Usage Examples

### Basic Discovery Crawl
```bash
/czech-autocrawler-supreme
# Starts discovery mode with default settings
# - Sources: all registries (ARES, Justice, CUZK)
# - Batch size: 100 entities
# - Indexing: real-time to Meilisearch
# - Quality threshold: 80%
```

### Targeted Entity Enrichment
```bash
/czech-autocrawler-supreme --mode enrichment --sources ares,justice --batch-size 50
# Enriches existing entities from ARES and Justice.cz
# - Smaller batch size for detailed processing
# - Focus on missing data completion
```

### Quality Assessment Run
```bash
/czech-autocrawler-supreme --mode validation --quality-threshold 0.9
# Validates existing data quality
# - Higher quality threshold for stricter validation
# - Generates quality assessment reports
```

### High-volume Discovery
```bash
/czech-autocrawler-supreme --mode full --batch-size 250 --indexing batch
# Full discovery with optimized settings
# - Larger batches for throughput
# - Batch indexing for performance
```

### Custom Registry Focus
```bash
/czech-autocrawler-supreme --mode discovery --sources cuzk --quality-threshold 0.75
# Focus on cadastral data only
# - CUZK (cadastral office) specialization
# - Adjusted quality threshold for real estate data
```

## Command Workflow

### Phase 1: Initialization
1. **Agent Activation**: Start czech-autocrawler-supreme agent
2. **3NL Layer Setup**: Initialize Pattern Engine, Entity Resolver, Strategy Optimizer
3. **Registry Connection**: Establish connections to specified registries
4. **Meilisearch Preparation**: Configure index and schema

### Phase 2: Discovery & Processing
1. **Entity Discovery**: L1 pattern recognition across registries
2. **Quality Assessment**: Validate IČO, DIČ, and other identifiers
3. **Entity Resolution**: L2 deduplication and relationship mapping
4. **Strategy Optimization**: L3 performance learning and adjustment

### Phase 3: Indexing & Reporting
1. **Real-time Indexing**: Stream processed entities to Meilisearch
2. **Quality Metrics**: Generate comprehensive quality reports
3. **Performance Analytics**: Track throughput, errors, and optimization gains
4. **GitLab Integration**: Update milestone progress and issue tracking

## Output Structure

### Success Response
```json
{
  "status": "success",
  "crawl_id": "czreg_1703347200_a1b2c3d4",
  "summary": {
    "entities_discovered": 1250,
    "entities_processed": 1200,
    "entities_indexed": 1195,
    "quality_score": 0.92,
    "processing_time_ms": 45000,
    "registries_used": ["ares", "justice", "cuzk"]
  },
  "quality_metrics": {
    "completeness": 0.95,
    "accuracy": 0.94,
    "consistency": 0.89,
    "freshness": 0.98
  },
  "performance": {
    "throughput_per_hour": 1200,
    "error_rate": 0.015,
    "success_rate": 0.985,
    "avg_response_time_ms": 2500
  },
  "relationships": {
    "ownership_chains": 45,
    "management_links": 128,
    "business_partnerships": 67
  }
}
```

### Error Response
```json
{
  "status": "error",
  "error_code": "REGISTRY_UNAVAILABLE",
  "message": "ARES registry temporarily unavailable",
  "details": {
    "failed_registries": ["ares"],
    "successful_registries": ["justice", "cuzk"],
    "partial_results": {
      "entities_processed": 450,
      "entities_indexed": 445
    }
  },
  "recovery_actions": [
    "Retry ARES connection in 5 minutes",
    "Continue with available registries",
    "Enable automatic retry with exponential backoff"
  ]
}
```

## Integration Points

### AIAD Agent Coordination
- **Primary Agent**: `czech-autocrawler-supreme` (supreme coordinator)
- **L1 Agents**: Pattern recognition specialists for each registry
- **L2 Agents**: Entity resolution and relationship mapping specialists
- **L3 Agents**: Strategy optimization and performance learning specialists

### GitLab Project Management
- **Milestone**: "Czech Registry Autocrawler v1.0" (ID: 6250279)
- **Epic Issues**: 6 comprehensive development epics
- **Progress Tracking**: Real-time milestone progress updates
- **CI/CD Integration**: Automated testing and deployment pipelines

### Meilisearch Search Engine
- **Index**: `czech_business_entities`
- **Real-time Updates**: Live entity indexing during crawling
- **Search Capabilities**: Full-text, faceted, geographic, relationship-based
- **Performance Monitoring**: Index health and search quality metrics

## Performance Optimization

### Adaptive Parameters
- **Rate Limiting**: Dynamic adjustment based on registry response patterns
- **Batch Sizing**: Automatic optimization based on throughput metrics
- **Worker Allocation**: Intelligent resource distribution across registries
- **Quality Thresholds**: Adaptive adjustment based on data source characteristics

### Learning Mechanisms
- **Strategy Evolution**: ML-driven optimization of crawling strategies
- **Pattern Recognition**: Continuous improvement of entity detection
- **Error Prediction**: Proactive identification of potential failures
- **Resource Planning**: Predictive capacity allocation based on historical patterns

## Security & Compliance

### Data Protection
- **GDPR Compliance**: Personal data handling according to EU regulations
- **Registry TOS**: Full compliance with each registry's terms of service
- **Data Encryption**: End-to-end encryption for all data transfers
- **Audit Logging**: Comprehensive logging of all data access and processing

### Access Control
- **Authentication**: Secure API access to all registry endpoints
- **Authorization**: Role-based access to different command parameters
- **Rate Limiting**: Respectful crawling to avoid service disruption
- **Monitoring**: Real-time security and compliance monitoring

## Error Handling

### Automatic Recovery
- **Circuit Breakers**: Automatic failover on registry failures
- **Retry Logic**: Exponential backoff with maximum retry limits
- **Graceful Degradation**: Partial results when some registries fail
- **State Persistence**: Resume capability after system interruptions

### Monitoring & Alerting
- **Health Checks**: Continuous monitoring of all system components
- **Performance Alerts**: Automatic notifications on performance degradation
- **Error Escalation**: Tiered alerting based on error severity
- **Dashboard Integration**: Real-time status in operational dashboards

---

**Authority**: SUPREME | **Classification**: PRODUCTION | **Integration**: AIAD v2.0
**Maintained by**: ARCHER SUPREME | **Last Updated**: 2025-12-23

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

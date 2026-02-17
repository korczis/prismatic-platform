# Due Diligence Case Studies

Integration case studies demonstrating how PrismaticPowerGraph entities connect to due diligence investigation workflows through the PrismaticDD system.

## Integration Architecture

```
PrismaticPowerGraph → PrismaticDD → PrismaticWeb
    (Entities)     (Investigations)   (UI/Dashboard)
```

## Case Study Categories

### 1. Czech Company Investigation
**File**: `czech_company_dd.md`
- IČO-based company lookup and verification
- ARES integration for official data
- Risk assessment based on entity relationships
- Complete test coverage examples

### 2. EU Institution Analysis
**File**: `eu_institution_dd.md`
- European Parliament member investigations
- Commission official background checks
- Transparency register integration
- Multi-language entity normalization

### 3. Political Network Mapping
**File**: `political_network_dd.md`
- Cross-party relationship analysis
- Funding source investigations
- Conflict of interest detection
- Graph-based risk visualization

### 4. Business Network Analysis
**File**: `business_network_dd.md`
- Ownership structure analysis
- Related party transactions
- Beneficial ownership tracking
- Supply chain risk assessment

## Technical Implementation

All case studies demonstrate:

1. **Entity Creation**: Using PrismaticPowerGraph.Entity
2. **Case Initialization**: PrismaticDD.IntakeCase workflows
3. **Data Integration**: Atomic operations and version management
4. **UI Components**: LiveView dashboards and forms
5. **Test Coverage**: Unit, integration, and E2E testing

## Testing Requirements

Each case study includes:
- ✅ 100% line coverage for new code
- ✅ Integration tests for cross-app communication
- ✅ Property-based tests for entity relationships
- ✅ E2E tests for complete workflows
- ✅ Performance benchmarks for graph operations

## File Structure

```
dd/
├── README.md                    # This file
├── czech_company_dd.md         # Czech company investigation case
├── eu_institution_dd.md        # EU institution analysis case
├── political_network_dd.md     # Political network mapping case
├── business_network_dd.md      # Business network analysis case
├── integration/                # Integration modules
│   ├── power_graph_dd_bridge.ex
│   ├── case_entity_mapper.ex
│   └── evidence_chain.ex
└── test/                       # Comprehensive test suite
    ├── integration_test.exs
    ├── case_workflow_test.exs
    └── e2e_dd_test.exs
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../../../../docs/ghl/README.md)

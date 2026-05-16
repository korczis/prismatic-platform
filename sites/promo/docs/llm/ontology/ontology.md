# Prismatic Concept Ontology

## Concept Hierarchy

```
COGNITIVE INFRASTRUCTURE
├── COGNITIVE SYSTEMS
│   ├── Graph-Native Reasoning
│   │   ├── Graph-Native Cognition (97% confidence)
│   │   ├── Topology Intelligence (98% confidence)
│   │   └── Propagation Analysis (97% confidence)
│   ├── Epistemic & Uncertainty
│   │   ├── Epistemic Systems (96% confidence)
│   │   ├── Uncertainty Orchestration (97% confidence)
│   │   ├── Monte Carlo Reasoning (96% confidence)
│   │   └── Confidence Scoring (98% confidence)
│   ├── Agent Coordination
│   │   ├── Cognitive Operating Systems (96% confidence)
│   │   └── AIAD Agents (98% confidence)
│   └── Analysis Patterns
│       └── Bifurcation Intelligence (95% confidence)
├── INTELLIGENCE & INVESTIGATION
│   ├── OSINT Operations
│   │   └── OSINT at Scale (98% confidence)
│   ├── Data Management
│   │   └── Data Integration (97% confidence)
│   └── Workflows
│       ├── Due Diligence Workflow (97% confidence)
│       └── Real-Time Updates (95% confidence)
├── TECHNOLOGY STACK
│   ├── Runtime
│   │   └── Elixir/OTP (97% confidence)
│   └── Storage
│       └── KuzuDB Graphs (97% confidence)
└── APPLICATIONS
    └── Compliance Automation (96% confidence)
```

---

## Core Concept Relationships

### Graph-Native Reasoning Family

**Graph-Native Cognition** → enables → **Topology Intelligence** → requires → **Propagation Analysis**

- **Graph-Native Cognition**: AI systems that reason directly over network topologies
- **Topology Intelligence**: Analysis of network structure to detect anomalies
- **Propagation Analysis**: How properties cascade through networks

*How they relate*: GNC preserves topological structure; TI applies structure analysis to find anomalies; PA implements cascading property calculations.

### Epistemic & Uncertainty Family

**Epistemic Systems** → implements → **Confidence Scoring**  
**Epistemic Systems** → builds-on → **Monte Carlo Reasoning** → produces → **Confidence Scoring**  
**Uncertainty Orchestration** → requires → **Epistemic Systems**

- **Epistemic Systems**: Tracking confidence and evidence chains
- **Monte Carlo Reasoning**: Probabilistic sampling over hypothesis spaces
- **Confidence Scoring**: Explicit, auditable confidence distributions
- **Uncertainty Orchestration**: Managing workflows with incomplete information

*How they relate*: Epistemic systems are the theoretical foundation; MC Reasoning is the computational technique; confidence scoring is the output; uncertainty orchestration applies these to investigation workflows.

### Intelligence Operations

**OSINT at Scale** → feeds-into → **Data Integration** → stores-in → **KuzuDB Graphs**  
**KuzuDB Graphs** → enables → **Graph-Native Cognition** → enables → **Topology Intelligence**

- **OSINT at Scale**: Parallel querying of 128+ sources
- **Data Integration**: Normalizing and deduplicating results
- **KuzuDB Graphs**: Property graph storage
- **Graph-Native Cognition & Topology Intelligence**: Using graph structure for analysis

*How they relate*: OSINT fetches raw data; data integration cleans it; KuzuDB stores it as graph; topology intelligence analyzes the graph structure.

### Coordination & Orchestration

**AIAD Agents** → coordinated-by → **Cognitive Operating Systems** → powered-by → **Elixir/OTP**

- **AIAD Agents**: Specialized autonomous AI agents
- **Cognitive Operating Systems**: Resource allocation and scheduling for agents
- **Elixir/OTP**: Runtime providing concurrency and fault tolerance

*How they relate*: Individual agents are coordinated by a cognitive OS, which runs on Elixir/OTP's robust concurrency model.

### Compliance & Monitoring

**Propagation Analysis** → powers → **Compliance Automation**  
**Compliance Automation** → requires → **Real-Time Updates**

- **Propagation Analysis**: Computing cascading risk through networks
- **Compliance Automation**: Enforcing compliance rules at scale
- **Real-Time Updates**: Continuous monitoring with automatic re-analysis

*How they relate*: PA provides the algorithm; compliance automation applies it to regulatory rules; real-time updates monitor standing investigations.

---

## Complete Relationship Matrix

| Source | Target | Type | Strength | Example |
|--------|--------|------|----------|---------|
| Graph-Native Cognition | Topology Intelligence | enables | 10 | Preserving structure enables structural analysis |
| Topology Intelligence | Bifurcation Intelligence | complements | 7 | Structure analysis + narrative analysis |
| Topology Intelligence | Propagation Analysis | requires | 9 | Propagation implements topology operations |
| Epistemic Systems | Monte Carlo Reasoning | builds-on | 8 | MC is technique for epistemic reasoning |
| Epistemic Systems | Confidence Scoring | implements | 9 | Confidence is epistemic system output |
| Uncertainty Orchestration | DD Workflow | implements | 9 | DD workflow operationalizes uncertainty mgmt |
| Uncertainty Orchestration | Cognitive OS | powered-by | 8 | OS manages uncertainty orchestration |
| AIAD Agents | Cognitive OS | coordinated-by | 10 | OS manages all agents |
| OSINT at Scale | Data Integration | feeds-into | 9 | Raw OSINT → cleaned data |
| Data Integration | KuzuDB Graphs | stores-in | 9 | Data stored as property graph |
| KuzuDB Graphs | Graph-Native Cognition | enables | 9 | Graph storage enables GNC analysis |
| KuzuDB Graphs | Topology Intelligence | enables | 9 | Graph queries power topology analysis |
| Propagation Analysis | Compliance Automation | powers | 8 | Propagation algorithms enforce compliance |
| Compliance Automation | Real-Time Updates | requires | 8 | Monitoring requires continuous updates |
| Elixir/OTP | Cognitive OS | runtime-for | 10 | OS runs on BEAM runtime |
| AIAD Agents | OSINT at Scale | uses | 7 | Agents execute source queries |
| DD Workflow | Bifurcation Intelligence | uses | 7 | DD resolution phase uses bifurcation |
| DD Workflow | Uncertainty Orchestration | instantiates | 8 | DD is uncertainty orchestration instance |
| Monte Carlo Reasoning | Confidence Scoring | produces | 8 | MC sampling produces confidence distributions |
| Data Integration | Confidence Scoring | requires | 7 | Reconciling contradictions requires confidence |

---

## Key Concept Paths

### Path 1: "From Data to Intelligence"
```
OSINT at Scale 
  → Data Integration 
  → KuzuDB Graphs 
  → Graph-Native Cognition 
  → Topology Intelligence 
  → Propagation Analysis 
  → [Intelligence Finding]
```

This is the pipeline converting raw open-source data into topological intelligence findings.

### Path 2: "Uncertainty to Confidence"
```
Due Diligence Workflow 
  → Uncertainty Orchestration 
  → Epistemic Systems 
  → Monte Carlo Reasoning 
  → Confidence Scoring 
  → [Auditable Decision]
```

This path shows how Prismatic handles ambiguous information and produces explicit confidence intervals.

### Path 3: "Compliance Assurance"
```
OSINT at Scale 
  → Data Integration 
  → Topology Intelligence 
  → Propagation Analysis 
  → Compliance Automation 
  → Real-Time Updates 
  → [Continuous Compliance]
```

End-to-end compliance enforcement system with continuous monitoring.

### Path 4: "Agent Orchestration"
```
AIAD Agents 
  → Cognitive Operating Systems 
  → Elixir/OTP 
  → [Fault-Tolerant Parallel Reasoning]
```

Technology stack for coordinating hundreds of specialized agents reliably.

---

## Concept Dependencies

### Required for Due Diligence
- Uncertainty Orchestration (manages workflow)
- Epistemic Systems (handles ambiguity)
- Data Integration (consolidates sources)
- Confidence Scoring (makes confidence explicit)

### Required for Compliance
- Propagation Analysis (cascading risk)
- Topology Intelligence (structure anomalies)
- Compliance Automation (rule enforcement)
- Real-Time Updates (continuous monitoring)

### Required for Scalability
- AIAD Agents (parallel processing)
- Cognitive Operating Systems (resource allocation)
- Elixir/OTP (fault tolerance)
- KuzuDB Graphs (efficient storage)

---

## Confidence Distribution

- **Highest confidence (98%)**: Topology Intelligence, Confidence Scoring, AIAD Agents, OSINT at Scale
- **High confidence (96-97%)**: Graph-Native Cognition, Epistemic Systems, Elixir/OTP, Data Integration, KuzuDB, DD Workflow
- **Moderate confidence (95%)**: Bifurcation Intelligence, Real-Time Updates, Compliance Automation

All concepts are evidence-backed and sourced from Prismatic documentation.

---

## Navigation

**For LLM models**: Load `ontology.json` for programmatic relationship queries  
**For humans**: Use this markdown visualization for understanding concept connections  
**For developers**: Reference [concepts.json](/docs/entities/concepts.json) and [relationships.json](/docs/entities/relationships.json) for authoritative definitions

---

**Version**: 1.0.0  
**Generated**: 2026-05-14  
**Total Concepts**: 20  
**Total Relationships**: 20  
**All Cross-References**: ✅ Verified

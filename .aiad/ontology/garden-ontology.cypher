// Garden Ontology - KuzuDB Graph Schema
// Version: 1.0.0
// Purpose: Formal ontology for garden repositories and their relationships
//
// This schema defines the graph structure for reasoning about:
// - Repositories and their relationships
// - Components and extractions
// - Patterns and technologies
// - Evolution and history

// ═══════════════════════════════════════════════════════════════
// NODE TABLES
// ═══════════════════════════════════════════════════════════════

// Repository node - represents a git repository
CREATE NODE TABLE Repository(
    id SERIAL,
    name STRING,
    path STRING,
    tier INT32,
    status STRING,
    file_count INT32,
    lines_of_code INT64,
    created_at TIMESTAMP,
    last_commit TIMESTAMP,
    description STRING,
    PRIMARY KEY(id)
);

// Component node - extractable unit of code
CREATE NODE TABLE Component(
    id SERIAL,
    name STRING,
    type STRING,
    complexity STRING,
    priority STRING,
    extraction_ready BOOLEAN,
    description STRING,
    PRIMARY KEY(id)
);

// TargetApp node - destination for extractions
CREATE NODE TABLE TargetApp(
    id SERIAL,
    name STRING,
    domain STRING,
    path STRING,
    PRIMARY KEY(id)
);

// Technology node - programming languages, frameworks, libraries
CREATE NODE TABLE Technology(
    id SERIAL,
    name STRING,
    category STRING,
    version STRING,
    PRIMARY KEY(id)
);

// Pattern node - design patterns and architectural patterns
CREATE NODE TABLE Pattern(
    id SERIAL,
    name STRING,
    category STRING,
    description STRING,
    example_code STRING,
    PRIMARY KEY(id)
);

// File node - source code files
CREATE NODE TABLE File(
    id SERIAL,
    path STRING,
    language STRING,
    lines INT32,
    last_modified TIMESTAMP,
    PRIMARY KEY(id)
);

// Person node - contributors
CREATE NODE TABLE Person(
    id SERIAL,
    name STRING,
    email STRING,
    role STRING,
    PRIMARY KEY(id)
);

// Extraction node - tracks extraction operations
CREATE NODE TABLE Extraction(
    id SERIAL,
    status STRING,
    started_at TIMESTAMP,
    completed_at TIMESTAMP,
    notes STRING,
    PRIMARY KEY(id)
);

// Session node - Claude Code sessions
CREATE NODE TABLE Session(
    id SERIAL,
    date DATE,
    description STRING,
    achievements STRING[],
    PRIMARY KEY(id)
);

// ═══════════════════════════════════════════════════════════════
// RELATIONSHIP TABLES
// ═══════════════════════════════════════════════════════════════

// Repository contains Component
CREATE REL TABLE CONTAINS(
    FROM Repository TO Component,
    location STRING,
    since DATE
);

// Component depends on Component
CREATE REL TABLE DEPENDS_ON(
    FROM Component TO Component,
    dependency_type STRING,
    required BOOLEAN
);

// Component extracts to TargetApp
CREATE REL TABLE EXTRACTS_TO(
    FROM Component TO TargetApp,
    namespace_mapping STRING,
    estimated_effort STRING
);

// Component uses Technology
CREATE REL TABLE USES(
    FROM Component TO Technology,
    version STRING
);

// Component implements Pattern
CREATE REL TABLE IMPLEMENTS(
    FROM Component TO Pattern,
    variation STRING
);

// Repository has File
CREATE REL TABLE HAS_FILE(
    FROM Repository TO File
);

// Repository forked from Repository
CREATE REL TABLE FORKED_FROM(
    FROM Repository TO Repository,
    fork_date DATE
);

// Repository related to Repository
CREATE REL TABLE RELATED_TO(
    FROM Repository TO Repository,
    relationship_type STRING
);

// Person contributed to Repository
CREATE REL TABLE CONTRIBUTED_TO(
    FROM Person TO Repository,
    commits INT32,
    first_commit DATE,
    last_commit DATE
);

// Extraction involves Component
CREATE REL TABLE EXTRACTION_OF(
    FROM Extraction TO Component
);

// Extraction targets TargetApp
CREATE REL TABLE EXTRACTION_TARGET(
    FROM Extraction TO TargetApp
);

// Session worked on Repository
CREATE REL TABLE WORKED_ON(
    FROM Session TO Repository,
    changes STRING[]
);

// Session extracted Component
CREATE REL TABLE EXTRACTED(
    FROM Session TO Component
);

// ═══════════════════════════════════════════════════════════════
// INITIAL DATA - REPOSITORIES
// ═══════════════════════════════════════════════════════════════

// Tier 1 - Production
CREATE (r:Repository {name: 'sig', path: 'garden/sig', tier: 1, status: 'production', file_count: 770, description: 'OSINT Intelligence Platform'});
CREATE (r:Repository {name: 'prismatic', path: 'garden/prismatic', tier: 1, status: 'production', file_count: 179, description: 'AI Framework Core'});

// Tier 2 - Beta
CREATE (r:Repository {name: 'code-weaver', path: 'garden/code-weaver', tier: 2, status: 'beta', file_count: 87, description: 'LSP & AI Code Intelligence'});
CREATE (r:Repository {name: 'crisstal', path: 'garden/crisstal', tier: 2, status: 'beta', file_count: 114, description: 'Web Scraping Framework'});
CREATE (r:Repository {name: 'kuzu-ex', path: 'garden/kuzu-ex', tier: 2, status: 'beta', file_count: 29, description: 'KuzuDB Elixir SDK'});
CREATE (r:Repository {name: 'browser-scout', path: 'garden/browser-scout', tier: 2, status: 'beta', file_count: 4, description: 'Playwright Browser Automation'});
CREATE (r:Repository {name: 'v6', path: 'garden/v6', tier: 2, status: 'beta', file_count: 32, description: 'Rust NIFs & Broadway'});

// Tier 4 - Archive
CREATE (r:Repository {name: 'prismatic-legacy', path: 'garden/prismatic-legacy', tier: 4, status: 'archive', file_count: 1302, description: 'Original OSINT Framework'});
CREATE (r:Repository {name: 'platform', path: 'garden/platform', tier: 4, status: 'archive', file_count: 331, description: 'Legacy Platform'});

// ═══════════════════════════════════════════════════════════════
// INITIAL DATA - COMPONENTS
// ═══════════════════════════════════════════════════════════════

CREATE (c:Component {name: 'blackboard', type: 'architecture', complexity: 'medium', priority: 'CRITICAL', extraction_ready: true, description: 'Multi-agent coordination hub'});
CREATE (c:Component {name: 'osint_providers', type: 'data_source', complexity: 'high', priority: 'HIGH', extraction_ready: true, description: '250+ OSINT data providers'});
CREATE (c:Component {name: 'kuzu_client', type: 'sdk', complexity: 'medium', priority: 'HIGH', extraction_ready: true, description: 'KuzuDB client library'});
CREATE (c:Component {name: 'rust_nifs', type: 'performance', complexity: 'high', priority: 'HIGH', extraction_ready: true, description: 'High-performance Rust NIFs'});
CREATE (c:Component {name: 'browser_pool', type: 'pool', complexity: 'medium', priority: 'MEDIUM', extraction_ready: true, description: 'Browser instance pool'});
CREATE (c:Component {name: 'crawler', type: 'scraping', complexity: 'medium', priority: 'HIGH', extraction_ready: true, description: 'Web crawler engine'});
CREATE (c:Component {name: 'multi_level_cache', type: 'caching', complexity: 'medium', priority: 'HIGH', extraction_ready: true, description: 'L1/L2 caching system'});

// ═══════════════════════════════════════════════════════════════
// INITIAL DATA - TARGET APPS
// ═══════════════════════════════════════════════════════════════

CREATE (t:TargetApp {name: 'prismatic_agents', domain: 'agents', path: 'apps/prismatic_agents'});
CREATE (t:TargetApp {name: 'prismatic_osint_sources', domain: 'osint', path: 'apps/prismatic_osint_sources'});
CREATE (t:TargetApp {name: 'prismatic_storage_kuzudb', domain: 'storage', path: 'apps/prismatic_storage_kuzudb'});
CREATE (t:TargetApp {name: 'prismatic_perf', domain: 'performance', path: 'apps/prismatic_perf'});
CREATE (t:TargetApp {name: 'prismatic_crawlers', domain: 'scraping', path: 'apps/prismatic_crawlers'});
CREATE (t:TargetApp {name: 'prismatic_storage_core', domain: 'storage', path: 'apps/prismatic_storage_core'});

// ═══════════════════════════════════════════════════════════════
// INITIAL DATA - TECHNOLOGIES
// ═══════════════════════════════════════════════════════════════

CREATE (t:Technology {name: 'Elixir', category: 'language', version: '1.19'});
CREATE (t:Technology {name: 'Phoenix', category: 'framework', version: '1.7'});
CREATE (t:Technology {name: 'Rust', category: 'language', version: '2021'});
CREATE (t:Technology {name: 'Rustler', category: 'library', version: '0.32'});
CREATE (t:Technology {name: 'Broadway', category: 'library', version: '1.1'});
CREATE (t:Technology {name: 'GenStage', category: 'library', version: '1.2'});
CREATE (t:Technology {name: 'Playwright', category: 'tool', version: 'latest'});
CREATE (t:Technology {name: 'KuzuDB', category: 'database', version: '0.6'});
CREATE (t:Technology {name: 'Nebulex', category: 'library', version: '2.6'});
CREATE (t:Technology {name: 'Floki', category: 'library', version: '0.35'});

// ═══════════════════════════════════════════════════════════════
// INITIAL DATA - PATTERNS
// ═══════════════════════════════════════════════════════════════

CREATE (p:Pattern {name: 'Blackboard', category: 'architecture', description: 'Multi-agent coordination via shared knowledge space'});
CREATE (p:Pattern {name: 'Behaviour', category: 'design', description: 'Interface-based polymorphism in Elixir'});
CREATE (p:Pattern {name: 'GenServer Pool', category: 'concurrency', description: 'Worker pool with checkout/checkin'});
CREATE (p:Pattern {name: 'Pipeline', category: 'data', description: 'Data transformation through stages'});
CREATE (p:Pattern {name: 'Circuit Breaker', category: 'resilience', description: 'Fault tolerance for external services'});
CREATE (p:Pattern {name: 'Rate Limiter', category: 'resilience', description: 'Request throttling'});
CREATE (p:Pattern {name: 'DSL Macros', category: 'design', description: 'Domain-specific language via macros'});

// ═══════════════════════════════════════════════════════════════
// INITIAL DATA - RELATIONSHIPS
// ═══════════════════════════════════════════════════════════════

// Repository contains Component
MATCH (r:Repository {name: 'sig'}), (c:Component {name: 'blackboard'})
CREATE (r)-[:CONTAINS {location: 'lib/sig/blackboard/'}]->(c);

MATCH (r:Repository {name: 'sig'}), (c:Component {name: 'osint_providers'})
CREATE (r)-[:CONTAINS {location: 'lib/sig/providers/'}]->(c);

MATCH (r:Repository {name: 'kuzu-ex'}), (c:Component {name: 'kuzu_client'})
CREATE (r)-[:CONTAINS {location: 'lib/kuzu_ex/'}]->(c);

MATCH (r:Repository {name: 'v6'}), (c:Component {name: 'rust_nifs'})
CREATE (r)-[:CONTAINS {location: 'native/v6_nif/'}]->(c);

MATCH (r:Repository {name: 'browser-scout'}), (c:Component {name: 'browser_pool'})
CREATE (r)-[:CONTAINS {location: 'lib/browser_scout/'}]->(c);

MATCH (r:Repository {name: 'crisstal'}), (c:Component {name: 'crawler'})
CREATE (r)-[:CONTAINS {location: 'lib/crisstal/crawler/'}]->(c);

MATCH (r:Repository {name: 'prismatic-legacy'}), (c:Component {name: 'multi_level_cache'})
CREATE (r)-[:CONTAINS {location: 'lib/prismatic/cache/'}]->(c);

// Component extracts to TargetApp
MATCH (c:Component {name: 'blackboard'}), (t:TargetApp {name: 'prismatic_agents'})
CREATE (c)-[:EXTRACTS_TO {namespace_mapping: 'Sig.Blackboard -> PrismaticAgents.Blackboard', estimated_effort: '4 hours'}]->(t);

MATCH (c:Component {name: 'osint_providers'}), (t:TargetApp {name: 'prismatic_osint_sources'})
CREATE (c)-[:EXTRACTS_TO {namespace_mapping: 'Sig.Provider -> PrismaticOsintSources.Provider', estimated_effort: '2 days'}]->(t);

MATCH (c:Component {name: 'kuzu_client'}), (t:TargetApp {name: 'prismatic_storage_kuzudb'})
CREATE (c)-[:EXTRACTS_TO {namespace_mapping: 'KuzuEx -> PrismaticStorage.Kuzudb', estimated_effort: '6 hours'}]->(t);

MATCH (c:Component {name: 'rust_nifs'}), (t:TargetApp {name: 'prismatic_perf'})
CREATE (c)-[:EXTRACTS_TO {namespace_mapping: 'V6.Nif -> PrismaticPerf.Nif', estimated_effort: '1 day'}]->(t);

// Component implements Pattern
MATCH (c:Component {name: 'blackboard'}), (p:Pattern {name: 'Blackboard'})
CREATE (c)-[:IMPLEMENTS]->(p);

MATCH (c:Component {name: 'osint_providers'}), (p:Pattern {name: 'Behaviour'})
CREATE (c)-[:IMPLEMENTS]->(p);

MATCH (c:Component {name: 'browser_pool'}), (p:Pattern {name: 'GenServer Pool'})
CREATE (c)-[:IMPLEMENTS]->(p);

// ═══════════════════════════════════════════════════════════════
// USEFUL QUERIES
// ═══════════════════════════════════════════════════════════════

// Find all extractable components with their targets
// MATCH (r:Repository)-[:CONTAINS]->(c:Component)-[:EXTRACTS_TO]->(t:TargetApp)
// WHERE c.extraction_ready = true
// RETURN r.name AS source, c.name AS component, t.name AS target, c.priority

// Find dependency chains
// MATCH path = (c1:Component)-[:DEPENDS_ON*]->(c2:Component)
// RETURN c1.name, c2.name, length(path) AS depth

// Find patterns used across repositories
// MATCH (r:Repository)-[:CONTAINS]->(c:Component)-[:IMPLEMENTS]->(p:Pattern)
// RETURN p.name, collect(r.name) AS repositories

// Find extraction path for a component
// MATCH (r:Repository)-[:CONTAINS]->(c:Component {name: 'blackboard'})-[:EXTRACTS_TO]->(t:TargetApp)
// RETURN r.path, c.name, t.path

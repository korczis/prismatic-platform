-- Czech Seed Data Schema v1.0.0
-- Synthetic entity dataset with 1k entities and 7k relationships
-- Compatible with KuzuDB graph database

-- Entity Node Tables
CREATE NODE TABLE IF NOT EXISTS Jurisdiction(
  id STRING,
  canonical_name STRING,
  normalized_name STRING,
  external STRING,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING,
  PRIMARY KEY(id)
);

CREATE NODE TABLE IF NOT EXISTS Person(
  id STRING,
  canonical_name STRING,
  normalized_name STRING,
  external STRING,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING,
  PRIMARY KEY(id)
);

CREATE NODE TABLE IF NOT EXISTS Company(
  id STRING,
  canonical_name STRING,
  normalized_name STRING,
  external STRING,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING,
  PRIMARY KEY(id)
);

CREATE NODE TABLE IF NOT EXISTS Organization(
  id STRING,
  canonical_name STRING,
  normalized_name STRING,
  external STRING,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING,
  PRIMARY KEY(id)
);

-- Relationship Tables
-- Note: KuzuDB requires explicit FROM/TO type combinations

-- ADVISES relationships (persons advising companies/orgs)
CREATE REL TABLE IF NOT EXISTS ADVISES_PC(
  FROM Person TO Company,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS ADVISES_PO(
  FROM Person TO Organization,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

-- ASSOCIATED_WITH relationships (all entity types can associate)
CREATE REL TABLE IF NOT EXISTS ASSOCIATED_WITH_PP(
  FROM Person TO Person,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS ASSOCIATED_WITH_PC(
  FROM Person TO Company,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS ASSOCIATED_WITH_CC(
  FROM Company TO Company,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS ASSOCIATED_WITH_CO(
  FROM Company TO Organization,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

-- BOARD_OF relationships (persons to companies/orgs)
CREATE REL TABLE IF NOT EXISTS BOARD_OF_PC(
  FROM Person TO Company,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS BOARD_OF_PO(
  FROM Person TO Organization,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

-- INVOLVED_IN relationships
CREATE REL TABLE IF NOT EXISTS INVOLVED_IN_PC(
  FROM Person TO Company,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS INVOLVED_IN_PO(
  FROM Person TO Organization,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

-- LOCATED_IN relationships (entities to jurisdictions)
CREATE REL TABLE IF NOT EXISTS LOCATED_IN_CJ(
  FROM Company TO Jurisdiction,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS LOCATED_IN_OJ(
  FROM Organization TO Jurisdiction,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS LOCATED_IN_PJ(
  FROM Person TO Jurisdiction,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

-- OWNS relationships (persons/companies owning companies)
CREATE REL TABLE IF NOT EXISTS OWNS_PC(
  FROM Person TO Company,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS OWNS_CC(
  FROM Company TO Company,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

-- WORKS_AT relationships (persons working at companies/orgs)
CREATE REL TABLE IF NOT EXISTS WORKS_AT_PC(
  FROM Person TO Company,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

CREATE REL TABLE IF NOT EXISTS WORKS_AT_PO(
  FROM Person TO Organization,
  confidence DOUBLE,
  visibility_scope STRING,
  created_at STRING,
  evidence_ref STRING
);

-- Indexes for performance
-- Note: KuzuDB automatically creates indexes on PRIMARY KEY columns
-- Additional indexes for frequent query patterns:

-- Index on entity types (simulated via table structure)
-- Index on confidence scores for quality filtering
-- Index on created_at for temporal queries
-- Index on visibility_scope for access control

-- Metadata tracking table
CREATE NODE TABLE IF NOT EXISTS SeedMetadata(
  dataset_id STRING,
  version STRING,
  loaded_at STRING,
  entity_count INT64,
  edge_count INT64,
  status STRING,
  PRIMARY KEY(dataset_id)
);

-- Load completion marker
INSERT INTO SeedMetadata VALUES (
  'czech_synthetic_v1',
  '1.0.0',
  '', -- Will be set during actual load
  1000,
  7000,
  'pending'
);
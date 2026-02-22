# OSINT People Investigation Database Schema

## Overview

Comprehensive database schema for OSINT investigations targeting Czech persons like "Tomio Okamura - SPD". The schema supports deep investigations into individuals, organizations, relationships, events, documents, and properties with full Czech legal system integration.

## Architecture

### Core Entities

1. **osint_persons** - Comprehensive person profiles
2. **osint_organizations** - Organizations (political parties, companies, NGOs)
3. **osint_relationships** - All types of relationships between entities
4. **osint_events** - Political, business, legal, and media events
5. **osint_documents** - Documents, media, and evidence
6. **osint_properties** - Real estate, vehicles, financial assets
7. **osint_investigations** - Investigation management and tracking

### Key Features

#### 1. Czech-Specific Integration

- **IČO (Identifikační číslo osoby)** - Company registration numbers
- **DIČ (Daňové identifikační číslo)** - Tax identification numbers
- **Rodné číslo** - Czech birth numbers (personal ID)
- **ČÚZK Integration** - Czech cadastral office data (land registry)
- **Court System** - Czech court cases, judgments, proceedings
- **ISIR** - Insolvency register integration
- **Commercial Register** - Company registry data

#### 2. Graph Database Integration

All relationships support graph visualization:
- Polymorphic relationships (person-to-person, person-to-org, org-to-org)
- Network metrics (centrality, betweenness, clustering)
- Bidirectional relationship tracking
- Temporal relationship tracking

#### 3. Full-Text Search

PostgreSQL text search across:
- Person names and identifiers
- Organization names and business activities
- Event descriptions and context
- Document content and OCR text
- Property addresses and descriptions

#### 4. Spatial Data (PostGIS)

- Property coordinates and boundaries
- Event locations
- Geographic clustering and analysis

#### 5. Audit Trails

Complete data provenance:
- Data sources tracking
- Verification status and confidence scores
- Change history
- Last verified timestamps
- Verified by user tracking

## Entity Details

### 1. Persons (osint_persons)

**Purpose**: Store comprehensive profiles of Czech persons under investigation.

**Key Fields**:
- **Identity**: Full name, birth number (rodné číslo), passport, ID card
- **Demographics**: Birth date, nationality, gender, education
- **Political**: Party membership, positions, ideology, affiliations
- **Professional**: Occupation, employer, job titles, employment history
- **Business**: IČO numbers, company positions, shareholdings
- **Social Media**: Facebook, Twitter, LinkedIn, Instagram profiles
- **Legal**: Court cases, criminal record, bankruptcy proceedings
- **Assets**: Properties, estimated wealth, luxury items
- **Risk**: Risk level, risk factors, red flags, compliance status

**Indexes**:
- Unique index on `birth_number` (Czech national identifier)
- Full-text search on name, political party, occupation
- Trigram index for fuzzy name matching
- GIN indexes on JSONB fields (political_affiliations, business_interests)

**Example Use Case**:
```sql
-- Find all SPD party members with high risk scores
SELECT * FROM osint_persons
WHERE political_party = 'SPD'
  AND risk_level IN ('high', 'critical')
  AND verification_status = 'verified'
ORDER BY last_activity_date DESC;
```

### 2. Organizations (osint_organizations)

**Purpose**: Track political parties, companies, NGOs, and government entities.

**Key Fields**:
- **Identity**: IČO, DIČ, registration numbers, legal forms
- **Political Party**: Ideology, founding date, leader, seats, election results
- **Company**: Share capital, revenue, profit, employees, shareholders
- **Leadership**: CEO, board members, statutory representatives, beneficial owners
- **Legal**: Court cases, bankruptcy, enforcement proceedings, tax violations
- **Financial**: Bank accounts, financial statements, credit rating
- **Properties**: Real estate, intellectual property, vehicles
- **Contracts**: Public contracts, EU subsidies, government grants

**Indexes**:
- Unique index on `ico` (Czech company ID)
- Full-text search on name, business sector
- GIN indexes on social_media_profiles, business_activities

**Example Use Case**:
```sql
-- Find all political parties with their election results
SELECT name, party_ideology, parliamentary_seats, election_results
FROM osint_organizations
WHERE organization_type = 'political_party'
  AND legal_status = 'active'
ORDER BY parliamentary_seats DESC NULLS LAST;
```

### 3. Relationships (osint_relationships)

**Purpose**: Model all connections between persons and organizations.

**Polymorphic Design**:
- `source_type` + `source_id` → person or organization
- `target_type` + `target_id` → person or organization

**Relationship Types**:
- **Family**: parent, child, sibling, spouse
- **Business**: director, shareholder, employee, partner
- **Political**: member, supporter, donor, advisor
- **Legal**: plaintiff, defendant, witness, attorney

**Key Fields**:
- **Temporal**: start_date, end_date, is_current, duration_days
- **Strength**: relationship_strength, interaction_frequency
- **Financial**: financial_value, transactions, benefits
- **Evidence**: evidence_type, quality, source_documents
- **Network**: centrality, betweenness, clustering_coefficient

**Indexes**:
- Composite index on (source_id, target_id, relationship_type)
- GIN indexes on relationship_details, network_metrics

**Constraints**:
- No self-relationships
- Valid date ranges (end_date >= start_date)
- Automatic duration calculation via trigger

**Example Use Case**:
```sql
-- Find all business relationships for a person
SELECT
  r.*,
  CASE
    WHEN r.target_type = 'organization' THEN o.name
    WHEN r.target_type = 'person' THEN p.full_name
  END as related_to
FROM osint_relationships r
LEFT JOIN osint_organizations o ON r.target_id = o.id AND r.target_type = 'organization'
LEFT JOIN osint_persons p ON r.target_id = p.id AND r.target_type = 'person'
WHERE r.source_id = $person_id
  AND r.relationship_category = 'business'
  AND r.is_current = true;
```

### 4. Events (osint_events)

**Purpose**: Track significant events in persons' and organizations' timelines.

**Event Categories**:
- **Political**: Elections, appointments, resignations, legislative votes
- **Business**: Company formations, acquisitions, bankruptcies
- **Legal**: Court cases, judgments, proceedings
- **Media**: Interviews, statements, controversies, scandals

**Key Fields**:
- **Classification**: event_type, category, subcategory, severity
- **Temporal**: event_date, event_datetime, duration, is_ongoing
- **Location**: Address, city, coordinates (PostGIS), location_details
- **Participants**: related_persons, related_organizations, participants
- **Impact**: significance_score, impact_level, public_interest_score
- **Media**: media_mentions, sentiment, social_media_engagement
- **Verification**: verification_status, fact_check_status, credibility_score

**Indexes**:
- Spatial index on coordinates (GIST)
- Composite index on (event_category, event_date)
- GIN indexes on related_persons, related_organizations, hashtags

**Example Use Case**:
```sql
-- Timeline of events for a political figure
SELECT
  event_date,
  title,
  event_type,
  event_category,
  significance_score,
  media_mentions_count
FROM osint_events
WHERE $person_id = ANY(related_persons)
  AND event_category IN ('political', 'media')
ORDER BY event_date DESC
LIMIT 50;
```

### 5. Documents (osint_documents)

**Purpose**: Store and index all investigation documents and evidence.

**Document Categories**:
- **Legal**: Court judgments, contracts, legal filings
- **Financial**: Financial statements, tax records, invoices
- **Media**: News articles, interviews, social media posts
- **Official**: Government documents, permits, registrations

**Key Fields**:
- **Identity**: document_number, case_number, registry_number
- **File**: file_path, file_url, file_hash (MD5, SHA256), mime_type
- **Content**: full_text, ocr_text, keywords, named_entities
- **Analysis**: sentiment_score, topics, entities_extracted
- **Processing**: indexed, analyzed, extracted, ocr_quality_score
- **Evidence**: is_evidence, evidence_type, chain_of_custody

**Indexes**:
- Unique index on `file_hash_sha256` (deduplication)
- Full-text search on title, description, full_text, ocr_text
- GIN indexes on entities_extracted, named_entities

**Example Use Case**:
```sql
-- Find all court documents related to a person
SELECT
  d.title,
  d.document_date,
  d.court_name,
  d.case_number,
  d.legal_outcome,
  d.file_url
FROM osint_documents d
WHERE d.document_category = 'legal'
  AND d.document_type = 'court_judgment'
  AND $person_id = ANY(d.related_persons)
ORDER BY d.document_date DESC;
```

### 6. Properties (osint_properties)

**Purpose**: Track real estate, vehicles, financial instruments, and other assets.

**Property Types**:
- **Real Estate**: Land, buildings, apartments, commercial properties
- **Vehicles**: Cars, motorcycles, boats, aircraft
- **Financial**: Stocks, bonds, investment funds
- **Intellectual Property**: Patents, trademarks, copyrights
- **Business Assets**: Equipment, inventory, goodwill

**Key Fields**:
- **Cadastral (ČÚZK)**: cadastral_number, lv_number, parcel_number
- **Location**: Address, coordinates, polygon (PostGIS for land parcels)
- **Details**: area, built_area, construction_year, floors_count
- **Ownership**: owner_id, ownership_type, co_owners, ownership_history
- **Legal**: legal_status, encumbrances, mortgages, liens
- **Valuation**: market_value, assessed_value, purchase_price
- **Vehicle**: VIN, registration_number, make, model, year

**Indexes**:
- Spatial indexes on coordinates and polygon (GIST)
- Index on cadastral_number, lv_number (Czech land registry)
- Unique index on VIN (vehicle identification)

**Example Use Case**:
```sql
-- Find all properties owned by a person with total value
SELECT
  p.property_type,
  p.property_category,
  p.address,
  p.market_value,
  p.cadastral_number,
  p.ownership_type
FROM osint_properties p
WHERE p.owner_id = $person_id
  AND p.legal_status != 'disputed'
ORDER BY p.market_value DESC NULLS LAST;

-- Calculate total property value
SELECT SUM(market_value) as total_property_value
FROM osint_properties
WHERE owner_id = $person_id;
```

### 7. Investigations (osint_investigations)

**Purpose**: Manage investigation workflows and track progress.

**Enhanced Fields** (from migration 20251002010600):
- **Classification**: investigation_type, category, priority, status
- **Target**: primary_target_type, primary_target_id, target_name
- **Team**: lead_investigator, assigned_team, external_collaborators
- **Scope**: objectives, methodology, key_questions
- **Progress**: progress_percentage, milestones, tasks
- **Findings**: key_findings, risk_assessment, red_flags
- **Statistics**: persons_count, organizations_count, events_count, etc.

**Example Use Case**:
```sql
-- Active investigations with progress
SELECT
  name,
  investigation_type,
  target_name,
  lead_investigator,
  progress_percentage,
  persons_count,
  organizations_count,
  events_count
FROM osint_investigations
WHERE investigation_status = 'active'
ORDER BY investigation_priority DESC, start_date DESC;
```

## Performance Optimizations

### 1. Indexes

**Full-Text Search**:
```sql
-- Person name search
CREATE INDEX idx_osint_persons_fulltext ON osint_persons
USING GIN(to_tsvector('simple',
  coalesce(full_name, '') || ' ' ||
  coalesce(political_party, '') || ' ' ||
  coalesce(occupation, '')
));

-- Document content search
CREATE INDEX idx_osint_documents_fulltext ON osint_documents
USING GIN(to_tsvector('simple',
  coalesce(title, '') || ' ' ||
  coalesce(full_text, '') || ' ' ||
  coalesce(ocr_text, '')
));
```

**Fuzzy Matching**:
```sql
-- Trigram indexes for fuzzy name search
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE INDEX idx_osint_persons_name_trigram ON osint_persons
USING GIN(full_name gin_trgm_ops);
```

**Spatial Queries**:
```sql
-- PostGIS indexes for geographic queries
CREATE INDEX idx_osint_properties_coordinates ON osint_properties
USING GIST(coordinates);

CREATE INDEX idx_osint_events_coordinates ON osint_events
USING GIST(coordinates);
```

**JSONB Queries**:
```sql
-- GIN indexes for JSONB field queries
CREATE INDEX ON osint_persons USING GIN(political_affiliations);
CREATE INDEX ON osint_organizations USING GIN(social_media_profiles);
CREATE INDEX ON osint_relationships USING GIN(network_metrics);
```

### 2. Partitioning

For large-scale investigations, consider table partitioning:

```sql
-- Partition events by year
CREATE TABLE osint_events_2024 PARTITION OF osint_events
FOR VALUES FROM ('2024-01-01') TO ('2025-01-01');

CREATE TABLE osint_events_2025 PARTITION OF osint_events
FOR VALUES FROM ('2025-01-01') TO ('2026-01-01');
```

### 3. Materialized Views

Pre-computed aggregations for dashboards:

```sql
CREATE MATERIALIZED VIEW osint_person_summary AS
SELECT
  p.id,
  p.full_name,
  p.political_party,
  p.risk_level,
  COUNT(DISTINCT r.id) as relationship_count,
  COUNT(DISTINCT e.id) as event_count,
  COUNT(DISTINCT pr.id) as property_count,
  SUM(pr.market_value) as total_property_value
FROM osint_persons p
LEFT JOIN osint_relationships r ON (r.source_id = p.id OR r.target_id = p.id)
LEFT JOIN osint_events e ON p.id = ANY(e.related_persons)
LEFT JOIN osint_properties pr ON pr.owner_id = p.id
GROUP BY p.id, p.full_name, p.political_party, p.risk_level;

CREATE UNIQUE INDEX ON osint_person_summary (id);
```

## Data Quality

### 1. Verification Workflow

All entities support verification tracking:
- `verification_status`: verified, unverified, disputed, pending
- `confidence_score`: 0.00 to 1.00
- `data_quality_score`: Overall data quality
- `last_verified_at`: Timestamp of last verification
- `verified_by`: User who verified the data

### 2. Data Sources Tracking

JSON field storing provenance:
```json
{
  "sources": [
    {
      "type": "commercial_register",
      "url": "https://or.justice.cz/...",
      "retrieved_at": "2025-10-02T10:30:00Z",
      "reliability": "high"
    },
    {
      "type": "media_article",
      "url": "https://example.com/article",
      "retrieved_at": "2025-10-02T11:00:00Z",
      "reliability": "medium"
    }
  ]
}
```

### 3. Audit Triggers

Automatic timestamp updates:
```sql
CREATE TRIGGER update_osint_persons_updated_at
BEFORE UPDATE ON osint_persons
FOR EACH ROW
EXECUTE FUNCTION update_updated_at_column();
```

## Common Queries

### Example 1: Comprehensive Person Profile

```sql
-- Get complete profile with all related data
SELECT
  p.*,
  (SELECT json_agg(o.*) FROM osint_organizations o
   WHERE o.id = ANY(
     SELECT DISTINCT
       CASE
         WHEN r.source_type = 'organization' THEN r.source_id
         WHEN r.target_type = 'organization' THEN r.target_id
       END
     FROM osint_relationships r
     WHERE (r.source_id = p.id AND r.source_type = 'person')
        OR (r.target_id = p.id AND r.target_type = 'person')
   )) as organizations,
  (SELECT json_agg(e.*) FROM osint_events e
   WHERE p.id = ANY(e.related_persons)) as events,
  (SELECT json_agg(pr.*) FROM osint_properties pr
   WHERE pr.owner_id = p.id) as properties,
  (SELECT COUNT(*) FROM osint_documents d
   WHERE p.id = ANY(d.related_persons)) as documents_count
FROM osint_persons p
WHERE p.full_name_normalized ILIKE '%tomio okamura%';
```

### Example 2: Political Network Analysis

```sql
-- Find all SPD party connections
WITH spd_persons AS (
  SELECT id, full_name FROM osint_persons
  WHERE political_party = 'SPD'
),
spd_relationships AS (
  SELECT
    r.*,
    sp1.full_name as source_name,
    sp2.full_name as target_name
  FROM osint_relationships r
  JOIN spd_persons sp1 ON r.source_id = sp1.id AND r.source_type = 'person'
  JOIN spd_persons sp2 ON r.target_id = sp2.id AND r.target_type = 'person'
  WHERE r.is_current = true
)
SELECT * FROM spd_relationships
ORDER BY relationship_strength DESC;
```

### Example 3: Property Ownership Analysis

```sql
-- High-value properties owned by political figures
SELECT
  p.full_name,
  p.political_party,
  pr.property_type,
  pr.address,
  pr.market_value,
  pr.cadastral_number,
  pr.ownership_start_date
FROM osint_properties pr
JOIN osint_persons p ON pr.owner_id = p.id
WHERE p.political_party IS NOT NULL
  AND pr.market_value > 10000000  -- Over 10 million CZK
ORDER BY pr.market_value DESC;
```

## Migration Files

All migrations are located in `/Users/korczis/dev/prismatic-platform/apps/prismatic/priv/repo/migrations/`:

1. `20251002010000_create_osint_persons.exs` - Person profiles
2. `20251002010100_create_osint_organizations.exs` - Organizations
3. `20251002010200_create_osint_relationships.exs` - Relationships
4. `20251002010300_create_osint_events.exs` - Events
5. `20251002010400_create_osint_documents.exs` - Documents
6. `20251002010500_create_osint_properties.exs` - Properties
7. `20251002010600_enhance_osint_investigations.exs` - Enhanced investigations

## Ecto Schemas

Schema files are located in `/Users/korczis/dev/prismatic-platform/apps/prismatic/lib/prismatic/osint/`:

1. `person.ex` - Person schema with query functions
2. `organization.ex` - (To be created)
3. `relationship.ex` - (To be created)
4. `event.ex` - (To be created)
5. `document.ex` - (To be created)
6. `property.ex` - (To be created)

## Next Steps

1. **Complete Ecto Schemas**: Create remaining schema files
2. **Seed Data**: Create seed file for testing with sample Czech politicians
3. **GraphQL API**: Build API for querying investigation data
4. **LiveView Dashboard**: Create interactive investigation dashboard
5. **Data Importers**: Build importers for Czech registries (ARES, ISIR, Justice.cz)
6. **Graph Visualization**: Integrate with KuzuDB for network visualization
7. **Full-Text Search**: Integrate with Meilisearch for advanced search

## Czech Data Sources Integration

### Planned Integrations

1. **ARES** (Administrative Register of Economic Subjects)
   - Company data, IČO lookup, financial data
   - https://ares.gov.cz/

2. **Justice.cz** (Czech Courts)
   - Court cases, judgments, insolvency
   - https://www.justice.cz/

3. **ISIR** (Insolvency Register)
   - Bankruptcy proceedings, insolvency data
   - https://isir.justice.cz/

4. **ČÚZK** (Czech Cadastral Office)
   - Land registry, property ownership
   - https://www.cuzk.cz/

5. **Commercial Register** (Obchodní rejstřík)
   - Company registrations, statutory representatives
   - https://or.justice.cz/

## Conclusion

This schema provides a comprehensive foundation for OSINT investigations targeting Czech persons and organizations. It supports:

- Deep biographical and business intelligence
- Complete relationship mapping
- Property and asset tracking
- Event timeline reconstruction
- Full audit trails and data provenance
- Czech legal system integration
- Performance-optimized queries
- Graph database compatibility

The design prioritizes flexibility, data quality, and investigative workflows while maintaining performance for large-scale investigations.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

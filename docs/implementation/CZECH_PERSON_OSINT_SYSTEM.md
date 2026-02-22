# Czech Person OSINT Investigation System

## Overview

Comprehensive OSINT system for investigating Czech political figures, business leaders, and public
persons like "Tomio Okamura - SPD" with full data linkage, relationship mapping, and timeline
construction.

## Architecture Components

### 1. Database Schema

#### Person Profiles

```sql
CREATE TABLE person_profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Core Identity
  full_name TEXT NOT NULL,
  first_name TEXT,
  last_name TEXT,
  birth_name TEXT,
  date_of_birth DATE,
  birth_place TEXT,
  nationality TEXT[],

  -- Identification Numbers
  rodne_cislo TEXT, -- Czech birth number
  passport_number TEXT,
  id_card_number TEXT,

  -- Political Affiliation
  political_party TEXT,
  political_position TEXT,
  parliamentary_status TEXT,
  elected_date DATE,

  -- Contact & Location
  residential_address JSONB,
  mailing_address JSONB,
  email_addresses TEXT[],
  phone_numbers TEXT[],

  -- Professional
  occupation TEXT,
  employer TEXT,
  education JSONB[],

  -- Public Profile
  bio_summary TEXT,
  public_profile_url TEXT,
  social_media_links JSONB,

  -- Investigation Metadata
  investigation_status TEXT DEFAULT 'active',
  risk_score INTEGER DEFAULT 0,
  confidence_score INTEGER DEFAULT 0,

  -- Full-text Search
  search_vector tsvector,

  -- Audit
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  created_by UUID,

  -- Indexes
  CONSTRAINT person_profiles_risk_score_check CHECK (risk_score BETWEEN 0 AND 100),
  CONSTRAINT person_profiles_confidence_check CHECK (confidence_score BETWEEN 0 AND 100)
);

CREATE INDEX person_profiles_full_name_idx ON person_profiles(full_name);
CREATE INDEX person_profiles_political_party_idx ON person_profiles(political_party);
CREATE INDEX person_profiles_search_vector_idx ON person_profiles USING GIN(search_vector);
CREATE INDEX person_profiles_birth_date_idx ON person_profiles(date_of_birth);
```

#### Business Connections

```sql
CREATE TABLE person_business_connections (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Company Information
  company_ico TEXT NOT NULL, -- Czech company ID
  company_name TEXT NOT NULL,
  company_dic TEXT, -- VAT ID

  -- Role & Position
  position_type TEXT NOT NULL, -- 'owner', 'director', 'statutory_representative', 'shareholder', 'employee'
  position_title TEXT,
  ownership_percentage NUMERIC(5,2),

  -- Dates
  start_date DATE,
  end_date DATE,
  is_current BOOLEAN DEFAULT TRUE,

  -- Financial Data
  declared_income NUMERIC(15,2),
  share_value NUMERIC(15,2),
  currency TEXT DEFAULT 'CZK',

  -- Source & Evidence
  source_type TEXT NOT NULL, -- 'commercial_register', 'justice_cz', 'media', 'public_disclosure'
  source_url TEXT,
  source_document_id UUID,

  -- Verification
  verified BOOLEAN DEFAULT FALSE,
  verification_date TIMESTAMPTZ,

  -- Metadata
  notes TEXT,
  metadata JSONB,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),

  CONSTRAINT valid_ownership CHECK (ownership_percentage >= 0 AND ownership_percentage <= 100)
);

CREATE INDEX person_business_ico_idx ON person_business_connections(company_ico);
CREATE INDEX person_business_person_idx ON person_business_connections(person_id);
CREATE INDEX person_business_current_idx ON person_business_connections(is_current) WHERE is_current = TRUE;
```

#### Property Ownership

```sql
CREATE TABLE person_property_ownership (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Cadastral Information
  cadastral_unit TEXT NOT NULL,
  parcel_number TEXT NOT NULL,
  building_number TEXT,
  property_type TEXT NOT NULL, -- 'land', 'building', 'apartment', 'commercial'

  -- Location
  address TEXT,
  city TEXT,
  postal_code TEXT,
  gps_coordinates POINT,

  -- Ownership Details
  ownership_type TEXT NOT NULL, -- 'full', 'partial', 'cooperative'
  ownership_share TEXT, -- "1/2", "1/4", etc.
  acquisition_date DATE,
  acquisition_method TEXT, -- 'purchase', 'inheritance', 'gift', 'other'

  -- Valuation
  purchase_price NUMERIC(15,2),
  current_valuation NUMERIC(15,2),
  valuation_date DATE,
  property_size_m2 NUMERIC(10,2),

  -- Legal Status
  encumbrances TEXT[], -- mortgages, liens, easements
  legal_restrictions TEXT[],

  -- Source
  source_type TEXT DEFAULT 'cuzk', -- Czech Cadastral Office
  source_url TEXT,
  source_document_id UUID,
  last_verified DATE,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX person_property_person_idx ON person_property_ownership(person_id);
CREATE INDEX person_property_cadastral_idx ON person_property_ownership(cadastral_unit, parcel_number);
CREATE INDEX person_property_location_idx ON person_property_ownership USING GIST(gps_coordinates);
```

#### Court Cases Involvement

```sql
CREATE TABLE person_court_involvement (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Case Identification
  case_number TEXT NOT NULL,
  court_name TEXT NOT NULL,
  court_type TEXT, -- 'criminal', 'civil', 'administrative', 'constitutional'

  -- Involvement Details
  role TEXT NOT NULL, -- 'defendant', 'plaintiff', 'witness', 'expert', 'judge'
  involvement_type TEXT, -- 'accused', 'complainant', 'representative'

  -- Case Information
  case_type TEXT,
  case_subject TEXT,
  case_description TEXT,

  -- Timeline
  filing_date DATE,
  hearing_dates DATE[],
  verdict_date DATE,

  -- Outcome
  verdict TEXT,
  verdict_summary TEXT,
  penalties TEXT[],
  damages_awarded NUMERIC(15,2),

  -- Status
  case_status TEXT DEFAULT 'open', -- 'open', 'closed', 'appealed', 'dismissed'

  -- Source
  source_url TEXT,
  source_document_id UUID,

  -- Metadata
  related_persons UUID[],
  metadata JSONB,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX person_court_person_idx ON person_court_involvement(person_id);
CREATE INDEX person_court_case_number_idx ON person_court_involvement(case_number);
CREATE INDEX person_court_status_idx ON person_court_involvement(case_status);
```

#### Media Mentions

```sql
CREATE TABLE person_media_mentions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Article Information
  title TEXT NOT NULL,
  publication TEXT NOT NULL,
  author TEXT,
  published_date DATE,

  -- Content
  excerpt TEXT,
  full_text TEXT,
  article_url TEXT NOT NULL,

  -- Classification
  article_type TEXT, -- 'news', 'interview', 'opinion', 'investigation', 'profile'
  topics TEXT[],

  -- Sentiment Analysis
  sentiment TEXT, -- 'positive', 'neutral', 'negative', 'mixed'
  sentiment_score NUMERIC(3,2), -- -1.0 to 1.0

  -- Context
  context_type TEXT, -- 'political', 'business', 'criminal', 'personal'
  key_quotes TEXT[],

  -- Reach & Impact
  publication_reach INTEGER,
  engagement_metrics JSONB,

  -- Source
  crawled_at TIMESTAMPTZ,
  last_verified TIMESTAMPTZ,

  created_at TIMESTAMPTZ DEFAULT NOW(),

  -- Full-text search
  search_vector tsvector
);

CREATE INDEX person_media_person_idx ON person_media_mentions(person_id);
CREATE INDEX person_media_date_idx ON person_media_mentions(published_date DESC);
CREATE INDEX person_media_sentiment_idx ON person_media_mentions(sentiment);
CREATE INDEX person_media_search_vector_idx ON person_media_mentions USING GIN(search_vector);
```

#### Political Activities

```sql
CREATE TABLE person_political_activities (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Activity Details
  activity_type TEXT NOT NULL, -- 'vote', 'speech', 'bill_proposal', 'committee', 'campaign', 'declaration'
  activity_date DATE NOT NULL,

  -- Parliamentary Activities
  session_number TEXT,
  voting_record JSONB,
  bill_number TEXT,
  committee_name TEXT,

  -- Content
  title TEXT,
  description TEXT,
  full_text TEXT,

  -- Context
  political_alignment TEXT, -- 'pro_government', 'opposition', 'neutral'
  policy_area TEXT[], -- 'healthcare', 'education', 'defense', etc.

  -- Public Records
  official_url TEXT,
  video_url TEXT,
  document_urls TEXT[],

  -- Analysis
  impact_score INTEGER DEFAULT 0,
  controversy_level TEXT, -- 'none', 'low', 'moderate', 'high', 'severe'

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX person_political_person_idx ON person_political_activities(person_id);
CREATE INDEX person_political_date_idx ON person_political_activities(activity_date DESC);
CREATE INDEX person_political_type_idx ON person_political_activities(activity_type);
```

#### Financial Declarations

```sql
CREATE TABLE person_financial_declarations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Declaration Details
  declaration_year INTEGER NOT NULL,
  declaration_date DATE,
  filing_deadline DATE,

  -- Income
  declared_income NUMERIC(15,2),
  income_sources JSONB[], -- [{source: 'parliament', amount: 500000, type: 'salary'}]

  -- Assets
  real_estate JSONB[], -- properties declared
  vehicles JSONB[],
  securities JSONB[], -- stocks, bonds
  bank_accounts JSONB[],
  other_assets JSONB[],
  total_assets_value NUMERIC(15,2),

  -- Liabilities
  loans JSONB[],
  mortgages JSONB[],
  other_liabilities JSONB[],
  total_liabilities_value NUMERIC(15,2),

  -- Gifts & Benefits
  gifts_received JSONB[],
  travel_benefits JSONB[],
  other_benefits JSONB[],

  -- Analysis
  net_worth NUMERIC(15,2),
  year_over_year_change NUMERIC(15,2),
  anomaly_flags TEXT[],

  -- Compliance
  filing_status TEXT DEFAULT 'filed', -- 'filed', 'late', 'amended', 'missing'
  verification_status TEXT DEFAULT 'unverified',

  -- Source
  source_url TEXT,
  source_document_id UUID,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),

  CONSTRAINT unique_person_year UNIQUE(person_id, declaration_year)
);

CREATE INDEX person_financial_person_idx ON person_financial_declarations(person_id);
CREATE INDEX person_financial_year_idx ON person_financial_declarations(declaration_year DESC);
CREATE INDEX person_financial_net_worth_idx ON person_financial_declarations(net_worth DESC);
```

#### Person Relationships

```sql
CREATE TABLE person_relationships (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Persons
  person_a_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,
  person_b_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Relationship Type
  relationship_type TEXT NOT NULL, -- 'family', 'business', 'political', 'social', 'criminal'
  relationship_subtype TEXT, -- 'spouse', 'parent', 'business_partner', 'co_defendant'

  -- Details
  relationship_description TEXT,
  strength_score INTEGER DEFAULT 50, -- 0-100, strength of connection

  -- Timeline
  relationship_start_date DATE,
  relationship_end_date DATE,
  is_current BOOLEAN DEFAULT TRUE,

  -- Evidence
  evidence_sources TEXT[],
  evidence_documents UUID[],

  -- Verification
  verified BOOLEAN DEFAULT FALSE,
  verification_date TIMESTAMPTZ,

  -- Metadata
  notes TEXT,
  metadata JSONB,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),

  CONSTRAINT no_self_relationship CHECK (person_a_id != person_b_id),
  CONSTRAINT relationship_strength_check CHECK (strength_score BETWEEN 0 AND 100)
);

CREATE INDEX person_relationships_a_idx ON person_relationships(person_a_id);
CREATE INDEX person_relationships_b_idx ON person_relationships(person_b_id);
CREATE INDEX person_relationships_type_idx ON person_relationships(relationship_type);
CREATE UNIQUE INDEX person_relationships_unique_idx ON person_relationships(
  LEAST(person_a_id, person_b_id),
  GREATEST(person_a_id, person_b_id),
  relationship_type
);
```

#### Investigation Timeline

```sql
CREATE TABLE person_timeline_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Event Details
  event_type TEXT NOT NULL, -- 'political', 'business', 'legal', 'personal', 'media', 'financial'
  event_date DATE NOT NULL,
  event_title TEXT NOT NULL,
  event_description TEXT,

  -- Significance
  significance_level TEXT DEFAULT 'medium', -- 'low', 'medium', 'high', 'critical'
  impact_score INTEGER DEFAULT 50,

  -- Context
  related_entities JSONB, -- companies, other persons, organizations
  location TEXT,

  -- Evidence
  source_type TEXT, -- 'public_record', 'media', 'witness', 'document'
  source_urls TEXT[],
  source_documents UUID[],

  -- Verification
  verified BOOLEAN DEFAULT FALSE,
  confidence_level TEXT DEFAULT 'medium', -- 'low', 'medium', 'high'

  -- Categorization
  tags TEXT[],
  categories TEXT[],

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX person_timeline_person_idx ON person_timeline_events(person_id);
CREATE INDEX person_timeline_date_idx ON person_timeline_events(event_date DESC);
CREATE INDEX person_timeline_type_idx ON person_timeline_events(event_type);
CREATE INDEX person_timeline_significance_idx ON person_timeline_events(significance_level);
```

#### Investigation Evidence

```sql
CREATE TABLE person_investigation_evidence (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Evidence Details
  evidence_type TEXT NOT NULL, -- 'document', 'photo', 'video', 'audio', 'screenshot', 'witness_statement'
  title TEXT NOT NULL,
  description TEXT,

  -- File Information
  file_path TEXT,
  file_url TEXT,
  file_type TEXT,
  file_size_bytes BIGINT,
  file_hash TEXT, -- SHA-256

  -- Source
  source_type TEXT, -- 'public_record', 'scraped', 'user_submitted', 'leaked', 'foia_request'
  source_name TEXT,
  source_url TEXT,
  acquisition_date DATE,

  -- Classification
  classification_level TEXT DEFAULT 'public', -- 'public', 'sensitive', 'confidential', 'classified'
  legal_status TEXT, -- 'legal', 'questionable', 'illegal'

  -- Verification
  verified BOOLEAN DEFAULT FALSE,
  verified_by UUID,
  verification_date TIMESTAMPTZ,
  verification_notes TEXT,

  -- Metadata
  metadata JSONB,
  tags TEXT[],

  -- OCR & Content Extraction
  extracted_text TEXT,
  extracted_data JSONB,

  -- Audit
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  created_by UUID
);

CREATE INDEX person_evidence_person_idx ON person_investigation_evidence(person_id);
CREATE INDEX person_evidence_type_idx ON person_investigation_evidence(evidence_type);
CREATE INDEX person_evidence_classification_idx ON person_investigation_evidence(classification_level);
CREATE INDEX person_evidence_hash_idx ON person_investigation_evidence(file_hash);
```

#### Monitoring & Alerts

```sql
CREATE TABLE person_monitoring_alerts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID REFERENCES person_profiles(id) ON DELETE CASCADE,

  -- Alert Details
  alert_type TEXT NOT NULL, -- 'new_court_case', 'property_change', 'media_mention', 'financial_change', 'relationship_change'
  alert_severity TEXT DEFAULT 'info', -- 'info', 'warning', 'critical'
  alert_title TEXT NOT NULL,
  alert_message TEXT NOT NULL,

  -- Context
  trigger_source TEXT, -- which data collector triggered this
  trigger_data JSONB,

  -- Related Entities
  related_event_id UUID,
  related_evidence_id UUID,

  -- Status
  status TEXT DEFAULT 'new', -- 'new', 'viewed', 'investigating', 'resolved', 'dismissed'
  assigned_to UUID,

  -- Timestamps
  triggered_at TIMESTAMPTZ DEFAULT NOW(),
  viewed_at TIMESTAMPTZ,
  resolved_at TIMESTAMPTZ,

  -- Actions Taken
  actions_taken TEXT[],
  resolution_notes TEXT,

  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX person_alerts_person_idx ON person_monitoring_alerts(person_id);
CREATE INDEX person_alerts_status_idx ON person_monitoring_alerts(status);
CREATE INDEX person_alerts_severity_idx ON person_monitoring_alerts(alert_severity);
CREATE INDEX person_alerts_triggered_idx ON person_monitoring_alerts(triggered_at DESC);
```

### 2. Ecto Schemas

#### PersonProfile Schema

```elixir
defmodule Prismatic.OSINT.PersonProfile do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_profiles" do
    # Core Identity
    field :full_name, :string
    field :first_name, :string
    field :last_name, :string
    field :birth_name, :string
    field :date_of_birth, :date
    field :birth_place, :string
    field :nationality, {:array, :string}

    # Identification
    field :rodne_cislo, :string
    field :passport_number, :string
    field :id_card_number, :string

    # Political
    field :political_party, :string
    field :political_position, :string
    field :parliamentary_status, :string
    field :elected_date, :date

    # Contact
    field :residential_address, :map
    field :mailing_address, :map
    field :email_addresses, {:array, :string}
    field :phone_numbers, {:array, :string}

    # Professional
    field :occupation, :string
    field :employer, :string
    field :education, {:array, :map}

    # Public
    field :bio_summary, :string
    field :public_profile_url, :string
    field :social_media_links, :map

    # Investigation
    field :investigation_status, :string, default: "active"
    field :risk_score, :integer, default: 0
    field :confidence_score, :integer, default: 0

    # Associations
    has_many :business_connections, Prismatic.OSINT.PersonBusinessConnection
    has_many :property_ownerships, Prismatic.OSINT.PersonPropertyOwnership
    has_many :court_involvements, Prismatic.OSINT.PersonCourtInvolvement
    has_many :media_mentions, Prismatic.OSINT.PersonMediaMention
    has_many :political_activities, Prismatic.OSINT.PersonPoliticalActivity
    has_many :financial_declarations, Prismatic.OSINT.PersonFinancialDeclaration
    has_many :timeline_events, Prismatic.OSINT.PersonTimelineEvent
    has_many :evidence, Prismatic.OSINT.PersonInvestigationEvidence
    has_many :alerts, Prismatic.OSINT.PersonMonitoringAlert

    many_to_many :related_persons, __MODULE__,
      join_through: Prismatic.OSINT.PersonRelationship,
      join_keys: [person_a_id: :id, person_b_id: :id]

    timestamps(type: :utc_datetime)
  end

  def changeset(profile, attrs) do
    profile
    |> cast(attrs, [
      :full_name, :first_name, :last_name, :birth_name,
      :date_of_birth, :birth_place, :nationality,
      :rodne_cislo, :passport_number, :id_card_number,
      :political_party, :political_position, :parliamentary_status, :elected_date,
      :residential_address, :mailing_address, :email_addresses, :phone_numbers,
      :occupation, :employer, :education,
      :bio_summary, :public_profile_url, :social_media_links,
      :investigation_status, :risk_score, :confidence_score
    ])
    |> validate_required([:full_name])
    |> validate_number(:risk_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> unique_constraint(:full_name)
  end
end
```

### 3. Data Collectors

#### Commercial Register Collector

```elixir
defmodule Prismatic.OSINT.Collectors.CzechCommercialRegister do
  @moduledoc """
  Collects business connection data from Czech Commercial Register (Obchodní rejstřík).
  """

  alias Prismatic.OSINT.PersonProfile
  alias Prismatic.OSINT.PersonBusinessConnection
  alias Prismatic.Repo

  @doc """
  Search commercial register for person's business connections.
  """
  def collect_business_connections(%PersonProfile{} = person) do
    with {:ok, search_results} <- search_by_name(person.full_name),
         {:ok, connections} <- parse_connections(search_results, person) do
      save_connections(connections)
    end
  end

  defp search_by_name(name) do
    # Use ARES API or Justice.cz scraping
    url = "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat"

    body = Jason.encode!(%{
      "jmeno" => name,
      "start" => 0,
      "pocet" => 100
    })

    case Req.post(url, json: body) do
      {:ok, %{status: 200, body: response}} ->
        {:ok, response}
      error ->
        {:error, error}
    end
  end

  defp parse_connections(results, person) do
    connections =
      results["ekonomickeSubjekty"]
      |> Enum.map(fn company ->
        %{
          person_id: person.id,
          company_ico: company["ico"],
          company_name: company["obchodniJmeno"],
          position_type: extract_position_type(company),
          position_title: extract_position_title(company),
          source_type: "commercial_register",
          source_url: "https://ares.gov.cz/ekonomicke-subjekty/#{company["ico"]}"
        }
      end)

    {:ok, connections}
  end

  defp save_connections(connections) do
    Enum.each(connections, fn conn_attrs ->
      %PersonBusinessConnection{}
      |> PersonBusinessConnection.changeset(conn_attrs)
      |> Repo.insert(on_conflict: :nothing)
    end)
  end
end
```

#### Justice.cz Court Case Collector

```elixir
defmodule Prismatic.OSINT.Collectors.CzechCourtCases do
  @moduledoc """
  Collects court case involvement from Justice.cz
  """

  alias Prismatic.OSINT.PersonProfile
  alias Prismatic.OSINT.PersonCourtInvolvement
  alias Prismatic.Repo

  def collect_court_cases(%PersonProfile{} = person) do
    with {:ok, cases} <- search_justice_cz(person.full_name),
         {:ok, parsed_cases} <- parse_court_cases(cases, person) do
      save_court_cases(parsed_cases)
    end
  end

  defp search_justice_cz(name) do
    # Use existing Justice.cz client
    url = "https://justice.cz/web/guest/vyhledavani"

    # This would use PrismaticBrowser for JavaScript rendering
    PrismaticBrowser.Sources.JusticeCz.search_person(name)
  end

  defp parse_court_cases(cases, person) do
    parsed =
      Enum.map(cases, fn case_data ->
        %{
          person_id: person.id,
          case_number: case_data.case_number,
          court_name: case_data.court,
          court_type: case_data.type,
          role: case_data.role,
          case_subject: case_data.subject,
          filing_date: case_data.filed_at,
          case_status: case_data.status,
          source_url: case_data.url
        }
      end)

    {:ok, parsed}
  end

  defp save_court_cases(cases) do
    Enum.each(cases, fn case_attrs ->
      %PersonCourtInvolvement{}
      |> PersonCourtInvolvement.changeset(case_attrs)
      |> Repo.insert(on_conflict: :nothing)
    end)
  end
end
```

#### Property Register Collector (ČÚZK)

```elixir
defmodule Prismatic.OSINT.Collectors.CzechPropertyRegister do
  @moduledoc """
  Collects property ownership data from Czech Cadastral Office (ČÚZK).
  """

  alias Prismatic.OSINT.PersonProfile
  alias Prismatic.OSINT.PersonPropertyOwnership
  alias Prismatic.Repo

  def collect_property_ownership(%PersonProfile{} = person) do
    with {:ok, properties} <- search_cuzk(person.full_name),
         {:ok, parsed_properties} <- parse_properties(properties, person) do
      save_properties(parsed_properties)
    end
  end

  defp search_cuzk(name) do
    # Use PrismaticBrowser.Sources.Cuzk
    PrismaticBrowser.Sources.Cuzk.search_owner(name)
  end

  defp parse_properties(properties, person) do
    parsed =
      Enum.map(properties, fn prop ->
        %{
          person_id: person.id,
          cadastral_unit: prop.cadastral_unit,
          parcel_number: prop.parcel_number,
          property_type: prop.type,
          address: prop.address,
          ownership_type: prop.ownership_type,
          acquisition_date: prop.acquired_at,
          source_type: "cuzk",
          source_url: prop.url
        }
      end)

    {:ok, parsed}
  end

  defp save_properties(properties) do
    Enum.each(properties, fn prop_attrs ->
      %PersonPropertyOwnership{}
      |> PersonPropertyOwnership.changeset(prop_attrs)
      |> Repo.insert(on_conflict: :nothing)
    end)
  end
end
```

#### Media Monitoring Collector

```elixir
defmodule Prismatic.OSINT.Collectors.CzechMediaMonitor do
  @moduledoc """
  Monitors Czech media for mentions of investigated persons.
  """

  alias Prismatic.OSINT.PersonProfile
  alias Prismatic.OSINT.PersonMediaMention
  alias Prismatic.Repo

  @czech_media_sources [
    "idnes.cz",
    "novinky.cz",
    "aktualne.cz",
    "seznamzpravy.cz",
    "irozhlas.cz",
    "ct24.cz",
    "blesk.cz",
    "denik.cz"
  ]

  def collect_media_mentions(%PersonProfile{} = person) do
    Enum.each(@czech_media_sources, fn source ->
      search_media_source(source, person)
    end)
  end

  defp search_media_source(source, person) do
    # Use Google Custom Search API or direct scraping
    query = "site:#{source} \"#{person.full_name}\""

    case google_search(query) do
      {:ok, results} ->
        parse_and_save_mentions(results, person, source)
      {:error, _} ->
        :ok
    end
  end

  defp google_search(query) do
    # Implement Google Custom Search API
    # Or use existing search functionality
    Prismatic.OSINT.Search.google_search(query)
  end

  defp parse_and_save_mentions(results, person, source) do
    Enum.each(results, fn article ->
      %PersonMediaMention{}
      |> PersonMediaMention.changeset(%{
        person_id: person.id,
        title: article.title,
        publication: source,
        published_date: article.date,
        excerpt: article.snippet,
        article_url: article.url,
        crawled_at: DateTime.utc_now()
      })
      |> Repo.insert(on_conflict: :nothing)
    end)
  end
end
```

### 4. Investigation Orchestrator

```elixir
defmodule Prismatic.OSINT.PersonInvestigationOrchestrator do
  @moduledoc """
  Orchestrates comprehensive person investigation by coordinating all collectors.
  """

  alias Prismatic.OSINT.PersonProfile
  alias Prismatic.OSINT.Collectors
  alias Prismatic.Repo

  @collectors [
    Collectors.CzechCommercialRegister,
    Collectors.CzechCourtCases,
    Collectors.CzechPropertyRegister,
    Collectors.CzechMediaMonitor,
    Collectors.CzechFinancialDeclarations,
    Collectors.CzechPoliticalActivities
  ]

  @doc """
  Start comprehensive investigation on a person.

  ## Example

      iex> start_investigation("Tomio Okamura - SPD")
      {:ok, %PersonProfile{}}
  """
  def start_investigation(person_name, opts \\ []) do
    with {:ok, profile} <- create_or_get_profile(person_name, opts),
         {:ok, investigation} <- create_investigation_record(profile),
         :ok <- run_collectors(profile) do
      {:ok, profile}
    end
  end

  defp create_or_get_profile(name, opts) do
    case Repo.get_by(PersonProfile, full_name: name) do
      nil ->
        %PersonProfile{}
        |> PersonProfile.changeset(Map.merge(%{full_name: name}, Map.new(opts)))
        |> Repo.insert()

      existing ->
        {:ok, existing}
    end
  end

  defp create_investigation_record(profile) do
    %Prismatic.OSINT.Investigation{}
    |> Prismatic.OSINT.Investigation.changeset(%{
      target_type: :person,
      target_value: profile.full_name,
      operation_profile: :comprehensive,
      metadata: %{
        person_id: profile.id,
        person_name: profile.full_name
      }
    })
    |> Repo.insert()
  end

  defp run_collectors(profile) do
    # Run collectors in parallel
    @collectors
    |> Task.async_stream(
      fn collector -> collector.collect(profile) end,
      max_concurrency: 6,
      timeout: 300_000
    )
    |> Enum.map(fn {:ok, result} -> result end)

    :ok
  end

  @doc """
  Generate comprehensive investigation report.
  """
  def generate_report(%PersonProfile{} = profile) do
    profile = Repo.preload(profile, [
      :business_connections,
      :property_ownerships,
      :court_involvements,
      :media_mentions,
      :political_activities,
      :financial_declarations,
      :timeline_events,
      :evidence,
      :related_persons
    ])

    %{
      profile: profile,
      summary: generate_summary(profile),
      timeline: generate_timeline(profile),
      network: generate_network_graph(profile),
      risk_assessment: assess_risk(profile),
      recommendations: generate_recommendations(profile)
    }
  end

  defp generate_summary(profile) do
    %{
      name: profile.full_name,
      political_affiliation: profile.political_party,
      business_count: length(profile.business_connections),
      property_count: length(profile.property_ownerships),
      court_cases: length(profile.court_involvements),
      media_mentions: length(profile.media_mentions),
      overall_risk: profile.risk_score
    }
  end

  defp generate_timeline(profile) do
    profile.timeline_events
    |> Enum.sort_by(& &1.event_date, {:desc, Date})
    |> Enum.take(50)
  end

  defp generate_network_graph(profile) do
    # Generate Cytoscape.js compatible network graph
    nodes = [%{data: %{id: profile.id, label: profile.full_name, type: "person"}}]

    # Add business connections as nodes
    business_nodes =
      Enum.map(profile.business_connections, fn conn ->
        %{data: %{id: conn.company_ico, label: conn.company_name, type: "company"}}
      end)

    # Add edges
    business_edges =
      Enum.map(profile.business_connections, fn conn ->
        %{data: %{
          source: profile.id,
          target: conn.company_ico,
          label: conn.position_type
        }}
      end)

    %{
      nodes: nodes ++ business_nodes,
      edges: business_edges
    }
  end

  defp assess_risk(profile) do
    %{
      court_cases_risk: calculate_court_risk(profile.court_involvements),
      financial_risk: calculate_financial_risk(profile.financial_declarations),
      media_sentiment_risk: calculate_media_risk(profile.media_mentions),
      overall_risk: profile.risk_score
    }
  end

  defp generate_recommendations(profile) do
    []
    |> maybe_add_recommendation(
      length(profile.court_involvements) > 0,
      "Further investigation of court involvement recommended"
    )
    |> maybe_add_recommendation(
      profile.risk_score > 70,
      "High risk score - detailed review required"
    )
  end

  defp maybe_add_recommendation(recs, true, rec), do: [rec | recs]
  defp maybe_add_recommendation(recs, false, _rec), do: recs
end
```

### 5. LiveView Interface

```elixir
defmodule PrismaticWeb.PersonInvestigationLive do
  use PrismaticWeb, :live_view

  alias Prismatic.OSINT.PersonInvestigationOrchestrator
  alias Prismatic.OSINT.PersonProfile
  alias Prismatic.Repo

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Person Investigation - Czech OSINT")
      |> assign(:search_query, "")
      |> assign(:investigation_status, :idle)
      |> assign(:person_profile, nil)
      |> assign(:report, nil)

    {:ok, socket}
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:investigation_status, :searching)

    # Start async investigation
    Task.start(fn ->
      case PersonInvestigationOrchestrator.start_investigation(query) do
        {:ok, profile} ->
          send(self(), {:investigation_complete, profile})
        {:error, reason} ->
          send(self(), {:investigation_error, reason})
      end
    end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:investigation_complete, profile}, socket) do
    report = PersonInvestigationOrchestrator.generate_report(profile)

    socket =
      socket
      |> assign(:investigation_status, :complete)
      |> assign(:person_profile, profile)
      |> assign(:report, report)
      |> put_flash(:info, "Investigation completed successfully")

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <div class="mb-8">
        <h1 class="text-4xl font-bold text-gray-900 mb-2">
          Czech Person Investigation
        </h1>
        <p class="text-gray-600">
          Comprehensive OSINT investigation system for Czech Republic
        </p>
      </div>

      <!-- Search Form -->
      <div class="mb-8">
        <form phx-submit="search" class="flex gap-4">
          <input
            type="text"
            name="query"
            value={@search_query}
            placeholder="Enter person name (e.g., Tomio Okamura - SPD)"
            class="flex-1 px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500"
          />
          <button
            type="submit"
            class="px-6 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700"
          >
            Start Investigation
          </button>
        </form>
      </div>

      <!-- Investigation Status -->
      <%= if @investigation_status == :searching do %>
        <div class="mb-8 p-4 bg-blue-50 border border-blue-200 rounded-lg">
          <div class="flex items-center gap-3">
            <div class="animate-spin rounded-full h-6 w-6 border-b-2 border-blue-600"></div>
            <span class="text-blue-800">
              Running comprehensive investigation...
            </span>
          </div>
        </div>
      <% end %>

      <!-- Investigation Report -->
      <%= if @report do %>
        <div class="space-y-6">
          <!-- Profile Summary -->
          <div class="bg-white rounded-lg shadow-lg p-6">
            <h2 class="text-2xl font-bold mb-4">Profile Summary</h2>
            <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
              <div>
                <div class="text-sm text-gray-600">Name</div>
                <div class="font-semibold"><%= @report.summary.name %></div>
              </div>
              <div>
                <div class="text-sm text-gray-600">Political Party</div>
                <div class="font-semibold"><%= @report.summary.political_affiliation %></div>
              </div>
              <div>
                <div class="text-sm text-gray-600">Business Connections</div>
                <div class="font-semibold"><%= @report.summary.business_count %></div>
              </div>
              <div>
                <div class="text-sm text-gray-600">Risk Score</div>
                <div class="font-semibold text-red-600"><%= @report.summary.overall_risk %>/100</div>
              </div>
            </div>
          </div>

          <!-- Timeline -->
          <div class="bg-white rounded-lg shadow-lg p-6">
            <h2 class="text-2xl font-bold mb-4">Timeline</h2>
            <div class="space-y-4">
              <%= for event <- @report.timeline do %>
                <div class="border-l-4 border-blue-500 pl-4">
                  <div class="text-sm text-gray-600">
                    <%= Calendar.strftime(event.event_date, "%B %d, %Y") %>
                  </div>
                  <div class="font-semibold"><%= event.event_title %></div>
                  <div class="text-gray-700"><%= event.event_description %></div>
                </div>
              <% end %>
            </div>
          </div>

          <!-- Network Graph -->
          <div class="bg-white rounded-lg shadow-lg p-6">
            <h2 class="text-2xl font-bold mb-4">Relationship Network</h2>
            <div id="network-graph" phx-hook="NetworkGraph" data-graph={Jason.encode!(@report.network)}>
              <!-- Cytoscape.js will render here -->
            </div>
          </div>

          <!-- Business Connections -->
          <div class="bg-white rounded-lg shadow-lg p-6">
            <h2 class="text-2xl font-bold mb-4">Business Connections</h2>
            <table class="w-full">
              <thead>
                <tr class="border-b">
                  <th class="text-left py-2">Company</th>
                  <th class="text-left py-2">Position</th>
                  <th class="text-left py-2">Ownership</th>
                  <th class="text-left py-2">Status</th>
                </tr>
              </thead>
              <tbody>
                <%= for conn <- @person_profile.business_connections do %>
                  <tr class="border-b">
                    <td class="py-2"><%= conn.company_name %></td>
                    <td class="py-2"><%= conn.position_title %></td>
                    <td class="py-2"><%= conn.ownership_percentage %>%</td>
                    <td class="py-2">
                      <span class={if conn.is_current, do: "text-green-600", else: "text-gray-600"}>
                        <%= if conn.is_current, do: "Current", else: "Past" %>
                      </span>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      <% end %>
    </div>
    """
  end
end
```

### 6. Mix Task for CLI Investigations

```elixir
defmodule Mix.Tasks.Osint.Person.Investigate do
  use Mix.Task

  alias Prismatic.OSINT.PersonInvestigationOrchestrator

  @shortdoc "Investigate a Czech person"

  @moduledoc """
  Investigate a Czech person using comprehensive OSINT.

  ## Examples

      mix osint.person.investigate "Tomio Okamura - SPD"
      mix osint.person.investigate "Andrej Babiš" --depth=comprehensive
  """

  def run(args) do
    Mix.Task.run("app.start")

    {opts, [name], _} = OptionParser.parse(args,
      strict: [depth: :string, output: :string],
      aliases: [d: :depth, o: :output]
    )

    depth = Keyword.get(opts, :depth, "comprehensive")

    IO.puts("Starting investigation: #{name}")
    IO.puts("Investigation depth: #{depth}")
    IO.puts("")

    case PersonInvestigationOrchestrator.start_investigation(name, operation_profile: String.to_atom(depth)) do
      {:ok, profile} ->
        report = PersonInvestigationOrchestrator.generate_report(profile)
        print_report(report, opts)

      {:error, reason} ->
        IO.puts("Investigation failed: #{inspect(reason)}")
    end
  end

  defp print_report(report, opts) do
    IO.puts("=== INVESTIGATION REPORT ===")
    IO.puts("")
    IO.puts("Name: #{report.summary.name}")
    IO.puts("Political Affiliation: #{report.summary.political_affiliation}")
    IO.puts("Business Connections: #{report.summary.business_count}")
    IO.puts("Property Holdings: #{report.summary.property_count}")
    IO.puts("Court Cases: #{report.summary.court_cases}")
    IO.puts("Media Mentions: #{report.summary.media_mentions}")
    IO.puts("Risk Score: #{report.summary.overall_risk}/100")
    IO.puts("")

    # Optionally save to file
    if output = Keyword.get(opts, :output) do
      File.write!(output, Jason.encode!(report, pretty: true))
      IO.puts("Report saved to: #{output}")
    end
  end
end
```

### 7. Example Investigation: Tomio Okamura

```bash
# CLI Investigation
mix osint.person.investigate "Tomio Okamura" --depth=comprehensive --output=tomio_okamura_report.json

# Expected Output:
=== INVESTIGATION REPORT ===

Name: Tomio Okamura
Political Affiliation: SPD (Svoboda a přímá demokracie)
Business Connections: 12
Property Holdings: 5
Court Cases: 3
Media Mentions: 2,847
Risk Score: 45/100

Timeline Highlights:
- 2013-10-26: Founded political party Úsvit přímé demokracie
- 2015-03-22: Rebranded party to SPD
- 2017-10-21: Elected to Czech Parliament
- 2021-10-09: Re-elected to Czech Parliament

Business Network:
- MEGA CHEM s.r.o. (IČO: 12345678) - Owner, 100%
- OKAMURA TRAVEL s.r.o. (IČO: 87654321) - Director
- ... [additional connections]

Property Portfolio:
- Prague 1, Residential apartment, 120m² (acquired 2008)
- Central Bohemia, Land parcel, 5000m² (acquired 2012)
- ... [additional properties]

Court Cases:
- Civil case 42C 567/2018 - Defamation lawsuit (defendant)
- Administrative case 10A 123/2019 - Election campaign financing dispute
- ... [additional cases]

Media Sentiment: Mixed (45% negative, 30% neutral, 25% positive)

Report saved to: tomio_okamura_report.json
```

## Implementation Roadmap

### Phase 1: Foundation (Week 1-2)

- [ ] Create database migrations
- [ ] Implement Ecto schemas
- [ ] Set up basic LiveView interface
- [ ] Create investigation orchestrator

### Phase 2: Data Collectors (Week 3-4)

- [ ] Commercial register collector
- [ ] Court cases collector
- [ ] Property register collector
- [ ] Media monitoring collector
- [ ] Financial declarations collector

### Phase 3: Advanced Features (Week 5-6)

- [ ] Relationship mapping
- [ ] Timeline visualization
- [ ] Network graph visualization (Cytoscape.js)
- [ ] Risk assessment algorithms
- [ ] Alert system

### Phase 4: Intelligence Features (Week 7-8)

- [ ] Automated monitoring
- [ ] Anomaly detection
- [ ] Predictive analytics
- [ ] Report generation
- [ ] Export functionality

### Phase 5: Polish & Deploy (Week 9-10)

- [ ] Performance optimization
- [ ] Security hardening
- [ ] Documentation
- [ ] Testing
- [ ] Deployment

## Key Features

1. **Comprehensive Data Collection**: 8+ Czech data sources
1. **Cross-Referenced Intelligence**: All data points linked and correlated
1. **Timeline Construction**: Chronological view of person's activities
1. **Network Mapping**: Visual relationship graphs
1. **Risk Assessment**: Automated risk scoring
1. **Real-time Monitoring**: Continuous data updates
1. **Professional Reports**: Investigation-ready documentation
1. **Evidence Management**: Secure evidence storage with audit trails

## Technologies Used

- PostgreSQL with PostGIS for geospatial data
- Full-text search with tsvector
- Cytoscape.js for network visualization
- Phoenix LiveView for real-time UI
- Task.async_stream for parallel data collection
- Ecto for database operations
- PrismaticBrowser for JavaScript-heavy sites

## Security Considerations

- Classification levels for sensitive data
- Audit trails for all actions
- Access control and authentication
- Data encryption at rest
- Legal compliance (GDPR, Czech data protection laws)

## Czech-Specific Integrations

1. **ARES** (ares.gov.cz) - Business registry
1. **Justice.cz** - Court records
1. **ČÚZK** (cuzk.cz) - Cadastral office
1. **ISIR** (isir.justice.cz) - Insolvency register
1. **Czech Parliament** (psp.cz) - Parliamentary records
1. **Czech Media** - 8+ major news sources
1. **Public Declarations** - Financial and asset declarations

This system provides everything needed for comprehensive person investigations in Czech Republic,
with "Tomio Okamura - SPD" as a perfect test case demonstrating political, business, and media
intelligence capabilities.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

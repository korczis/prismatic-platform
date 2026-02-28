defmodule PrismaticOsintEuInstitutions do
  @moduledoc """
  EU Institutions OSINT Intelligence Domain.

  Provides unified access to 13 European Union institutional intelligence sources
  with comprehensive cross-source correlation, entity resolution, and risk assessment.

  ## Quick Start

      alias PrismaticOsintEuInstitutions, as: EUOSINT

      # Get organization profile
      {:ok, profile} = EUOSINT.get_organization_profile(vat_number: "EU123456789")

      # Search policy proposals
      {:ok, proposals} = EUOSINT.search_policies(%{topic: "AI regulation"})

      # Calculate regulatory risk
      {:ok, risk} = EUOSINT.calculate_risk("EU123456789")

      # Get procurement activity
      {:ok, contracts} = EUOSINT.get_procurement_activity("EU123456789")

  ## Institutional Sources (13)

  ### Phase 1 - Core Sources
  - **European Commission** - Policy proposals, press releases
  - **EUR-Lex** - Legal acts, case law (CELEX database)
  - **European Parliament** - MEP voting records, debates
  - **TED** - EU procurement (Tenders Electronic Daily)
  - **Eurostat** - Statistical data, economic indicators

  ### Phase 2 - Judicial & Oversight
  - **European Court of Justice** - Case law, judgments
  - **Court of Auditors** - Audit reports, financial oversight
  - **European Ombudsman** - Complaints, investigations
  - **EDPS** - Data protection decisions (EU Data Protection Supervisor)

  ### Phase 3 - Specialized
  - **Transparency Register** - Lobbying activities
  - **EU Agencies** - EMA, EFSA, EEA regulatory decisions
  - **ECB** - Monetary policy, financial supervision (European Central Bank)
  - **EEAS** - Diplomatic intelligence (European External Action Service)

  ## Domain Layer (7 modules)

  - **Domain** - Main API, unified access
  - **MultilingualSearch** - 24 EU languages support
  - **PolicyTracker** - Legislative lifecycle tracking
  - **VotingAnalyzer** - MEP voting pattern analysis
  - **ProcurementMatcher** - Contract intelligence
  - **ComplianceMonitor** - Regulatory compliance tracking
  - **RiskAssessor** - Comprehensive risk assessment

  ## Architecture

  ```
  prismatic_osint_eu_institutions/
  ├── adapters/eu/          # 13 institutional source adapters
  │   ├── commission.ex     # European Commission API
  │   ├── eur_lex.ex        # EUR-Lex legal database
  │   ├── parliament.ex     # European Parliament API
  │   ├── ted.ex            # TED procurement
  │   ├── eurostat.ex       # Eurostat statistics
  │   ├── ecj.ex            # Court of Justice
  │   ├── court_of_auditors.ex
  │   ├── ombudsman.ex
  │   ├── edps.ex
  │   ├── transparency_register.ex
  │   ├── agencies.ex
  │   ├── ecb.ex
  │   └── eeas.ex
  ├── domain/               # 7 domain layer modules
  │   ├── multilingual_search.ex
  │   ├── policy_tracker.ex
  │   ├── voting_analyzer.ex
  │   ├── procurement_matcher.ex
  │   ├── compliance_monitor.ex
  │   └── risk_assessor.ex
  └── infrastructure/       # Language detection, document processing
  ```

  ## Features

  - **Multi-Source Intelligence** - Aggregate data from 13 EU institutions
  - **Multilingual Support** - Search across 24 official EU languages
  - **ETS Caching** - High-performance caching (1-24h TTL)
  - **Circuit Breakers** - Fault tolerance for API failures
  - **Rate Limiting** - Automatic rate limit management
  - **Risk Assessment** - Quantitative EU regulatory risk scoring
  - **Policy Tracking** - Monitor legislative proposals through EC, Parliament, Council
  - **Procurement Intelligence** - Analyze contract awards and tender opportunities
  - **Case Law Search** - Access ECJ judgments and opinions
  - **Compliance Monitoring** - Track regulatory obligations and deadlines

  ## NO MERCY, NO DOUBTS Compliance

  - Complete source verification for all EU institutional data
  - Multilingual accuracy requirements across 24 languages
  - Zero tolerance for incomplete compliance assessments
  - Trinity Gate validation for all cross-source correlations
  - Mandatory evidence traceability for all intelligence findings

  ## Examples

  ### Organization Due Diligence

      # Comprehensive EU profile
      {:ok, profile} = PrismaticOsintEuInstitutions.get_organization_profile(
        vat_number: "EU123456789"
      )

      # Check risk level
      case profile.risk_assessment.level do
        :clean -> "No EU regulatory issues"
        :minor -> "Minor administrative concerns"
        :moderate -> "Review EU compliance history"
        :significant -> "Regulatory red flags present"
        :critical -> "Serious EU violations on record"
      end

  ### Policy Intelligence

      # Track AI regulation proposal
      {:ok, proposals} = PrismaticOsintEuInstitutions.search_policies(%{
        topic: "artificial intelligence",
        status: :proposed,
        date_from: ~D[2024-01-01]
      })

      # Monitor proposal through legislative process
      {:ok, timeline} = PrismaticOsintEuInstitutions.track_proposal("COM(2025)123")

  ### Procurement Analysis

      # Get organization's EU contracts
      {:ok, contracts} = PrismaticOsintEuInstitutions.get_procurement_activity(
        "EU123456789",
        years: 5
      )

      # Find matching tenders
      {:ok, opportunities} = PrismaticOsintEuInstitutions.match_tenders(
        "EU123456789",
        cpv_codes: ["72000000", "48000000"],
        min_value: 100_000
      )

  ### MEP Analysis

      # Get MEP profile with voting record
      {:ok, mep} = PrismaticOsintEuInstitutions.get_mep_profile(mep_id: 12345)

      # Analyze voting patterns
      {:ok, analysis} = PrismaticOsintEuInstitutions.analyze_voting_patterns(
        mep_id: 12345,
        topics: ["environment", "digital policy"]
      )

  ## Installation

      # In mix.exs
      {:prismatic_osint_eu_institutions, in_umbrella: true}

  ## Configuration

      # Rate limits configured per source (handled automatically)
      # Cache TTLs optimized per data type:
      # - Legal documents (EUR-Lex): 24 hours (immutable)
      # - MEP data (Parliament): 12 hours (semi-static)
      # - Commission proposals: 6 hours (semi-dynamic)
      # - Procurement (TED): 1 hour (real-time)
      # - Statistics (Eurostat): 1 hour (frequently updated)

  ## Links

  - [CLAUDE.md](./CLAUDE.md) - Detailed architecture and patterns
  - [README.md](./README.md) - User guide and quick reference
  - [AGENTS.md](./AGENTS.md) - Related AIAD agents
  - [OSINT Core](../prismatic_osint_core/) - Core behaviors and schemas
  """

  alias PrismaticOsintEuInstitutions.Domain

  # Delegate main API calls to Domain module

  @doc "Get comprehensive organization profile across all EU institutions"
  defdelegate get_organization_profile(opts), to: Domain

  @doc "Search all EU sources for organization or person"
  defdelegate search_all(query, opts \\ []), to: Domain

  @doc "Search for EU policy proposals and legislative acts"
  defdelegate search_policies(params), to: Domain

  @doc "Get MEP profile including voting record"
  defdelegate get_mep_profile(opts), to: Domain

  @doc "Calculate EU regulatory risk score for organization"
  defdelegate calculate_risk(vat_number), to: Domain

  @doc "Get procurement activity for organization"
  defdelegate get_procurement_activity(vat_number, opts \\ []), to: Domain

  @doc "Check health of all EU institutional sources"
  defdelegate health_check(), to: Domain

  @doc "Get rate limit status for all sources"
  defdelegate rate_limit_status(), to: Domain

  # Domain layer module shortcuts

  @doc "Track policy proposal through legislative process"
  defdelegate track_proposal(celex_or_com_number), to: Domain.PolicyTracker

  @doc "Analyze MEP voting patterns"
  defdelegate analyze_voting_patterns(opts), to: Domain.VotingAnalyzer

  @doc "Match organization to relevant EU tenders"
  defdelegate match_tenders(vat_number, opts \\ []), to: Domain.ProcurementMatcher

  @doc "Check EU regulatory compliance status"
  defdelegate check_compliance(vat_number, opts \\ []), to: Domain.ComplianceMonitor

  @doc "Perform comprehensive EU risk assessment"
  defdelegate assess_comprehensive_risk(vat_number), to: Domain.RiskAssessor
end

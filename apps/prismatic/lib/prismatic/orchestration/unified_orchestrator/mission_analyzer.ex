defmodule Prismatic.Orchestration.UnifiedOrchestrator.MissionAnalyzer do
  @moduledoc """
  Mission complexity analysis and classification.

  Analyzes mission descriptions to determine:
  - Scope (single-domain, cross-domain, platform-wide)
  - Affected domains
  - Risk level
  - Required capabilities
  - Estimated duration
  - Dependencies
  """

  require Logger

  @type analysis_result :: %{
          scope: :single_domain | :cross_domain | :platform_wide,
          domains: [atom()],
          risk_level: :low | :medium | :high | :critical,
          required_capabilities: [String.t()],
          estimated_duration_hours: float(),
          dependencies: [String.t()],
          complexity_score: float()
        }

  @doc """
  Analyze mission description and return comprehensive analysis.

  ## Examples

      iex> MissionAnalyzer.analyze("Implement OSINT platform")
      {:ok, %{
        scope: :cross_domain,
        domains: [:storage, :web, :osint, :intelligence],
        risk_level: :high,
        ...
      }}
  """
  @spec analyze(String.t()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze(description) do
    Logger.info("🔍 Analyzing mission: #{String.slice(description, 0, 100)}...")

    analysis = %{
      scope: assess_scope(description),
      domains: identify_domains(description),
      risk_level: assess_risk(description),
      required_capabilities: extract_capabilities(description),
      estimated_duration_hours: estimate_duration(description),
      dependencies: map_dependencies(description),
      complexity_score: calculate_complexity(description)
    }

    Logger.info("   Scope: #{analysis.scope}")
    Logger.info("   Domains: #{inspect(analysis.domains)}")
    Logger.info("   Risk: #{analysis.risk_level}")
    Logger.info("   Duration: #{analysis.estimated_duration_hours}h")

    {:ok, analysis}
  end

  ## Private Functions

  defp assess_scope(description) do
    desc_lower = String.downcase(description)

    cond do
      platform_wide?(desc_lower) -> :platform_wide
      cross_domain?(desc_lower) -> :cross_domain
      true -> :single_domain
    end
  end

  defp platform_wide?(description) do
    keywords = [
      "platform-wide",
      "entire platform",
      "system-wide",
      "all domains",
      "complete system",
      "full platform",
      "infrastructure"
    ]

    Enum.any?(keywords, &String.contains?(description, &1))
  end

  defp cross_domain?(description) do
    # Check if multiple domains mentioned
    domain_keywords = [
      "storage",
      "database",
      "web",
      "frontend",
      "backend",
      "analytics",
      "osint",
      "intelligence",
      "api",
      "migration",
      "integration"
    ]

    mentioned_domains = Enum.count(domain_keywords, &String.contains?(description, &1))
    mentioned_domains >= 2
  end

  defp identify_domains(description) do
    desc_lower = String.downcase(description)

    domain_patterns = %{
      storage: ["storage", "database", "persistence", "data layer"],
      web: ["web", "ui", "frontend", "dashboard", "liveview"],
      backend: ["backend", "api", "service", "server"],
      osint: ["osint", "investigation", "intelligence"],
      analytics: ["analytics", "metrics", "reporting", "analysis"],
      search: ["search", "meilisearch", "elasticsearch", "indexing"],
      migration: ["migration", "migrate", "legacy"],
      integration: ["integration", "integrate", "connect"],
      performance: ["performance", "optimization", "speed", "latency"],
      security: ["security", "auth", "authentication", "authorization"]
    }

    domain_patterns
    |> Enum.filter(fn {_domain, keywords} ->
      Enum.any?(keywords, &String.contains?(desc_lower, &1))
    end)
    |> Enum.map(fn {domain, _} -> domain end)
  end

  defp assess_risk(description) do
    desc_lower = String.downcase(description)

    critical_indicators = [
      "critical",
      "production",
      "data loss",
      "security",
      "authentication",
      "payment",
      "financial"
    ]

    high_indicators = [
      "migration",
      "breaking change",
      "architecture",
      "platform-wide",
      "infrastructure"
    ]

    medium_indicators = [
      "refactor",
      "optimize",
      "performance",
      "integration"
    ]

    cond do
      Enum.any?(critical_indicators, &String.contains?(desc_lower, &1)) -> :critical
      Enum.any?(high_indicators, &String.contains?(desc_lower, &1)) -> :high
      Enum.any?(medium_indicators, &String.contains?(desc_lower, &1)) -> :medium
      true -> :low
    end
  end

  defp extract_capabilities(description) do
    desc_lower = String.downcase(description)

    capability_patterns = [
      {"data_processing", ["process", "transform", "etl", "pipeline"]},
      {"real_time", ["real-time", "live", "streaming", "websocket"]},
      {"analytics", ["analytics", "metrics", "reporting", "dashboard"]},
      {"storage", ["store", "persist", "database", "cache"]},
      {"search", ["search", "index", "query", "filter"]},
      {"api", ["api", "rest", "graphql", "endpoint"]},
      {"ui", ["ui", "interface", "frontend", "dashboard"]},
      {"intelligence", ["osint", "investigation", "analysis", "intelligence"]},
      {"integration", ["integrate", "connect", "sync", "bridge"]},
      {"testing", ["test", "qa", "validation", "verification"]}
    ]

    capability_patterns
    |> Enum.filter(fn {_capability, keywords} ->
      Enum.any?(keywords, &String.contains?(desc_lower, &1))
    end)
    |> Enum.map(fn {capability, _} -> capability end)
  end

  defp estimate_duration(description) do
    domains = identify_domains(description)
    scope = assess_scope(description)
    risk = assess_risk(description)

    # Base duration calculation
    base_hours =
      case scope do
        :platform_wide -> 40.0
        :cross_domain -> 20.0
        :single_domain -> 8.0
      end

    # Adjust for number of domains
    domain_multiplier = 1.0 + (length(domains) * 0.2)

    # Adjust for risk
    risk_multiplier =
      case risk do
        :critical -> 1.5
        :high -> 1.3
        :medium -> 1.1
        :low -> 1.0
      end

    base_hours * domain_multiplier * risk_multiplier
  end

  defp map_dependencies(description) do
    desc_lower = String.downcase(description)

    dependency_patterns = [
      {"database_schema", ["schema", "migration", "database"]},
      {"api_contracts", ["api", "endpoint", "interface"]},
      {"authentication", ["auth", "login", "session"]},
      {"storage_layer", ["storage", "persistence"]},
      {"search_infrastructure", ["search", "indexing"]},
      {"ui_components", ["ui", "component", "frontend"]},
      {"testing_framework", ["test", "qa"]}
    ]

    dependency_patterns
    |> Enum.filter(fn {_dep, keywords} ->
      Enum.any?(keywords, &String.contains?(desc_lower, &1))
    end)
    |> Enum.map(fn {dep, _} -> dep end)
  end

  defp calculate_complexity(description) do
    domains = identify_domains(description)
    capabilities = extract_capabilities(description)
    dependencies = map_dependencies(description)
    risk = assess_risk(description)

    # Complexity factors (0-10 scale)
    domain_complexity = length(domains) * 1.5
    capability_complexity = length(capabilities) * 1.0
    dependency_complexity = length(dependencies) * 0.8

    risk_factor =
      case risk do
        :critical -> 3.0
        :high -> 2.0
        :medium -> 1.0
        :low -> 0.5
      end

    domain_complexity + capability_complexity + dependency_complexity + risk_factor
  end
end

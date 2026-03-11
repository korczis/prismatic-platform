defmodule PrismaticWeb.Contexts.AgentExecutionContext do
  @moduledoc """
  Builds structured execution contexts for agent tasks from DD case data.

  Transforms raw investigation metadata into a normalized, validated context
  that agents can consume. The execution context includes:

  - Target identification (subject, type, identifiers)
  - Investigation scope (type, priority, geographic region)
  - Existing intelligence (findings summary, risk profile)
  - Agent-specific parameters (tailored per agent category)
  - Execution constraints (timeouts, confidence thresholds)

  ## Usage

      iex> case_data = %{subject: "TechCorp s.r.o.", subject_type: :organization, ...}
      iex> agent = %{agent_id: "osint-engines-specialist", category: :osint, ...}
      iex> AgentExecutionContext.build(case_data, agent)
      %{
        target: %{name: "TechCorp s.r.o.", type: :organization, ...},
        scope: %{investigation_type: "due_diligence", priority: :normal, ...},
        intelligence: %{finding_count: 12, risk_profile: :medium, ...},
        parameters: %{search_depth: :comprehensive, ...},
        constraints: %{timeout_minutes: 45, min_confidence: 0.7}
      }
  """

  require Logger

  @type subject_type :: :organization | :person | :domain | :email | :unknown
  @type priority :: :low | :normal | :high | :critical
  @type risk_profile :: :low | :medium | :high | :critical | :unknown

  @type target :: %{
          name: String.t(),
          type: subject_type(),
          identifiers: list(String.t()),
          keywords: list(String.t()),
          geographic_scope: atom()
        }

  @type scope :: %{
          investigation_type: String.t(),
          investigation_id: String.t() | nil,
          priority: priority(),
          initiated_at: DateTime.t()
        }

  @type intelligence :: %{
          finding_count: non_neg_integer(),
          categories_covered: list(atom()),
          risk_profile: risk_profile(),
          highest_risk_findings: list(map()),
          gaps: list(atom())
        }

  @type parameters :: %{
          search_depth: :quick | :standard | :comprehensive,
          focus_areas: list(String.t()),
          exclusions: list(String.t())
        }

  @type constraints :: %{
          timeout_minutes: pos_integer(),
          min_confidence: float(),
          max_findings: pos_integer()
        }

  @type execution_context :: %{
          context_id: String.t(),
          agent_id: String.t(),
          agent_category: atom(),
          target: target(),
          scope: scope(),
          intelligence: intelligence(),
          parameters: parameters(),
          constraints: constraints(),
          built_at: DateTime.t()
        }

  @investigation_categories [
    :identity,
    :legal,
    :financial,
    :reputation,
    :technical,
    :relationships,
    :activity
  ]

  @doc """
  Builds a full execution context from case data and agent metadata.

  ## Parameters

  - `case_data` - The DD case data map from the LiveView assigns
  - `agent` - The agent metadata map from AgentDiscovery
  - `opts` - Optional overrides for context parameters

  ## Returns

  A structured execution context map ready for agent consumption.
  """
  @spec build(map(), map(), keyword()) :: execution_context()
  def build(case_data, agent, opts \\ []) do
    %{
      context_id: generate_context_id(),
      agent_id: Map.get(agent, :agent_id) || Map.get(agent, :id) || "unknown",
      agent_category: Map.get(agent, :category, :unknown),
      target: build_target(case_data),
      scope: build_scope(case_data, opts),
      intelligence: build_intelligence(case_data),
      parameters: build_parameters(case_data, agent, opts),
      constraints: build_constraints(agent, opts),
      built_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  @doc """
  Builds a lightweight context for quick agent execution (skip intelligence analysis).
  """
  @spec build_quick(map(), String.t()) :: map()
  def build_quick(case_data, agent_id) do
    %{
      context_id: generate_context_id(),
      agent_id: agent_id,
      target: build_target(case_data),
      scope: build_scope(case_data, []),
      built_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  @doc """
  Validates an execution context, returning errors if invalid.
  """
  @spec validate(execution_context()) :: :ok | {:error, list(String.t())}
  def validate(context) do
    errors =
      []
      |> validate_target(Map.get(context, :target))
      |> validate_scope(Map.get(context, :scope))
      |> validate_constraints(Map.get(context, :constraints))

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  @doc """
  Serializes an execution context to a JSON-compatible map.
  """
  @spec serialize(execution_context()) :: map()
  def serialize(context) do
    %{
      "context_id" => context.context_id,
      "agent_id" => context.agent_id,
      "agent_category" => to_string(context.agent_category),
      "target" => serialize_target(context.target),
      "scope" => serialize_scope(context.scope),
      "intelligence" => serialize_intelligence(context.intelligence),
      "parameters" => serialize_parameters(context.parameters),
      "constraints" => serialize_constraints(context.constraints),
      "built_at" => DateTime.to_iso8601(context.built_at)
    }
  end

  # ============================================================================
  # Target Building
  # ============================================================================

  defp build_target(case_data) do
    subject = Map.get(case_data, :subject, "")
    subject_type = Map.get(case_data, :subject_type, :unknown)

    %{
      name: subject,
      type: subject_type,
      identifiers: extract_identifiers(subject, subject_type),
      keywords: Map.get(case_data, :keywords, []),
      geographic_scope: infer_geographic_scope(subject)
    }
  end

  defp extract_identifiers(subject, :organization) do
    identifiers = []

    # Czech IČO pattern (8-digit number)
    identifiers =
      case Regex.run(~r/\b(\d{8})\b/, subject) do
        [_, ico] -> ["ICO:#{ico}" | identifiers]
        _ -> identifiers
      end

    # Domain pattern
    identifiers =
      case Regex.run(~r/\b([\w-]+\.[a-z]{2,})\b/, subject) do
        [_, domain] -> ["domain:#{domain}" | identifiers]
        _ -> identifiers
      end

    identifiers
  end

  defp extract_identifiers(subject, :person) do
    # Try to extract email
    case Regex.run(~r/\b([\w.+-]+@[\w-]+\.[\w.]+)\b/, subject) do
      [_, email] -> ["email:#{email}"]
      _ -> []
    end
  end

  defp extract_identifiers(subject, :domain) do
    ["domain:#{subject}"]
  end

  defp extract_identifiers(subject, :email) do
    ["email:#{subject}"]
  end

  defp extract_identifiers(_subject, _type), do: []

  defp infer_geographic_scope(subject) when is_binary(subject) do
    cond do
      String.contains?(subject, ["s.r.o.", "a.s.", ".cz", "Czech"]) -> :czech_republic
      String.contains?(subject, [".de", "GmbH", "German"]) -> :germany
      String.contains?(subject, [".at", "Austria"]) -> :austria
      String.contains?(subject, [".sk", "Slovak"]) -> :slovakia
      String.match?(subject, ~r/\.(eu|europa)\b/) -> :european_union
      String.contains?(subject, [".com", ".org", ".net", ".io"]) -> :global
      true -> :unknown
    end
  end

  defp infer_geographic_scope(_), do: :unknown

  # ============================================================================
  # Scope Building
  # ============================================================================

  defp build_scope(case_data, opts) do
    %{
      investigation_type: Map.get(case_data, :investigation_type, "due_diligence"),
      investigation_id: Keyword.get(opts, :investigation_id),
      priority: Map.get(case_data, :priority, :normal),
      initiated_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  # ============================================================================
  # Intelligence Building
  # ============================================================================

  defp build_intelligence(case_data) do
    findings = Map.get(case_data, :findings, [])

    categories_covered =
      findings
      |> Enum.map(&Map.get(&1, :category))
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    risk_profile = assess_risk_profile(findings)
    gaps = identify_intelligence_gaps(categories_covered)

    highest_risk =
      findings
      |> Enum.filter(&(Map.get(&1, :risk_level) in [:high, :critical]))
      |> Enum.take(5)
      |> Enum.map(fn f ->
        %{
          title: Map.get(f, :title, "Unknown"),
          category: Map.get(f, :category),
          risk_level: Map.get(f, :risk_level),
          confidence: Map.get(f, :confidence, 0.0)
        }
      end)

    %{
      finding_count: length(findings),
      categories_covered: categories_covered,
      risk_profile: risk_profile,
      highest_risk_findings: highest_risk,
      gaps: gaps
    }
  end

  defp assess_risk_profile(findings) do
    critical_count = Enum.count(findings, &(Map.get(&1, :risk_level) == :critical))
    high_count = Enum.count(findings, &(Map.get(&1, :risk_level) == :high))

    cond do
      critical_count > 0 -> :critical
      high_count >= 3 -> :high
      high_count > 0 -> :medium
      length(findings) > 0 -> :low
      true -> :unknown
    end
  end

  defp identify_intelligence_gaps(covered_categories) do
    Enum.reject(@investigation_categories, &(&1 in covered_categories))
  end

  # ============================================================================
  # Parameters Building (Agent-Category Specific)
  # ============================================================================

  defp build_parameters(case_data, agent, opts) do
    category = Map.get(agent, :category, :unknown)
    priority = Map.get(case_data, :priority, :normal)

    base_params = %{
      search_depth: Keyword.get(opts, :search_depth, priority_to_depth(priority)),
      focus_areas: Keyword.get(opts, :focus_areas, build_focus_areas(case_data, category)),
      exclusions: Keyword.get(opts, :exclusions, [])
    }

    merge_category_params(base_params, category, case_data)
  end

  defp priority_to_depth(:critical), do: :comprehensive
  defp priority_to_depth(:high), do: :comprehensive
  defp priority_to_depth(:normal), do: :standard
  defp priority_to_depth(:low), do: :quick
  defp priority_to_depth(_), do: :standard

  defp build_focus_areas(case_data, category) do
    keywords = Map.get(case_data, :keywords, [])

    category_focus =
      case category do
        :financial -> ["revenue", "debt", "valuation", "financial_health"]
        :osint -> ["digital_presence", "public_records", "media_mentions"]
        :investigation -> ["anomalies", "patterns", "evidence_chains"]
        :risk -> ["operational_risk", "regulatory_risk", "market_risk"]
        :security -> ["vulnerabilities", "attack_surface", "compliance"]
        :legal -> ["litigation", "regulatory_actions", "compliance_status"]
        :technical -> ["infrastructure", "technology_stack", "technical_debt"]
        :coordination -> ["workflow", "dependencies", "parallel_execution"]
        _ -> []
      end

    Enum.uniq(keywords ++ category_focus)
  end

  defp merge_category_params(params, :financial, case_data) do
    Map.merge(params, %{
      include_public_filings: true,
      financial_years: 3,
      currency: infer_currency(case_data)
    })
  end

  defp merge_category_params(params, :osint, _case_data) do
    Map.merge(params, %{
      include_social_media: true,
      include_dark_web: false,
      source_verification: true
    })
  end

  defp merge_category_params(params, :security, _case_data) do
    Map.merge(params, %{
      scan_type: :passive,
      include_ssl_analysis: true,
      include_dns_enumeration: true
    })
  end

  defp merge_category_params(params, :investigation, case_data) do
    findings = Map.get(case_data, :findings, [])

    Map.merge(params, %{
      correlation_depth: if(length(findings) > 10, do: :deep, else: :standard),
      timeline_analysis: true
    })
  end

  defp merge_category_params(params, :risk, _case_data) do
    Map.merge(params, %{
      risk_frameworks: ["operational", "regulatory", "financial", "reputational"],
      include_scoring: true
    })
  end

  defp merge_category_params(params, :legal, case_data) do
    geo = infer_geographic_scope(Map.get(case_data, :subject, ""))

    Map.merge(params, %{
      jurisdictions: jurisdictions_for_scope(geo),
      include_sanctions: true
    })
  end

  defp merge_category_params(params, _category, _case_data), do: params

  defp infer_currency(case_data) do
    subject = Map.get(case_data, :subject, "")

    cond do
      String.contains?(subject, ["s.r.o.", ".cz", "Czech"]) -> "CZK"
      String.contains?(subject, ["GmbH", ".de"]) -> "EUR"
      String.contains?(subject, [".com", "Inc.", "LLC"]) -> "USD"
      true -> "EUR"
    end
  end

  defp jurisdictions_for_scope(:czech_republic), do: ["CZ", "EU"]
  defp jurisdictions_for_scope(:germany), do: ["DE", "EU"]
  defp jurisdictions_for_scope(:austria), do: ["AT", "EU"]
  defp jurisdictions_for_scope(:slovakia), do: ["SK", "EU"]
  defp jurisdictions_for_scope(:european_union), do: ["EU"]
  defp jurisdictions_for_scope(:global), do: ["US", "EU", "UK"]
  defp jurisdictions_for_scope(_), do: ["EU"]

  # ============================================================================
  # Constraints Building
  # ============================================================================

  defp build_constraints(agent, opts) do
    execution_time = Map.get(agent, :execution_time, "30-60 minutes")
    timeout = Keyword.get(opts, :timeout_minutes, parse_max_time(execution_time))

    %{
      timeout_minutes: timeout,
      min_confidence: Keyword.get(opts, :min_confidence, 0.7),
      max_findings: Keyword.get(opts, :max_findings, 50)
    }
  end

  defp parse_max_time(time_string) do
    case Regex.run(~r/(\d+)-(\d+)\s*minutes?/, time_string) do
      [_, _min, max] -> String.to_integer(max)
      _ -> 60
    end
  end

  # ============================================================================
  # Validation
  # ============================================================================

  defp validate_target(errors, nil), do: ["Missing target" | errors]

  defp validate_target(errors, target) do
    errors
    |> then(fn e ->
      if is_nil(Map.get(target, :name)) or Map.get(target, :name) == "", do: ["Target name is required" | e], else: e
    end)
    |> then(fn e ->
      if Map.get(target, :type) == :unknown, do: ["Target type is unknown" | e], else: e
    end)
  end

  defp validate_scope(errors, nil), do: ["Missing scope" | errors]

  defp validate_scope(errors, scope) do
    if is_nil(Map.get(scope, :investigation_type)) or Map.get(scope, :investigation_type) == "" do
      ["Investigation type is required" | errors]
    else
      errors
    end
  end

  defp validate_constraints(errors, nil), do: ["Missing constraints" | errors]

  defp validate_constraints(errors, constraints) do
    errors
    |> then(fn e ->
      if Map.get(constraints, :timeout_minutes, 0) <= 0, do: ["Timeout must be positive" | e], else: e
    end)
    |> then(fn e ->
      conf = Map.get(constraints, :min_confidence, 0.0)
      if conf < 0.0 or conf > 1.0, do: ["Confidence must be 0.0-1.0" | e], else: e
    end)
  end

  # ============================================================================
  # Serialization
  # ============================================================================

  defp serialize_target(target) do
    %{
      "name" => target.name,
      "type" => to_string(target.type),
      "identifiers" => target.identifiers,
      "keywords" => target.keywords,
      "geographic_scope" => to_string(target.geographic_scope)
    }
  end

  defp serialize_scope(scope) do
    %{
      "investigation_type" => scope.investigation_type,
      "investigation_id" => scope.investigation_id,
      "priority" => to_string(scope.priority),
      "initiated_at" => DateTime.to_iso8601(scope.initiated_at)
    }
  end

  defp serialize_intelligence(intelligence) do
    %{
      "finding_count" => intelligence.finding_count,
      "categories_covered" => Enum.map(intelligence.categories_covered, &to_string/1),
      "risk_profile" => to_string(intelligence.risk_profile),
      "highest_risk_findings" =>
        Enum.map(intelligence.highest_risk_findings, fn f ->
          %{
            "title" => f.title,
            "category" => to_string(Map.get(f, :category)),
            "risk_level" => to_string(Map.get(f, :risk_level)),
            "confidence" => Map.get(f, :confidence)
          }
        end),
      "gaps" => Enum.map(intelligence.gaps, &to_string/1)
    }
  end

  defp serialize_parameters(parameters) do
    Map.new(parameters, fn {k, v} -> {to_string(k), serialize_value(v)} end)
  end

  defp serialize_constraints(constraints) do
    %{
      "timeout_minutes" => constraints.timeout_minutes,
      "min_confidence" => constraints.min_confidence,
      "max_findings" => constraints.max_findings
    }
  end

  defp serialize_value(v) when is_atom(v), do: to_string(v)
  defp serialize_value(v) when is_list(v), do: Enum.map(v, &serialize_value/1)

  defp serialize_value(v) when is_map(v) do
    Map.new(v, fn {k, val} -> {to_string(k), serialize_value(val)} end)
  end

  defp serialize_value(v), do: v

  # ============================================================================
  # Helpers
  # ============================================================================

  defp generate_context_id do
    "ctx_#{System.unique_integer([:positive])}"
  end
end

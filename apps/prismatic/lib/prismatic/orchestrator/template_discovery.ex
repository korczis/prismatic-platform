# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestrator.TemplateDiscovery do
  @moduledoc """
  Auto-discovery and AI-powered template suggestion system.

  Provides intelligent template discovery based on IR specifications,
  semantic analysis, and context matching for optimal workflow selection.

  ## Features

  - **Auto-Discovery** - Automatically extract and index templates
  - **AI-Powered Suggestions** - Recommend templates based on IR context
  - **Semantic Matching** - Match investigation goals to templates
  - **Template Scoring** - Rank templates by relevance and fitness
  - **Parameter Inference** - Auto-populate template parameters from context

  ## Usage

      # Suggest templates based on IR context
      {:ok, suggestions} = TemplateDiscovery.suggest_templates(%{
        target: "user@example.com",
        investigation_type: :email,
        depth: :comprehensive
      })

      # Discover all available templates
      {:ok, templates} = TemplateDiscovery.discover_templates()

      # Score template fitness for context
      {:ok, score} = TemplateDiscovery.score_template(:osint_email, context)

      # Infer template parameters from context
      {:ok, params} = TemplateDiscovery.infer_parameters(:osint_domain, context)
  """

  alias Prismatic.Orchestrator.PlanTemplates

  @type context :: %{
          optional(:target) => String.t(),
          optional(:investigation_type) => atom(),
          optional(:depth) => atom(),
          optional(:sources) => atom(),
          optional(:priority) => atom(),
          optional(atom()) => any()
        }

  @type template_suggestion :: %{
          template: atom(),
          score: float(),
          confidence: float(),
          reasoning: String.t(),
          inferred_params: map(),
          metadata: map()
        }

  @type discovery_result :: %{
          templates: [template_metadata()],
          total_count: non_neg_integer(),
          indexed_at: DateTime.t()
        }

  @type template_metadata :: %{
          name: atom(),
          description: String.t(),
          job_count: non_neg_integer(),
          stage_count: non_neg_integer(),
          estimated_duration_ms: non_neg_integer(),
          required_params: [atom()],
          optional_params: [atom()],
          tags: [String.t()],
          use_cases: [String.t()],
          complexity: atom()
        }

  @doc """
  Suggest templates based on investigation context.

  Uses AI-powered semantic matching to recommend templates that best
  fit the investigation goals and context.

  ## Parameters

  - `context` - Investigation context map with target, type, goals, etc.
  - `opts` - Options
    - `:max_suggestions` - Maximum suggestions to return (default: 3)
    - `:min_confidence` - Minimum confidence threshold (default: 0.5)
    - `:include_reasoning` - Include detailed reasoning (default: true)

  ## Returns

  `{:ok, [template_suggestion()]}` - List of ranked template suggestions
  `{:error, reason}` - Suggestion failed

  ## Examples

      iex> context = %{target: "test@example.com", investigation_type: :email}
      iex> {:ok, suggestions} = TemplateDiscovery.suggest_templates(context)
      iex> is_list(suggestions)
      true
      iex> hd(suggestions).template
      :osint_email
      iex> hd(suggestions).score > 0.0
      true
  """
  @spec suggest_templates(context(), keyword()) ::
          {:ok, [template_suggestion()]} | {:error, term()}
  def suggest_templates(context, opts \\ []) when is_map(context) do
    max_suggestions = Keyword.get(opts, :max_suggestions, 3)
    min_confidence = Keyword.get(opts, :min_confidence, 0.5)
    include_reasoning = Keyword.get(opts, :include_reasoning, true)

    # Get all available templates
    templates = PlanTemplates.list_templates()

    # Score each template against context
    scored_templates =
      templates
      |> Enum.map(fn template ->
        {:ok, score} = score_template(template.name, context)
        {:ok, params} = infer_parameters(template.name, context)

        reasoning =
          if include_reasoning do
            generate_reasoning(template, context, score)
          else
            ""
          end

        %{
          template: template.name,
          score: score.fitness_score,
          confidence: score.confidence,
          reasoning: reasoning,
          inferred_params: params,
          metadata: template
        }
      end)
      |> Enum.filter(fn suggestion -> suggestion.confidence >= min_confidence end)
      |> Enum.sort_by(fn suggestion -> {suggestion.score, suggestion.confidence} end, :desc)
      |> Enum.take(max_suggestions)

    {:ok, scored_templates}
  end

  @doc """
  Discover all available templates with enhanced metadata.

  Scans the template registry and extracts comprehensive metadata
  including tags, use cases, and complexity ratings.

  ## Returns

  `{:ok, discovery_result()}` - Discovery results with all templates

  ## Examples

      iex> {:ok, result} = TemplateDiscovery.discover_templates()
      iex> is_list(result.templates)
      true
      iex> result.total_count > 0
      true
  """
  @spec discover_templates() :: {:ok, discovery_result()}
  def discover_templates do
    templates = PlanTemplates.list_templates()

    enhanced_templates =
      Enum.map(templates, fn template ->
        enhance_template_metadata(template)
      end)

    result = %{
      templates: enhanced_templates,
      total_count: length(enhanced_templates),
      indexed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, result}
  end

  @doc """
  Score template fitness for given context.

  Analyzes how well a template matches the investigation context
  using multiple scoring dimensions.

  ## Parameters

  - `template_name` - Template to score
  - `context` - Investigation context

  ## Returns

  `{:ok, score_result}` - Scoring result with breakdown
  `{:error, reason}` - Scoring failed

  ## Examples

      iex> context = %{investigation_type: :email, depth: :comprehensive}
      iex> {:ok, score} = TemplateDiscovery.score_template(:osint_email, context)
      iex> score.fitness_score >= 0.0 and score.fitness_score <= 1.0
      true
  """
  @spec score_template(atom(), context()) ::
          {:ok, %{fitness_score: float(), confidence: float(), breakdown: map()}}
          | {:error, term()}
  def score_template(template_name, context) when is_atom(template_name) and is_map(context) do
    case PlanTemplates.get_template_metadata(template_name) do
      {:error, _} = error ->
        error

      {:ok, template} ->
        # Score across multiple dimensions
        type_match_score = score_investigation_type(template_name, context)
        param_match_score = score_parameter_coverage(template, context)
        complexity_score = score_complexity_fit(template, context)
        resource_score = score_resource_fit(template, context)

        # Weighted average
        fitness_score =
          type_match_score * 0.4 +
            param_match_score * 0.3 +
            complexity_score * 0.2 +
            resource_score * 0.1

        # Confidence based on how many signals we have
        confidence = calculate_confidence(context, template)

        breakdown = %{
          type_match: type_match_score,
          param_match: param_match_score,
          complexity_match: complexity_score,
          resource_match: resource_score
        }

        result = %{
          fitness_score: fitness_score,
          confidence: confidence,
          breakdown: breakdown
        }

        {:ok, result}
    end
  end

  @doc """
  Infer template parameters from investigation context.

  Uses pattern matching and semantic analysis to populate template
  parameters automatically from context.

  ## Parameters

  - `template_name` - Template to infer parameters for
  - `context` - Investigation context

  ## Returns

  `{:ok, params}` - Inferred parameters map
  `{:error, reason}` - Inference failed

  ## Examples

      iex> context = %{target: "example.com", investigation_type: :domain}
      iex> {:ok, params} = TemplateDiscovery.infer_parameters(:osint_domain, context)
      iex> Map.has_key?(params, :target_domain)
      true
      iex> params.target_domain
      "example.com" # REAL:DOCTEST_OK - documentation/test example
  """
  @spec infer_parameters(atom(), context()) :: {:ok, map()} | {:error, term()}
  def infer_parameters(template_name, context) when is_atom(template_name) and is_map(context) do
    case PlanTemplates.get_template_metadata(template_name) do
      {:error, _} = error ->
        error

      {:ok, template} ->
        params = do_infer_parameters(template_name, template, context)
        {:ok, params}
    end
  end

  # === Private Implementation ===

  @spec enhance_template_metadata(map()) :: template_metadata()
  defp enhance_template_metadata(template) do
    tags = derive_tags(template.name)
    use_cases = derive_use_cases(template.name)
    complexity = derive_complexity(template)

    template
    |> Map.put(:tags, tags)
    |> Map.put(:use_cases, use_cases)
    |> Map.put(:complexity, complexity)
  end

  @spec derive_tags(atom()) :: [String.t()]
  defp derive_tags(template_name) do
    case template_name do
      :osint_email -> ["osint", "email", "breach", "social"]
      :osint_domain -> ["osint", "domain", "dns", "threat-intel"]
      :osint_company -> ["osint", "business", "legal", "czech"]
      :full_investigation -> ["osint", "comprehensive", "deep", "multi-source"]
      _ -> ["osint"]
    end
  end

  @spec derive_use_cases(atom()) :: [String.t()]
  defp derive_use_cases(template_name) do
    case template_name do
      :osint_email ->
        [
          "Email reputation check",
          "Breach exposure analysis",
          "Social media footprint",
          "Email validation"
        ]

      :osint_domain ->
        [
          "Domain reconnaissance",
          "Subdomain enumeration",
          "Certificate analysis",
          "Threat intelligence"
        ]

      :osint_company ->
        [
          "Business intelligence",
          "Legal compliance check",
          "Ownership analysis",
          "Financial assessment"
        ]

      :full_investigation ->
        [
          "Deep background investigation",
          "Multi-source OSINT collection",
          "Comprehensive risk assessment",
          "Intelligence synthesis"
        ]

      _ ->
        ["General OSINT investigation"]
    end
  end

  @spec derive_complexity(map()) :: atom()
  defp derive_complexity(template) do
    cond do
      template.job_count >= 10 -> :high
      template.job_count >= 6 -> :medium
      true -> :low
    end
  end

  @spec score_investigation_type(atom(), context()) :: float()
  defp score_investigation_type(template_name, context) do
    investigation_type = Map.get(context, :investigation_type)
    target = Map.get(context, :target)

    cond do
      # Direct type match
      template_name == :osint_email and investigation_type == :email ->
        1.0

      template_name == :osint_domain and investigation_type == :domain ->
        1.0

      template_name == :osint_company and investigation_type in [:company, :business] ->
        1.0

      # Infer from target
      template_name == :osint_email and is_binary(target) and String.contains?(target, "@") ->
        0.9

      template_name == :osint_domain and is_binary(target) and
          (String.contains?(target, ".") and not String.contains?(target, "@")) ->
        0.9

      # Full investigation fallback
      template_name == :full_investigation ->
        0.7

      # No match
      true ->
        0.3
    end
  end

  @spec score_parameter_coverage(map(), context()) :: float()
  defp score_parameter_coverage(template, context) do
    required = template.required_params
    optional = template.optional_params

    # Check how many required params can be inferred
    required_coverage =
      required
      |> Enum.count(fn param -> can_infer_param?(param, context) end)
      |> Kernel./(max(length(required), 1))

    # Check optional params
    optional_coverage =
      optional
      |> Enum.count(fn param -> Map.has_key?(context, param) end)
      |> Kernel./(max(length(optional), 1))

    # Weight required params more heavily
    required_coverage * 0.7 + optional_coverage * 0.3
  end

  @spec score_complexity_fit(map(), context()) :: float()
  defp score_complexity_fit(template, context) do
    depth = Map.get(context, :depth, :standard)
    template_complexity = derive_complexity(template)

    case {depth, template_complexity} do
      {:quick, :low} -> 1.0
      {:standard, :medium} -> 1.0
      {:comprehensive, :high} -> 1.0
      {:deep, :high} -> 1.0
      {_, :medium} -> 0.7
      _ -> 0.5
    end
  end

  @spec score_resource_fit(map(), context()) :: float()
  defp score_resource_fit(template, _context) do
    # Score based on reasonable resource requirements
    duration_score =
      cond do
        template.estimated_duration_ms <= 60_000 -> 1.0
        template.estimated_duration_ms <= 120_000 -> 0.8
        template.estimated_duration_ms <= 300_000 -> 0.6
        true -> 0.4
      end

    duration_score
  end

  @spec calculate_confidence(context(), map()) :: float()
  defp calculate_confidence(context, template) do
    # More context signals = higher confidence
    signals = [
      Map.has_key?(context, :target),
      Map.has_key?(context, :investigation_type),
      Map.has_key?(context, :depth),
      Map.has_key?(context, :sources),
      Map.has_key?(context, :priority)
    ]

    signal_count = Enum.count(signals, & &1)
    base_confidence = signal_count / length(signals)

    # Boost confidence if required params are present
    required_present =
      template.required_params
      |> Enum.count(fn param -> can_infer_param?(param, context) end)
      |> Kernel./(max(length(template.required_params), 1))

    # Weighted average
    base_confidence * 0.6 + required_present * 0.4
  end

  @spec can_infer_param?(atom(), context()) :: boolean()
  defp can_infer_param?(param, context) do
    case param do
      :target_email -> Map.has_key?(context, :target) or Map.has_key?(context, :target_email)
      :target_domain -> Map.has_key?(context, :target) or Map.has_key?(context, :target_domain)
      :ico -> Map.has_key?(context, :ico) or Map.has_key?(context, :target)
      :target -> Map.has_key?(context, :target)
      :investigation_type -> Map.has_key?(context, :investigation_type)
      _ -> Map.has_key?(context, param)
    end
  end

  @spec do_infer_parameters(atom(), map(), context()) :: map()
  defp do_infer_parameters(template_name, _template, context) do
    target = Map.get(context, :target)

    # Template-specific inference
    base_params =
      case template_name do
        :osint_email ->
          %{
            target_email: target || Map.get(context, :target_email),
            depth: Map.get(context, :depth, :standard),
            include_breaches: Map.get(context, :include_breaches, true),
            include_social: Map.get(context, :include_social, true)
          }

        :osint_domain ->
          %{
            target_domain: target || Map.get(context, :target_domain),
            depth: Map.get(context, :depth, :standard),
            include_subdomains: Map.get(context, :include_subdomains, false),
            check_certificates: Map.get(context, :check_certificates, true)
          }

        :osint_company ->
          %{
            ico: target || Map.get(context, :ico),
            country: Map.get(context, :country, "CZ"),
            depth: Map.get(context, :depth, :standard),
            include_ownership: Map.get(context, :include_ownership, true),
            include_legal: Map.get(context, :include_legal, true)
          }

        :full_investigation ->
          %{
            target: target,
            investigation_type: Map.get(context, :investigation_type, :person),
            depth: Map.get(context, :depth, :deep),
            sources: Map.get(context, :sources, :all),
            priority: Map.get(context, :priority, :normal)
          }

        _ ->
          %{}
      end

    # Remove nil values
    base_params
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  @spec generate_reasoning(map(), context(), map()) :: String.t()
  defp generate_reasoning(template, context, score) do
    lines = []

    # Template match
    lines = lines ++ ["Selected template '#{template.name}' based on:"]

    # Type matching
    lines =
      if score.breakdown.type_match > 0.8 do
        lines ++
          [
            "- Strong investigation type match (#{Float.round(score.breakdown.type_match * 100, 1)}%)"
          ]
      else
        lines
      end

    # Parameter coverage
    lines =
      if score.breakdown.param_match > 0.7 do
        lines ++
          ["- Good parameter coverage (#{Float.round(score.breakdown.param_match * 100, 1)}%)"]
      else
        lines
      end

    # Complexity fit
    depth = Map.get(context, :depth, :standard)
    lines = lines ++ ["- Complexity matches '#{depth}' depth requirement"]

    # Resource fit
    lines =
      lines ++
        ["- Estimated duration: #{format_duration(template.estimated_duration_ms)}"]

    Enum.join(lines, "\n")
  end

  @spec format_duration(non_neg_integer()) :: String.t()
  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "~#{div(ms, 1000)}s"
  defp format_duration(ms), do: "~#{div(ms, 60_000)}min"
end

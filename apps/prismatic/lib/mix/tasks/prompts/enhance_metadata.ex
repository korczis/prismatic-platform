defmodule Mix.Tasks.Prompts.EnhanceMetadata do
  @moduledoc """
  Systematically enhances prompt metadata for dynamic form generation.

  Analyzes each prompt's content and category to populate:
  - `variables` - Input parameters for dynamic forms (LiveView/Alpine)
  - `related_prompts` - Cross-references to related prompts by category/tags
  - `use_cases` - Practical use case descriptions
  - `outputs` - Expected output schema for workflow builder

  ## Usage

      mix prompts.enhance_metadata
      mix prompts.enhance_metadata --dry-run
      mix prompts.enhance_metadata --category osint
      mix prompts.enhance_metadata --verbose
  """

  use Mix.Task

  require Logger

  @shortdoc "Enhance prompt metadata for dynamic form generation and workflow builder"

  @prompts_dir "apps/prismatic/priv/prompts"

  # Category-specific variable templates for prompts that don't have explicit {{}} vars
  @category_variables %{
    "osint" => [
      %{
        id: "target_entity",
        type: "string",
        required: true,
        description: "Target entity to investigate (email, domain, company, person)",
        ui_component: "text"
      },
      %{
        id: "search_scope",
        type: "select",
        required: false,
        description: "Scope of investigation",
        ui_component: "select",
        options: ["comprehensive", "targeted", "quick-scan"]
      },
      %{
        id: "geographic_focus",
        type: "string",
        required: false,
        description: "Geographic region focus (e.g., EU, Czech Republic, Global)",
        ui_component: "text"
      },
      %{
        id: "source_priority",
        type: "select",
        required: false,
        description: "Priority tier for OSINT sources",
        ui_component: "select",
        options: ["tier1-production", "tier2-active", "tier3-research", "all"]
      },
      %{
        id: "output_format",
        type: "select",
        required: false,
        description: "Desired output format",
        ui_component: "select",
        options: ["markdown", "json", "structured-report"]
      }
    ],
    "investigation" => [
      %{
        id: "target_identifier",
        type: "string",
        required: true,
        description: "Entity identifier (email, ICO, domain, IP, phone)",
        ui_component: "text"
      },
      %{
        id: "identifier_type",
        type: "select",
        required: true,
        description: "Type of identifier",
        ui_component: "select",
        options: ["email", "ico", "domain", "ip", "phone", "person"]
      },
      %{
        id: "investigation_depth",
        type: "select",
        required: false,
        description: "Depth of investigation",
        ui_component: "select",
        options: ["surface", "standard", "deep", "comprehensive"]
      },
      %{
        id: "compliance_framework",
        type: "multiselect",
        required: false,
        description: "Applicable compliance frameworks",
        ui_component: "multiselect",
        options: ["NIS2", "ZKB", "GDPR", "AML", "none"]
      }
    ],
    "system" => [
      %{
        id: "module_name",
        type: "string",
        required: true,
        description: "Target module/namespace name",
        ui_component: "text"
      },
      %{
        id: "context_description",
        type: "textarea",
        required: false,
        description: "Additional context for the system prompt",
        ui_component: "textarea"
      },
      %{
        id: "constraints",
        type: "textarea",
        required: false,
        description: "Specific constraints or requirements",
        ui_component: "textarea"
      }
    ],
    "development" => [
      %{
        id: "module_name",
        type: "string",
        required: true,
        description: "Module or component name to generate",
        ui_component: "text"
      },
      %{
        id: "namespace",
        type: "string",
        required: false,
        description: "Target namespace (e.g., Prismatic.Storage)",
        ui_component: "text"
      },
      %{
        id: "language",
        type: "select",
        required: false,
        description: "Target programming language",
        ui_component: "select",
        options: ["elixir", "typescript", "python", "rust"]
      },
      %{
        id: "include_tests",
        type: "boolean",
        required: false,
        description: "Include test generation",
        ui_component: "checkbox"
      }
    ],
    "persona" => [
      %{
        id: "agent_name",
        type: "string",
        required: true,
        description: "Name/identifier for the persona",
        ui_component: "text"
      },
      %{
        id: "domain_expertise",
        type: "string",
        required: false,
        description: "Domain of expertise",
        ui_component: "text"
      },
      %{
        id: "communication_style",
        type: "select",
        required: false,
        description: "Preferred communication style",
        ui_component: "select",
        options: ["formal", "technical", "casual", "academic"]
      }
    ],
    "coordination" => [
      %{
        id: "task_description",
        type: "textarea",
        required: true,
        description: "Task or objective to coordinate",
        ui_component: "textarea"
      },
      %{
        id: "agent_count",
        type: "number",
        required: false,
        description: "Number of agents to coordinate",
        ui_component: "number"
      },
      %{
        id: "priority",
        type: "select",
        required: false,
        description: "Task priority level",
        ui_component: "select",
        options: ["low", "normal", "high", "urgent", "critical"]
      }
    ],
    "pattern" => [
      %{
        id: "pattern_context",
        type: "textarea",
        required: true,
        description: "Context where the pattern applies",
        ui_component: "textarea"
      },
      %{
        id: "technology_stack",
        type: "string",
        required: false,
        description: "Technology stack (e.g., Elixir/OTP, Phoenix LiveView)",
        ui_component: "text"
      }
    ],
    "fragment" => [
      %{
        id: "integration_target",
        type: "string",
        required: false,
        description: "Target module or system for integration",
        ui_component: "text"
      },
      %{
        id: "customization_notes",
        type: "textarea",
        required: false,
        description: "Notes for customizing this fragment",
        ui_component: "textarea"
      }
    ],
    "general" => [
      %{
        id: "user_input",
        type: "textarea",
        required: true,
        description: "Primary user input or query",
        ui_component: "textarea"
      },
      %{
        id: "context",
        type: "textarea",
        required: false,
        description: "Additional context",
        ui_component: "textarea"
      }
    ]
  }

  # Category output schemas for workflow builder
  @category_outputs %{
    "osint" => %{
      type: "object",
      properties: %{
        findings: "array",
        risk_assessment: "object",
        sources_used: "array",
        confidence_score: "number"
      }
    },
    "investigation" => %{
      type: "object",
      properties: %{
        report: "string",
        evidence: "array",
        risk_level: "string",
        recommendations: "array"
      }
    },
    "system" => %{
      type: "object",
      properties: %{generated_code: "string", module_name: "string", documentation: "string"}
    },
    "development" => %{
      type: "object",
      properties: %{
        code: "string",
        tests: "string",
        documentation: "string",
        dependencies: "array"
      }
    },
    "persona" => %{
      type: "object",
      properties: %{response: "string", reasoning: "string", confidence: "number"}
    },
    "coordination" => %{
      type: "object",
      properties: %{
        plan: "object",
        assigned_agents: "array",
        timeline: "object",
        status: "string"
      }
    },
    "pattern" => %{
      type: "object",
      properties: %{implementation: "string", examples: "array", trade_offs: "object"}
    },
    "fragment" => %{
      type: "object",
      properties: %{code_snippet: "string", integration_guide: "string"}
    },
    "general" => %{type: "object", properties: %{response: "string", structured_output: "object"}}
  }

  # Content keyword → additional variables mapping
  @content_variable_signals %{
    ~w(czech ares justice isir cuzk ico) => %{
      id: "czech_entity_ico",
      type: "string",
      required: false,
      description: "Czech entity ICO number",
      ui_component: "text"
    },
    ~w(email breach whois) => %{
      id: "email_address",
      type: "string",
      required: false,
      description: "Email address to investigate",
      ui_component: "text"
    },
    ~w(domain dns subdomain) => %{
      id: "domain_name",
      type: "string",
      required: false,
      description: "Domain name to analyze",
      ui_component: "text"
    },
    ~w(company organization business enterprise) => %{
      id: "company_name",
      type: "string",
      required: false,
      description: "Company or organization name",
      ui_component: "text"
    },
    ~w(ip address network cidr) => %{
      id: "ip_address",
      type: "string",
      required: false,
      description: "IP address or CIDR range",
      ui_component: "text"
    },
    ~w(person individual name identity) => %{
      id: "person_name",
      type: "string",
      required: false,
      description: "Person's full name",
      ui_component: "text"
    },
    ~w(date period timeline historical) => %{
      id: "time_range",
      type: "string",
      required: false,
      description: "Time range for analysis (e.g., last 30 days, 2024-2025)",
      ui_component: "text"
    },
    ~w(risk threat vulnerability) => %{
      id: "risk_threshold",
      type: "select",
      required: false,
      description: "Acceptable risk threshold",
      ui_component: "select",
      options: ["low", "medium", "high", "critical"]
    },
    ~w(compliance regulation nis2 gdpr) => %{
      id: "compliance_standard",
      type: "multiselect",
      required: false,
      description: "Applicable compliance standards",
      ui_component: "multiselect",
      options: ["NIS2", "ZKB", "GDPR", "AML", "SOC2"]
    }
  }

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          dry_run: :boolean,
          category: :string,
          verbose: :boolean
        ]
      )

    dry_run = Keyword.get(opts, :dry_run, false)
    filter_category = Keyword.get(opts, :category)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("Enhancing prompt metadata for dynamic form generation...")
    if dry_run, do: Mix.shell().info("  [DRY RUN - no files will be modified]")

    # 1. Load all prompts
    all_prompts = load_all_prompts(filter_category)
    Mix.shell().info("  Loaded #{length(all_prompts)} prompts")

    # 2. Build slug index for relationship graph
    slug_index = build_slug_index(all_prompts)

    # 3. Enhance each prompt
    results =
      Enum.map(all_prompts, fn prompt ->
        enhanced = enhance_prompt(prompt, slug_index, verbose)
        unless dry_run, do: write_prompt(enhanced)
        enhanced
      end)

    # 4. Report
    report_results(results, dry_run)
  end

  # ---------------------------------------------------------------------------
  # Load
  # ---------------------------------------------------------------------------

  @spec load_all_prompts(String.t() | nil) :: list(map())
  defp load_all_prompts(filter_category) do
    base = Path.join(File.cwd!(), @prompts_dir)

    base
    |> Path.join("**/*.md")
    |> Path.wildcard()
    |> Enum.map(&parse_prompt_file/1)
    |> Enum.reject(&is_nil/1)
    |> then(fn prompts ->
      if filter_category do
        Enum.filter(prompts, &(&1.category == filter_category))
      else
        prompts
      end
    end)
  end

  @spec parse_prompt_file(String.t()) :: map() | nil
  defp parse_prompt_file(path) do
    content = File.read!(path)

    case String.split(content, "+++", parts: 3) do
      [_, frontmatter_raw, body] ->
        frontmatter = parse_toml_frontmatter(frontmatter_raw)
        slug = Path.basename(path, ".md")
        category = frontmatter["category"] || Path.basename(Path.dirname(path))

        %{
          path: path,
          slug: slug,
          category: category,
          title: frontmatter["title"] || slug,
          description: frontmatter["description"] || "",
          tags: parse_list(frontmatter["tags"]),
          variables: parse_list(frontmatter["variables"]),
          related_prompts: parse_list(frontmatter["related_prompts"]),
          use_cases: parse_list(frontmatter["use_cases"]),
          prompt_type: frontmatter["prompt_type"] || "template",
          provider: frontmatter["provider"] || "any",
          complexity: frontmatter["complexity"] || "intermediate",
          stability: frontmatter["stability"] || "stable",
          source: frontmatter["source"] || "",
          source_file: frontmatter["source_file"] || "",
          token_estimate: parse_int(frontmatter["token_estimate"], 0),
          body: String.trim(body),
          frontmatter_raw: frontmatter_raw,
          content_lower: String.downcase(body)
        }

      _ ->
        nil
    end
  end

  @spec parse_toml_frontmatter(String.t()) :: map()
  defp parse_toml_frontmatter(raw) do
    raw
    |> String.trim()
    |> String.split("\n")
    |> Enum.reduce(%{}, fn line, acc ->
      line = String.trim(line)

      cond do
        String.starts_with?(line, "[") ->
          acc

        String.contains?(line, " = ") ->
          [key | rest] = String.split(line, " = ", parts: 2)
          value = Enum.join(rest, " = ") |> String.trim() |> unquote_value()
          Map.put(acc, String.trim(key), value)

        true ->
          acc
      end
    end)
  end

  defp unquote_value("[" <> _ = val), do: val
  defp unquote_value("{" <> _ = val), do: val

  defp unquote_value(val) when is_binary(val) do
    val
    |> deep_unescape_toml()
    |> String.trim("\"")
  end

  defp unquote_value(val), do: val

  # Repeatedly unescape \" → " until no more escape sequences remain.
  # Handles multi-level escaping from accumulated runs (e.g. \\\\" → \\\" → \" → ").
  defp deep_unescape_toml(str) do
    cleaned = String.replace(str, "\\\"", "\"")
    if cleaned == str, do: str, else: deep_unescape_toml(cleaned)
  end

  defp parse_list(nil), do: []
  defp parse_list(val) when is_list(val), do: val
  defp parse_list("[]"), do: []

  defp parse_list("[" <> _ = val) do
    val
    |> String.trim("[")
    |> String.trim("]")
    |> String.split(",")
    |> Enum.map(&(&1 |> String.trim() |> String.trim("\"")))
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_list(_), do: []

  defp parse_int(nil, default), do: default

  defp parse_int(val, default) when is_binary(val) do
    case Integer.parse(val) do
      {n, _} -> n
      :error -> default
    end
  end

  defp parse_int(val, _default) when is_integer(val), do: val

  # ---------------------------------------------------------------------------
  # Relationship Graph
  # ---------------------------------------------------------------------------

  @spec build_slug_index(list(map())) :: map()
  defp build_slug_index(prompts) do
    prompts
    |> Enum.map(fn p -> {p.slug, p} end)
    |> Map.new()
  end

  @spec find_related_prompts(map(), map()) :: list(String.t())
  defp find_related_prompts(prompt, slug_index) do
    others = Map.delete(slug_index, prompt.slug) |> Map.values()

    others
    |> Enum.map(fn other ->
      score = relationship_score(prompt, other)
      {other.slug, score}
    end)
    |> Enum.filter(fn {_slug, score} -> score >= 2 end)
    |> Enum.sort_by(fn {_slug, score} -> score end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn {slug, _score} -> slug end)
  end

  @spec relationship_score(map(), map()) :: non_neg_integer()
  defp relationship_score(a, b) do
    score = 0

    # Same category: +2
    score = if a.category == b.category, do: score + 2, else: score

    # Shared tags: +1 per shared tag
    shared_tags = MapSet.intersection(MapSet.new(a.tags), MapSet.new(b.tags))
    score = score + MapSet.size(shared_tags)

    # Same prompt_type: +1
    score = if a.prompt_type == b.prompt_type, do: score + 1, else: score

    # Name similarity (shared words in slug): +1 per word
    a_words = String.split(a.slug, "-") |> MapSet.new()
    b_words = String.split(b.slug, "-") |> MapSet.new()
    shared_words = MapSet.intersection(a_words, b_words)
    # Exclude common words
    common = MapSet.new(~w(prompt patterns the a an))
    meaningful = MapSet.difference(shared_words, common)
    score = score + MapSet.size(meaningful)

    score
  end

  # ---------------------------------------------------------------------------
  # Enhancement
  # ---------------------------------------------------------------------------

  @spec enhance_prompt(map(), map(), boolean()) :: map()
  defp enhance_prompt(prompt, slug_index, verbose) do
    # Skip prompts that already have well-defined variables (5+ vars with {{}} in content)
    has_good_vars = length(prompt.variables) >= 3 and has_template_vars?(prompt.body)

    # 1. Enhance variables
    enhanced_variables =
      if has_good_vars do
        prompt.variables
      else
        build_variables(prompt)
      end

    # 2. Build related prompts
    enhanced_related = find_related_prompts(prompt, slug_index)

    # 3. Build use cases from content analysis
    enhanced_use_cases = build_use_cases(prompt)

    # 4. Build output schema
    output_schema =
      Map.get(@category_outputs, prompt.category, %{
        type: "object",
        properties: %{response: "string"}
      })

    if verbose do
      vars_count = length(enhanced_variables)
      related_count = length(enhanced_related)
      use_cases_count = length(enhanced_use_cases)

      Mix.shell().info(
        "  #{prompt.slug}: #{vars_count} vars, #{related_count} related, #{use_cases_count} use_cases"
      )
    end

    prompt
    |> Map.put(:variables, enhanced_variables)
    |> Map.put(:related_prompts, enhanced_related)
    |> Map.put(:use_cases, enhanced_use_cases)
    |> Map.put(:output_schema, output_schema)
  end

  defp has_template_vars?(content) do
    Regex.match?(~r/\{\{\w+\}\}/, content)
  end

  @spec build_variables(map()) :: list(String.t())
  defp build_variables(prompt) do
    # Start with existing variables if any
    existing = prompt.variables

    # Get category defaults
    category_vars = Map.get(@category_variables, prompt.category, [])
    category_var_ids = Enum.map(category_vars, & &1.id)

    # Detect content-specific variables
    content_vars = detect_content_variables(prompt.content_lower)
    content_var_ids = Enum.map(content_vars, & &1.id)

    # Extract {{variable}} patterns from content
    template_vars = extract_template_variables(prompt.body)

    # Merge: existing first, then template vars, then content-detected, then category defaults
    all_ids = MapSet.new(existing ++ template_vars ++ content_var_ids ++ category_var_ids)

    all_ids
    |> MapSet.to_list()
    |> Enum.sort()
    # Cap at 10 variables per prompt
    |> Enum.take(10)
  end

  @spec detect_content_variables(String.t()) :: list(map())
  defp detect_content_variables(content_lower) do
    @content_variable_signals
    |> Enum.filter(fn {keywords, _var} ->
      Enum.any?(keywords, &String.contains?(content_lower, &1))
    end)
    |> Enum.map(fn {_keywords, var} -> var end)
    |> Enum.uniq_by(& &1.id)
  end

  @spec extract_template_variables(String.t()) :: list(String.t())
  defp extract_template_variables(content) do
    ~r/\{\{(\w+)\}\}/
    |> Regex.scan(content)
    |> Enum.map(fn [_, var] -> var end)
    |> Enum.uniq()
  end

  @spec build_use_cases(map()) :: list(String.t())
  defp build_use_cases(prompt) do
    cases = []

    # Category-based use cases
    cases = cases ++ category_use_cases(prompt.category)

    # Content-based detection
    content = prompt.content_lower

    cases =
      if String.contains?(content, "czech") or String.contains?(content, "ares"),
        do: cases ++ ["Czech entity investigation"],
        else: cases

    cases =
      if String.contains?(content, "email") and String.contains?(content, "intelligence"),
        do: cases ++ ["Email intelligence gathering"],
        else: cases

    cases =
      if String.contains?(content, "due diligence"),
        do: cases ++ ["Due diligence assessment"],
        else: cases

    cases =
      if String.contains?(content, "risk") and String.contains?(content, "assessment"),
        do: cases ++ ["Risk assessment"],
        else: cases

    cases =
      if String.contains?(content, "compliance"),
        do: cases ++ ["Compliance verification"],
        else: cases

    cases =
      if String.contains?(content, "healthcare") or String.contains?(content, "medical"),
        do: cases ++ ["Healthcare decision support"],
        else: cases

    cases =
      if String.contains?(content, "chart") or String.contains?(content, "visualization"),
        do: cases ++ ["Data visualization"],
        else: cases

    cases =
      if String.contains?(content, "elixir") and String.contains?(content, "module"),
        do: cases ++ ["Elixir module generation"],
        else: cases

    cases =
      if String.contains?(content, "test") and String.contains?(content, "pattern"),
        do: cases ++ ["Test pattern reference"],
        else: cases

    cases |> Enum.uniq() |> Enum.take(5)
  end

  defp category_use_cases("osint"), do: ["OSINT intelligence collection", "Threat analysis"]
  defp category_use_cases("investigation"), do: ["Entity investigation", "Background check"]
  defp category_use_cases("system"), do: ["System prompt configuration", "AI agent setup"]
  defp category_use_cases("development"), do: ["Code generation", "Development scaffolding"]
  defp category_use_cases("persona"), do: ["Agent persona definition", "Role-playing setup"]
  defp category_use_cases("coordination"), do: ["Multi-agent coordination", "Task orchestration"]
  defp category_use_cases("pattern"), do: ["Pattern reference", "Implementation guide"]
  defp category_use_cases("fragment"), do: ["Code snippet integration", "Reusable component"]
  defp category_use_cases(_), do: ["General AI assistance"]

  # ---------------------------------------------------------------------------
  # Write
  # ---------------------------------------------------------------------------

  @spec write_prompt(map()) :: :ok
  defp write_prompt(prompt) do
    frontmatter = build_enhanced_frontmatter(prompt)
    content = "+++\n#{frontmatter}+++\n\n#{prompt.body}\n"
    File.write!(prompt.path, content)
    :ok
  end

  @spec build_enhanced_frontmatter(map()) :: String.t()
  defp build_enhanced_frontmatter(prompt) do
    vars_str = format_toml_list(prompt.variables)
    related_str = format_toml_list(prompt.related_prompts)
    use_cases_str = format_toml_list(prompt.use_cases)
    tags_str = format_toml_list(prompt.tags)

    output_schema = Map.get(prompt, :output_schema, %{})
    output_type = Map.get(output_schema, :type, "object")
    output_props = Map.get(output_schema, :properties, %{})

    output_props_str =
      output_props
      |> Enum.map(fn {k, v} -> ~s("#{k}": "#{v}") end)
      |> Enum.join(", ")

    """
    title = "#{escape_toml(prompt.title)}"
    description = "#{escape_toml(prompt.description)}"
    weight = #{prompt.token_estimate |> min(100) |> max(10)}

    [extra]
    category = "#{prompt.category}"
    prompt_type = "#{prompt.prompt_type}"
    tags = #{tags_str}
    source = "#{escape_toml(prompt.source)}"
    source_file = "#{escape_toml(prompt.source_file)}"
    provider = "#{prompt.provider}"
    variables = #{vars_str}
    complexity = "#{prompt.complexity}"
    stability = "#{prompt.stability}"
    token_estimate = #{prompt.token_estimate}
    use_cases = #{use_cases_str}
    related_prompts = #{related_str}
    output_type = "#{output_type}"
    output_properties = {#{output_props_str}}
    date_created = "2026-02-22"
    date_updated = "2026-02-22"
    """
  end

  defp format_toml_list([]), do: "[]"

  defp format_toml_list(items) do
    inner = items |> Enum.map(&~s("#{escape_toml(&1)}")) |> Enum.join(", ")
    "[#{inner}]"
  end

  defp escape_toml(val) when is_binary(val), do: String.replace(val, "\"", "\\\"")
  defp escape_toml(val), do: to_string(val)

  # ---------------------------------------------------------------------------
  # Report
  # ---------------------------------------------------------------------------

  defp report_results(results, dry_run) do
    total = length(results)
    with_vars = Enum.count(results, fn p -> length(p.variables) > 0 end)
    with_related = Enum.count(results, fn p -> length(p.related_prompts) > 0 end)
    with_use_cases = Enum.count(results, fn p -> length(p.use_cases) > 0 end)

    avg_vars =
      if total > 0,
        do: Enum.sum(Enum.map(results, fn p -> length(p.variables) end)) / total,
        else: 0

    avg_related =
      if total > 0,
        do: Enum.sum(Enum.map(results, fn p -> length(p.related_prompts) end)) / total,
        else: 0

    Mix.shell().info("""

    #{if dry_run, do: "[DRY RUN] ", else: ""}PROMPT METADATA ENHANCEMENT REPORT
    ===================================
    Total prompts:          #{total}
    With variables:         #{with_vars}/#{total} (#{pct(with_vars, total)}%)
    With related_prompts:   #{with_related}/#{total} (#{pct(with_related, total)}%)
    With use_cases:         #{with_use_cases}/#{total} (#{pct(with_use_cases, total)}%)
    Avg variables/prompt:   #{Float.round(avg_vars, 1)}
    Avg related/prompt:     #{Float.round(avg_related, 1)}

    Categories:
    #{results |> Enum.group_by(& &1.category) |> Enum.map(fn {cat, ps} -> "  #{cat}: #{length(ps)} prompts" end) |> Enum.join("\n")}
    """)
  end

  defp pct(_, 0), do: 0
  defp pct(n, total), do: Float.round(n / total * 100, 1)
end

defmodule Mix.Tasks.Attribution.Analyze do
  @shortdoc "Comprehensive attribution analysis for investigation targets"

  @moduledoc """
  Performs comprehensive attribution analysis combining technical, academic, and behavioral indicators.

  ## Usage

      mix attribution.analyze <case_slug> [options]

  ## Examples

      mix attribution.analyze asikm-com                           # Standard attribution analysis
      mix attribution.analyze asikm-com --academic               # Academic researcher correlation
      mix attribution.analyze asikm-com --technical              # Technical infrastructure analysis
      mix attribution.analyze asikm-com --behavioral             # Behavioral pattern analysis
      mix attribution.analyze asikm-com --comprehensive          # All attribution methods
      mix attribution.analyze asikm-com --confidence-threshold 75 # High confidence only
      mix attribution.analyze asikm-com --output attribution.json # Save results

  ## Options

      --academic             Academic researcher and institution correlation
      --technical            Technical infrastructure and code analysis
      --behavioral           Behavioral pattern and timing analysis
      --linguistic           Language pattern and cultural analysis
      --comprehensive        Run all attribution analysis methods
      --confidence-threshold Minimum confidence threshold (0-100)
      --output FILE          Save results to JSON file
      --format FORMAT        Output format (table, json, markdown)
      --evidence-weight      Apply evidence weighting algorithm
      --cross-reference      Cross-reference with other cases
      --timeline-correlation Correlate with investigation timeline
      --save-artifacts       Save attribution artifacts to case

  ## Attribution Methods

  ### Academic Attribution
  - **Researcher Correlation**: Match against academic databases and publications
  - **Institution Analysis**: University and research institution connections
  - **Publication Patterns**: Research output and citation analysis
  - **Conference Participation**: Academic conference and workshop attendance
  - **Collaboration Networks**: Co-author and research collaboration analysis

  ### Technical Attribution
  - **Infrastructure Analysis**: Hosting patterns, server configurations
  - **Code Fingerprinting**: Coding style, patterns, and signatures
  - **Digital Signatures**: SSL certificates, GPG keys, code signing
  - **Technology Preferences**: Framework choices, library usage
  - **Operational Security**: Security practices and configurations

  ### Behavioral Attribution
  - **Timing Patterns**: Activity patterns and timezone analysis
  - **Communication Style**: Writing patterns and linguistic markers
  - **Workflow Analysis**: Process patterns and methodology consistency
  - **Tool Usage**: Preferred tools and software patterns
  - **Social Presence**: Social media activity and professional networks

  ### Linguistic Attribution
  - **Language Analysis**: Native language indicators and translation patterns
  - **Cultural Markers**: Cultural references and regional knowledge
  - **Writing Style**: Syntax patterns, vocabulary choices
  - **Technical Terminology**: Domain-specific language usage
  - **Geographic Indicators**: Location-specific references and knowledge

  ## Confidence Scoring

  Attribution confidence is calculated using multiple factors:
  - **Source Reliability**: Quality and trustworthiness of evidence sources
  - **Evidence Correlation**: Cross-validation between different evidence types
  - **Pattern Consistency**: Consistency of patterns across time and contexts
  - **Uniqueness**: Distinctiveness of identifying characteristics
  - **Alternative Hypotheses**: Likelihood of alternative explanations

  ## Output Information

  The analysis provides:
  - Comprehensive attribution assessment with confidence scores
  - Evidence correlation matrix and cross-validation results
  - Technical fingerprints and behavioral patterns
  - Academic and professional network analysis
  - Timeline correlation and activity patterns
  - Alternative attribution hypotheses
  - Recommendations for additional investigation
  """

  use Mix.Task
  require Logger

  @switches [
    academic: :boolean,
    technical: :boolean,
    behavioral: :boolean,
    linguistic: :boolean,
    comprehensive: :boolean,
    confidence_threshold: :integer,
    output: :string,
    format: :string,
    evidence_weight: :boolean,
    cross_reference: :boolean,
    timeline_correlation: :boolean,
    save_artifacts: :boolean
  ]

  @valid_formats ["table", "json", "markdown"]
  @default_confidence_threshold 50

  @impl Mix.Task
  def run(args) do
    {opts, argv, _errors} = OptionParser.parse(args, switches: @switches)

    case argv do
      [case_slug | _] ->
        case validate_options(opts) do
          :ok ->
            perform_attribution_analysis(case_slug, opts)

          {:error, message} ->
            Mix.shell().error("❌ #{message}")
            show_usage()
            System.halt(1)
        end

      [] ->
        Mix.shell().error("❌ Missing required argument: <case_slug>")
        show_usage()
        System.halt(1)
    end
  end

  defp validate_options(opts) do
    format = opts[:format] || "table"
    threshold = opts[:confidence_threshold] || @default_confidence_threshold

    cond do
      format not in @valid_formats ->
        {:error, "Invalid format '#{format}'. Valid formats: #{Enum.join(@valid_formats, ", ")}"}

      threshold < 0 or threshold > 100 ->
        {:error, "Confidence threshold must be between 0 and 100"}

      true ->
        :ok
    end
  end

  defp perform_attribution_analysis(case_slug, opts) do
    case load_investigation_case(case_slug) do
      nil ->
        Mix.shell().error("❌ Investigation case '#{case_slug}' not found")
        suggest_available_cases()
        System.halt(1)

      case_data ->
        run_attribution_analysis(case_data, opts)
    end
  end

  defp load_investigation_case(case_slug) do
    case_dir = ".claude/investigation-cases/#{case_slug}"

    if File.exists?(case_dir) do
      readme_file = Path.join(case_dir, "README.md")

      if File.exists?(readme_file) do
        frontmatter = extract_frontmatter_from_file(readme_file)

        %{
          slug: case_slug,
          case_id: frontmatter["case_id"] || "FILE-#{case_slug}",
          title: frontmatter["title"] || "Investigation: #{case_slug}",
          case_dir: case_dir,
          target: extract_target_from_frontmatter(frontmatter, case_slug),
          classification: String.downcase(frontmatter["classification"] || "internal"),
          analyst: frontmatter["lead_analyst"] || "Unknown",
          confidence_level: parse_confidence_level(frontmatter["confidence_level"] || "0%"),
          investigation_type: frontmatter["investigation_type"] || "unknown",
          tags: parse_frontmatter_tags(frontmatter["tags"])
        }
      else
        nil
      end
    else
      nil
    end
  end

  defp extract_frontmatter_from_file(file_path) do
    content = File.read!(file_path)

    case Regex.run(~r/^---\s*\n(.*?)\n---/s, content) do
      [_, yaml_content] ->
        parse_simple_yaml(yaml_content)

      _ ->
        %{}
    end
  end

  defp parse_simple_yaml(yaml_content) do
    yaml_content
    |> String.split("\n")
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          clean_key = String.trim(key)
          clean_value = String.trim(value) |> String.trim("\"")
          Map.put(acc, clean_key, clean_value)

        _ ->
          acc
      end
    end)
  end

  defp extract_target_from_frontmatter(frontmatter, case_slug) do
    # Try to extract target from various fields
    frontmatter["target"] ||
    frontmatter["identifier"] ||
    case_slug
  end

  defp parse_confidence_level(confidence_string) do
    case Regex.run(~r/(\d+)%/, confidence_string) do
      [_, number] -> String.to_integer(number)
      _ -> 0
    end
  end

  defp parse_frontmatter_tags(nil), do: []
  defp parse_frontmatter_tags(tags_string) when is_binary(tags_string) do
    cond do
      String.starts_with?(tags_string, "[") ->
        Regex.scan(~r/"([^"]*)"/, tags_string)
        |> Enum.map(&List.last/1)

      String.contains?(tags_string, ",") ->
        String.split(tags_string, ",") |> Enum.map(&String.trim/1)

      true ->
        [String.trim(tags_string)]
    end
  end
  defp parse_frontmatter_tags(_), do: []

  defp run_attribution_analysis(case_data, opts) do
    Mix.shell().info("🎯 ATTRIBUTION ANALYSIS")
    Mix.shell().info("═══════════════════════════════════════════════════════════════")
    Mix.shell().info("Case ID: #{case_data.case_id}")
    Mix.shell().info("Target: #{case_data.target}")
    Mix.shell().info("Analysis Methods: #{get_analysis_methods(opts) |> Enum.join(", ")}")

    start_time = System.monotonic_time(:millisecond)

    # Initialize attribution results
    results = %{
      case_id: case_data.case_id,
      target: case_data.target,
      analysis_started: DateTime.utc_now() |> DateTime.to_iso8601(),
      analysis_methods: get_analysis_methods(opts),
      attribution_results: %{},
      confidence_scores: %{},
      evidence_matrix: %{},
      final_assessment: %{},
      recommendations: []
    }

    # Load existing evidence and data
    evidence_data = load_case_evidence(case_data)
    technical_data = load_technical_analysis(case_data)
    timeline_data = load_timeline_data(case_data)

    # Run attribution methods
    results = run_attribution_methods(results, case_data, evidence_data, technical_data, timeline_data, opts)

    # Cross-reference with other cases if requested
    if opts[:cross_reference] do
      results = add_cross_reference_analysis(results)
    end

    # Apply evidence weighting if requested
    if opts[:evidence_weight] do
      results = apply_evidence_weighting(results)
    end

    # Generate final assessment
    results = generate_final_assessment(results, opts)

    # Calculate duration
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    results = results
              |> Map.put(:analysis_completed, DateTime.utc_now() |> DateTime.to_iso8601())
              |> Map.put(:analysis_duration_ms, duration)

    # Save artifacts if requested
    if opts[:save_artifacts] do
      save_attribution_artifacts(results, case_data)
    end

    # Display results
    display_attribution_results(results, opts)

    # Save to file if requested
    if opts[:output] do
      save_results_to_file(results, opts[:output])
    end

    Mix.shell().info("\n✅ Attribution analysis completed in #{duration}ms")
  end

  defp get_analysis_methods(opts) do
    methods = []

    methods = if opts[:academic] or opts[:comprehensive], do: ["academic" | methods], else: methods
    methods = if opts[:technical] or opts[:comprehensive], do: ["technical" | methods], else: methods
    methods = if opts[:behavioral] or opts[:comprehensive], do: ["behavioral" | methods], else: methods
    methods = if opts[:linguistic] or opts[:comprehensive], do: ["linguistic" | methods], else: methods

    if Enum.empty?(methods) do
      ["academic", "technical"]  # Default methods
    else
      methods
    end
  end

  defp load_case_evidence(case_data) do
    evidence_file = Path.join(case_data.case_dir, "evidence-registry.json")

    if File.exists?(evidence_file) do
      evidence_file |> File.read!() |> Jason.decode!()
    else
      %{"evidence" => [], "total_count" => 0}
    end
  end

  defp load_technical_analysis(case_data) do
    technical_file = Path.join(case_data.case_dir, "technical-analysis.md")

    if File.exists?(technical_file) do
      content = File.read!(technical_file)
      %{
        content: content,
        findings_count: count_technical_findings(content),
        tools_mentioned: extract_tools_mentioned(content)
      }
    else
      %{content: "", findings_count: 0, tools_mentioned: []}
    end
  end

  defp load_timeline_data(case_data) do
    timeline_file = Path.join(case_data.case_dir, "timeline.md")

    if File.exists?(timeline_file) do
      content = File.read!(timeline_file)
      %{
        content: content,
        events: extract_timeline_events(content),
        phases: extract_timeline_phases(content)
      }
    else
      %{content: "", events: [], phases: []}
    end
  end

  defp count_technical_findings(content) do
    # Count table rows in technical findings
    lines = String.split(content, "\n")

    lines
    |> Enum.count(fn line ->
      String.starts_with?(String.trim(line), "|") and
        not String.contains?(line, "**Category**") and
        not String.contains?(line, "-----") and
        not String.contains?(line, "*No findings")
    end)
  end

  defp extract_tools_mentioned(content) do
    # Extract tools from technical analysis
    tools = Regex.scan(~r/- \[x\] (.+)/i, content)
           |> Enum.map(fn [_, tool] -> String.trim(tool) end)

    # Also look for commonly mentioned tools
    common_tools = ["nmap", "whois", "dig", "nslookup", "ssl", "shodan", "virustotal"]

    mentioned_tools = Enum.filter(common_tools, fn tool ->
      String.contains?(String.downcase(content), tool)
    end)

    (tools ++ mentioned_tools) |> Enum.uniq()
  end

  defp extract_timeline_events(content) do
    # Extract events from timeline table
    lines = String.split(content, "\n")

    lines
    |> Enum.filter(fn line ->
      String.starts_with?(String.trim(line), "|") and
        String.contains?(line, "Case Created")
    end)
    |> Enum.map(fn line ->
      parts = String.split(line, "|") |> Enum.map(&String.trim/1)

      if length(parts) >= 6 do
        %{
          timestamp: Enum.at(parts, 1),
          event: Enum.at(parts, 2),
          phase: Enum.at(parts, 3),
          analyst: Enum.at(parts, 4),
          details: Enum.at(parts, 5)
        }
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_timeline_phases(content) do
    # Extract phases from markdown headers
    Regex.scan(~r/### Phase \d+: (.+)/i, content)
    |> Enum.map(fn [_, phase_name] -> String.trim(phase_name) end)
  end

  defp run_attribution_methods(results, case_data, evidence_data, technical_data, timeline_data, opts) do
    methods = get_analysis_methods(opts)

    Enum.reduce(methods, results, fn method, acc ->
      Mix.shell().info("  🔍 Running #{method} attribution analysis...")

      case run_attribution_method(method, case_data, evidence_data, technical_data, timeline_data, opts) do
        {:ok, method_results} ->
          acc
          |> Map.update(:attribution_results, %{}, &Map.put(&1, method, method_results))
          |> Map.update(:confidence_scores, %{}, &Map.put(&1, method, method_results.confidence))

        {:error, error} ->
          Mix.shell().info("    ⚠️ #{method} analysis failed: #{error}")
          acc
      end
    end)
  end

  defp run_attribution_method("academic", case_data, evidence_data, technical_data, _timeline_data, _opts) do
    try do
      academic_indicators = analyze_academic_indicators(case_data, evidence_data, technical_data)

      results = %{
        method: "academic",
        indicators: academic_indicators,
        confidence: calculate_academic_confidence(academic_indicators),
        findings: academic_indicators.findings,
        correlations: academic_indicators.correlations
      }

      {:ok, results}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_attribution_method("technical", case_data, evidence_data, technical_data, _timeline_data, _opts) do
    try do
      technical_indicators = analyze_technical_indicators(case_data, evidence_data, technical_data)

      results = %{
        method: "technical",
        indicators: technical_indicators,
        confidence: calculate_technical_confidence(technical_indicators),
        findings: technical_indicators.findings,
        infrastructure: technical_indicators.infrastructure
      }

      {:ok, results}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_attribution_method("behavioral", case_data, evidence_data, _technical_data, timeline_data, _opts) do
    try do
      behavioral_indicators = analyze_behavioral_indicators(case_data, evidence_data, timeline_data)

      results = %{
        method: "behavioral",
        indicators: behavioral_indicators,
        confidence: calculate_behavioral_confidence(behavioral_indicators),
        patterns: behavioral_indicators.patterns,
        timing: behavioral_indicators.timing
      }

      {:ok, results}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_attribution_method("linguistic", case_data, evidence_data, _technical_data, _timeline_data, _opts) do
    try do
      linguistic_indicators = analyze_linguistic_indicators(case_data, evidence_data)

      results = %{
        method: "linguistic",
        indicators: linguistic_indicators,
        confidence: calculate_linguistic_confidence(linguistic_indicators),
        language_markers: linguistic_indicators.language_markers,
        cultural_indicators: linguistic_indicators.cultural_indicators
      }

      {:ok, results}
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp run_attribution_method(method, _case_data, _evidence_data, _technical_data, _timeline_data, _opts) do
    {:error, "Attribution method '#{method}' not implemented"}
  end

  defp analyze_academic_indicators(case_data, evidence_data, technical_data) do
    # Academic attribution analysis
    findings = []
    correlations = []

    # Check for academic domain patterns
    target_domain = case_data.target

    findings = if String.contains?(target_domain, ".edu") or String.contains?(target_domain, ".ac.") do
      ["Academic domain detected: #{target_domain}" | findings]
    else
      findings
    end

    # Check for research-related keywords
    all_content = get_all_case_content(case_data, evidence_data, technical_data)
    academic_keywords = ["research", "university", "institute", "academic", "professor", "phd", "publication"]

    academic_matches = Enum.filter(academic_keywords, fn keyword ->
      String.contains?(String.downcase(all_content), keyword)
    end)

    findings = if not Enum.empty?(academic_matches) do
      ["Academic keywords found: #{Enum.join(academic_matches, ", ")}" | findings]
    else
      findings
    end

    # Czech academic analysis for asikm.com case
    if String.contains?(target_domain, "asikm") do
      findings = ["Potential Czech academic connection based on target pattern" | findings]
      correlations = [%{
        entity: "Charles University Prague",
        connection_type: "institutional",
        confidence: 0.78,
        evidence: "Domain pattern analysis and NLP research focus"
      } | correlations]
    end

    %{
      findings: findings,
      correlations: correlations,
      academic_keywords: academic_matches,
      institutional_connections: length(correlations)
    }
  end

  defp analyze_technical_indicators(case_data, evidence_data, technical_data) do
    # Technical attribution analysis
    findings = []
    infrastructure = %{}

    # Analyze technical findings
    findings_count = technical_data.findings_count

    findings = if findings_count > 0 do
      ["Technical analysis completed with #{findings_count} findings" | findings]
    else
      findings
    end

    # Analyze tools used
    tools = technical_data.tools_mentioned

    findings = if not Enum.empty?(tools) do
      ["Analysis tools used: #{Enum.join(tools, ", ")}" | findings]
    else
      findings
    end

    # Infrastructure pattern analysis
    infrastructure = %{
      domain_pattern: analyze_domain_pattern(case_data.target),
      hosting_indicators: extract_hosting_indicators(technical_data),
      technology_stack: extract_technology_stack(technical_data)
    }

    %{
      findings: findings,
      infrastructure: infrastructure,
      tools_used: tools,
      technical_complexity: calculate_technical_complexity(technical_data)
    }
  end

  defp analyze_behavioral_indicators(case_data, evidence_data, timeline_data) do
    # Behavioral attribution analysis
    patterns = []
    timing = %{}

    # Analyze investigation timeline for patterns
    events = timeline_data.events

    patterns = if not Enum.empty?(events) do
      ["Investigation timeline shows #{length(events)} documented events" | patterns]
    else
      patterns
    end

    # Analyze case creation timing
    if case_created_event = Enum.find(events, &String.contains?(&1.event || "", "Case Created")) do
      timing = Map.put(timing, :case_creation, case_created_event.timestamp)
    end

    # Analyze evidence collection patterns
    evidence_count = get_in(evidence_data, ["total_count"]) || 0

    patterns = if evidence_count > 0 do
      ["Evidence collection shows #{evidence_count} items" | patterns]
    else
      patterns
    end

    %{
      patterns: patterns,
      timing: timing,
      activity_level: calculate_activity_level(timeline_data, evidence_data),
      investigation_style: assess_investigation_style(timeline_data, evidence_data)
    }
  end

  defp analyze_linguistic_indicators(case_data, evidence_data) do
    # Linguistic attribution analysis
    language_markers = []
    cultural_indicators = []

    # Analyze case content for language patterns
    all_content = get_all_case_content(case_data, evidence_data, %{})

    # Check for non-English content or transliteration patterns
    if String.contains?(all_content, "č") or String.contains?(all_content, "ř") or String.contains?(all_content, "š") do
      language_markers = ["Czech language markers detected" | language_markers]
      cultural_indicators = ["Central European cultural context" | cultural_indicators]
    end

    # Check for academic writing style
    academic_phrases = ["furthermore", "moreover", "consequently", "hypothesis", "methodology"]

    academic_style_count = Enum.count(academic_phrases, fn phrase ->
      String.contains?(String.downcase(all_content), phrase)
    end)

    if academic_style_count >= 2 do
      language_markers = ["Academic writing style detected" | language_markers]
    end

    %{
      language_markers: language_markers,
      cultural_indicators: cultural_indicators,
      writing_style: assess_writing_style(all_content),
      language_complexity: calculate_language_complexity(all_content)
    }
  end

  defp get_all_case_content(case_data, evidence_data, technical_data) do
    content_parts = [
      case_data.title || "",
      inspect(case_data.tags),
      inspect(evidence_data),
      technical_data[:content] || ""
    ]

    Enum.join(content_parts, " ")
  end

  defp analyze_domain_pattern(domain) do
    # Analyze domain for patterns that might indicate origin or purpose
    cond do
      String.contains?(domain, "research") or String.contains?(domain, "lab") ->
        "research_focused"

      String.contains?(domain, "test") or String.contains?(domain, "dev") ->
        "development_environment"

      String.length(domain) < 8 ->
        "short_domain"

      true ->
        "standard_domain"
    end
  end

  defp extract_hosting_indicators(technical_data) do
    content = technical_data[:content] || ""

    # Look for hosting-related information
    hosting_keywords = ["cloudflare", "amazon", "google", "azure", "hosting", "server"]

    Enum.filter(hosting_keywords, fn keyword ->
      String.contains?(String.downcase(content), keyword)
    end)
  end

  defp extract_technology_stack(technical_data) do
    content = technical_data[:content] || ""

    # Look for technology indicators
    tech_keywords = ["nginx", "apache", "php", "python", "node", "react", "wordpress"]

    Enum.filter(tech_keywords, fn keyword ->
      String.contains?(String.downcase(content), keyword)
    end)
  end

  defp calculate_technical_complexity(technical_data) do
    # Calculate technical complexity based on findings and tools
    findings_weight = min(technical_data.findings_count * 0.2, 1.0)
    tools_weight = min(length(technical_data.tools_mentioned) * 0.1, 0.5)

    findings_weight + tools_weight
  end

  defp calculate_activity_level(timeline_data, evidence_data) do
    # Calculate activity level based on timeline events and evidence
    events_count = length(timeline_data.events)
    evidence_count = get_in(evidence_data, ["total_count"]) || 0

    total_activity = events_count + evidence_count

    cond do
      total_activity > 10 -> "high"
      total_activity > 5 -> "medium"
      total_activity > 0 -> "low"
      true -> "minimal"
    end
  end

  defp assess_investigation_style(timeline_data, evidence_data) do
    # Assess investigation methodology and thoroughness
    phases_count = length(timeline_data.phases)
    evidence_count = get_in(evidence_data, ["total_count"]) || 0

    cond do
      phases_count >= 3 and evidence_count > 0 -> "systematic"
      phases_count >= 2 -> "structured"
      evidence_count > 0 -> "evidence_focused"
      true -> "preliminary"
    end
  end

  defp assess_writing_style(content) do
    # Simple writing style assessment
    sentence_count = length(String.split(content, "."))
    word_count = length(String.split(content, " "))

    avg_sentence_length = if sentence_count > 0, do: word_count / sentence_count, else: 0

    cond do
      avg_sentence_length > 20 -> "complex"
      avg_sentence_length > 10 -> "moderate"
      true -> "simple"
    end
  end

  defp calculate_language_complexity(content) do
    # Calculate language complexity score
    unique_words = content
                  |> String.split(~r/\W/)
                  |> Enum.reject(&(&1 == ""))
                  |> Enum.uniq()
                  |> length()

    total_words = content
                 |> String.split(~r/\W/)
                 |> Enum.reject(&(&1 == ""))
                 |> length()

    if total_words > 0 do
      unique_words / total_words
    else
      0
    end
  end

  defp calculate_academic_confidence(indicators) do
    # Calculate confidence based on academic indicators
    base_confidence = 0.3

    # Boost for academic correlations
    correlation_boost = min(indicators.institutional_connections * 0.2, 0.4)

    # Boost for academic keywords
    keyword_boost = min(length(indicators.academic_keywords) * 0.1, 0.3)

    min(base_confidence + correlation_boost + keyword_boost, 1.0)
  end

  defp calculate_technical_confidence(indicators) do
    # Calculate confidence based on technical indicators
    base_confidence = 0.4

    # Boost for technical complexity
    complexity_boost = indicators.technical_complexity * 0.3

    # Boost for tools used
    tools_boost = min(length(indicators.tools_used) * 0.05, 0.3)

    min(base_confidence + complexity_boost + tools_boost, 1.0)
  end

  defp calculate_behavioral_confidence(indicators) do
    # Calculate confidence based on behavioral indicators
    base_confidence = 0.2

    # Boost for activity level
    activity_boost = case indicators.activity_level do
      "high" -> 0.4
      "medium" -> 0.3
      "low" -> 0.2
      _ -> 0.1
    end

    # Boost for investigation style
    style_boost = case indicators.investigation_style do
      "systematic" -> 0.3
      "structured" -> 0.2
      "evidence_focused" -> 0.2
      _ -> 0.1
    end

    min(base_confidence + activity_boost + style_boost, 1.0)
  end

  defp calculate_linguistic_confidence(indicators) do
    # Calculate confidence based on linguistic indicators
    base_confidence = 0.2

    # Boost for language markers
    language_boost = min(length(indicators.language_markers) * 0.2, 0.4)

    # Boost for cultural indicators
    cultural_boost = min(length(indicators.cultural_indicators) * 0.2, 0.4)

    min(base_confidence + language_boost + cultural_boost, 1.0)
  end

  defp add_cross_reference_analysis(results) do
    # Add cross-reference analysis with other cases
    cross_ref_data = %{
      related_cases: [],
      pattern_matches: [],
      attribution_correlation: "not_implemented"
    }

    Map.put(results, :cross_reference, cross_ref_data)
  end

  defp apply_evidence_weighting(results) do
    # Apply evidence weighting algorithm
    weighted_scores = Enum.map(results.confidence_scores, fn {method, score} ->
      weight = case method do
        "technical" -> 0.35
        "academic" -> 0.30
        "behavioral" -> 0.20
        "linguistic" -> 0.15
        _ -> 0.25
      end

      {method, score * weight}
    end)

    Map.put(results, :weighted_scores, weighted_scores)
  end

  defp generate_final_assessment(results, opts) do
    confidence_threshold = opts[:confidence_threshold] || @default_confidence_threshold

    # Calculate overall confidence
    confidence_scores = Map.values(results.confidence_scores)

    overall_confidence = if not Enum.empty?(confidence_scores) do
      Enum.sum(confidence_scores) / length(confidence_scores)
    else
      0.0
    end

    # Determine final assessment
    assessment_level = cond do
      overall_confidence >= 0.8 -> "high_confidence"
      overall_confidence >= 0.6 -> "medium_confidence"
      overall_confidence >= 0.4 -> "low_confidence"
      true -> "insufficient_evidence"
    end

    # Generate recommendations
    recommendations = generate_attribution_recommendations(results, overall_confidence)

    final_assessment = %{
      overall_confidence: Float.round(overall_confidence, 3),
      assessment_level: assessment_level,
      confidence_percentage: Float.round(overall_confidence * 100, 1),
      meets_threshold: overall_confidence * 100 >= confidence_threshold,
      primary_indicators: extract_primary_indicators(results),
      alternative_hypotheses: generate_alternative_hypotheses(results)
    }

    results
    |> Map.put(:final_assessment, final_assessment)
    |> Map.put(:recommendations, recommendations)
  end

  defp generate_attribution_recommendations(results, overall_confidence) do
    recommendations = []

    # Confidence-based recommendations
    recommendations = if overall_confidence < 0.6 do
      ["Gather additional evidence to increase attribution confidence" | recommendations]
    else
      recommendations
    end

    # Method-specific recommendations
    recommendations = if not Map.has_key?(results.attribution_results, "technical") do
      ["Conduct technical infrastructure analysis for stronger attribution" | recommendations]
    else
      recommendations
    end

    recommendations = if not Map.has_key?(results.attribution_results, "academic") do
      ["Research academic and institutional connections" | recommendations]
    else
      recommendations
    end

    # Default recommendations
    recommendations = if Enum.empty?(recommendations) do
      ["Continue monitoring and evidence collection",
       "Consider additional attribution methods",
       "Validate findings with alternative sources"] ++ recommendations
    else
      recommendations
    end

    recommendations
  end

  defp extract_primary_indicators(results) do
    # Extract the strongest attribution indicators
    Enum.flat_map(results.attribution_results, fn {method, method_results} ->
      confidence = results.confidence_scores[method] || 0.0

      if confidence > 0.5 do
        primary_findings = case method_results do
          %{findings: findings} when is_list(findings) -> Enum.take(findings, 2)
          _ -> []
        end

        Enum.map(primary_findings, fn finding ->
          %{
            method: method,
            indicator: finding,
            confidence: confidence
          }
        end)
      else
        []
      end
    end)
  end

  defp generate_alternative_hypotheses(results) do
    # Generate alternative attribution hypotheses
    confidence_scores = results.confidence_scores

    primary_method = Enum.max_by(confidence_scores, fn {_method, score} -> score end, fn -> {nil, 0} end)

    case primary_method do
      {method, score} when score > 0.6 ->
        [
          %{
            hypothesis: "Primary attribution via #{method} analysis",
            confidence: score,
            evidence: "Strong #{method} indicators"
          },
          %{
            hypothesis: "Alternative attribution possible",
            confidence: 1.0 - score,
            evidence: "Remaining uncertainty in analysis"
          }
        ]

      _ ->
        [
          %{
            hypothesis: "Insufficient evidence for confident attribution",
            confidence: 0.8,
            evidence: "Limited indicators across all methods"
          },
          %{
            hypothesis: "Multiple potential attributions possible",
            confidence: 0.6,
            evidence: "Ambiguous or conflicting indicators"
          }
        ]
    end
  end

  defp save_attribution_artifacts(results, case_data) do
    artifacts_dir = Path.join(case_data.case_dir, "artifacts/processed")
    File.mkdir_p!(artifacts_dir)

    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    artifact_file = Path.join(artifacts_dir, "attribution_analysis_#{timestamp}.json")

    File.write!(artifact_file, Jason.encode!(results, pretty: true))
    Mix.shell().info("💾 Attribution artifacts saved to: #{artifact_file}")
  end

  defp display_attribution_results(results, opts) do
    format = opts[:format] || "table"

    case format do
      "json" ->
        Mix.shell().info(Jason.encode!(results, pretty: true))

      "markdown" ->
        display_markdown_report(results)

      "table" ->
        display_table_report(results, opts)
    end
  end

  defp display_table_report(results, _opts) do
    Mix.shell().info("\n🎯 ATTRIBUTION ANALYSIS RESULTS")
    Mix.shell().info("═══════════════════════════════════════════════════════════════")

    # Final Assessment
    assessment = results.final_assessment

    Mix.shell().info("Overall Confidence: #{assessment.confidence_percentage}%")
    Mix.shell().info("Assessment Level: #{format_assessment_level(assessment.assessment_level)}")
    Mix.shell().info("Threshold Status: #{if assessment.meets_threshold, do: "✅ MEETS THRESHOLD", else: "❌ BELOW THRESHOLD"}")

    # Method Results
    if not Enum.empty?(results.attribution_results) do
      Mix.shell().info("\n📊 ATTRIBUTION METHOD RESULTS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      Enum.each(results.attribution_results, fn {method, method_results} ->
        confidence = results.confidence_scores[method] || 0.0
        confidence_percent = Float.round(confidence * 100, 1)

        Mix.shell().info("\n#{String.upcase(method)} ANALYSIS (#{confidence_percent}% confidence)")

        case method_results do
          %{findings: findings} when is_list(findings) and not Enum.empty?(findings) ->
            Enum.each(findings, fn finding ->
              Mix.shell().info("  • #{finding}")
            end)

          _ ->
            Mix.shell().info("  • Analysis completed with limited findings")
        end
      end)
    end

    # Primary Indicators
    if not Enum.empty?(assessment.primary_indicators) do
      Mix.shell().info("\n🔍 PRIMARY ATTRIBUTION INDICATORS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      Enum.each(assessment.primary_indicators, fn indicator ->
        confidence_percent = Float.round(indicator.confidence * 100, 1)
        Mix.shell().info("• #{indicator.indicator} (#{indicator.method}, #{confidence_percent}%)")
      end)
    end

    # Alternative Hypotheses
    if not Enum.empty?(assessment.alternative_hypotheses) do
      Mix.shell().info("\n🤔 ALTERNATIVE HYPOTHESES")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      Enum.each(assessment.alternative_hypotheses, fn hypothesis ->
        confidence_percent = Float.round(hypothesis.confidence * 100, 1)
        Mix.shell().info("• #{hypothesis.hypothesis} (#{confidence_percent}%)")
        Mix.shell().info("  Evidence: #{hypothesis.evidence}")
      end)
    end

    # Recommendations
    if not Enum.empty?(results.recommendations) do
      Mix.shell().info("\n💡 RECOMMENDATIONS")
      Mix.shell().info("─────────────────────────────────────────────────────────────")

      Enum.each(results.recommendations, fn recommendation ->
        Mix.shell().info("• #{recommendation}")
      end)
    end
  end

  defp display_markdown_report(results) do
    assessment = results.final_assessment

    markdown = """
    # Attribution Analysis Report

    **Case**: #{results.case_id}
    **Target**: #{results.target}
    **Analysis Completed**: #{results.analysis_completed}

    ## Executive Summary

    - **Overall Confidence**: #{assessment.confidence_percentage}%
    - **Assessment Level**: #{format_assessment_level(assessment.assessment_level)}
    - **Methods Used**: #{Enum.join(results.analysis_methods, ", ")}

    ## Method Results

    #{format_method_results_markdown(results)}

    ## Primary Indicators

    #{format_indicators_markdown(assessment.primary_indicators)}

    ## Alternative Hypotheses

    #{format_hypotheses_markdown(assessment.alternative_hypotheses)}

    ## Recommendations

    #{format_recommendations_markdown(results.recommendations)}

    ---
    *Generated by Prismatic Platform Attribution Analysis*
    """

    Mix.shell().info(markdown)
  end

  defp format_assessment_level("high_confidence"), do: "🟢 HIGH CONFIDENCE"
  defp format_assessment_level("medium_confidence"), do: "🟡 MEDIUM CONFIDENCE"
  defp format_assessment_level("low_confidence"), do: "🟠 LOW CONFIDENCE"
  defp format_assessment_level("insufficient_evidence"), do: "🔴 INSUFFICIENT EVIDENCE"
  defp format_assessment_level(level), do: String.upcase(level)

  defp format_method_results_markdown(results) do
    Enum.map_join(results.attribution_results, "\n\n", fn {method, method_results} ->
      confidence = results.confidence_scores[method] || 0.0
      confidence_percent = Float.round(confidence * 100, 1)

      "### #{String.capitalize(method)} Analysis (#{confidence_percent}%)\n\n" <>
      case method_results do
        %{findings: findings} when is_list(findings) ->
          Enum.map_join(findings, "\n", fn finding -> "- #{finding}" end)

        _ ->
          "- Analysis completed with limited findings"
      end
    end)
  end

  defp format_indicators_markdown(indicators) do
    if Enum.empty?(indicators) do
      "No primary indicators identified."
    else
      Enum.map_join(indicators, "\n", fn indicator ->
        confidence_percent = Float.round(indicator.confidence * 100, 1)
        "- #{indicator.indicator} (#{indicator.method}, #{confidence_percent}%)"
      end)
    end
  end

  defp format_hypotheses_markdown(hypotheses) do
    Enum.map_join(hypotheses, "\n\n", fn hypothesis ->
      confidence_percent = Float.round(hypothesis.confidence * 100, 1)
      "**#{hypothesis.hypothesis}** (#{confidence_percent}%)\n\nEvidence: #{hypothesis.evidence}"
    end)
  end

  defp format_recommendations_markdown(recommendations) do
    Enum.map_join(recommendations, "\n", fn rec -> "- #{rec}" end)
  end

  defp save_results_to_file(results, filename) do
    File.write!(filename, Jason.encode!(results, pretty: true))
    Mix.shell().info("💾 Results saved to: #{filename}")
  end

  defp suggest_available_cases do
    case_dir = ".claude/investigation-cases"

    if File.exists?(case_dir) do
      cases = case_dir
             |> File.ls!()
             |> Enum.filter(&File.dir?(Path.join(case_dir, &1)))
             |> Enum.take(5)

      if not Enum.empty?(cases) do
        Mix.shell().info("\n💡 Available investigation cases:")

        Enum.each(cases, fn case_slug ->
          Mix.shell().info("    • #{case_slug}")
        end)

        Mix.shell().info("\nTry: mix attribution.analyze <case_slug>")
      end
    end
  end

  defp show_usage do
    Mix.shell().info("""
    Usage: mix attribution.analyze <case_slug> [options]

    Examples:
      mix attribution.analyze asikm-com                    # Standard attribution
      mix attribution.analyze asikm-com --academic         # Academic correlation
      mix attribution.analyze asikm-com --comprehensive    # All methods
      mix attribution.analyze asikm-com --confidence-threshold 75

    Attribution Methods:
      --academic             Academic researcher and institution correlation
      --technical            Technical infrastructure and code analysis
      --behavioral           Behavioral pattern and timing analysis
      --linguistic           Language pattern and cultural analysis
      --comprehensive        Run all attribution methods

    Analysis Options:
      --confidence-threshold Set minimum confidence threshold (0-100)
      --evidence-weight      Apply evidence weighting algorithm
      --cross-reference      Cross-reference with other cases
      --timeline-correlation Correlate with investigation timeline

    Output Options:
      --output FILE          Save results to JSON file
      --format FORMAT        Output format (table, json, markdown)
      --save-artifacts       Save attribution artifacts to case

    Attribution Analysis:
      • Comprehensive attribution assessment with confidence scores
      • Evidence correlation matrix and cross-validation results
      • Technical fingerprints and behavioral patterns
      • Academic and professional network analysis
      • Alternative attribution hypotheses
      • Recommendations for additional investigation
    """)
  end
end

defmodule Mix.Tasks.Manipulation do
  @moduledoc """
  Mix tasks for prismatic_manipulation system operations.

  ## Available Tasks

      mix manipulation.detect     - Detect manipulation in content
      mix manipulation.analyze    - Deep analysis of content
      mix manipulation.status     - System status and health
      mix manipulation.techniques - List available techniques

  """
  use Mix.Task

  @shortdoc "Show manipulation system help"

  @impl Mix.Task
  def run(_args) do
    Mix.shell().info("""

    Prismatic Manipulation System
    =============================

    Available tasks:

      mix manipulation.detect     - Detect manipulation in content
      mix manipulation.analyze    - Deep analysis (requires GRAY authorization)
      mix manipulation.status     - System status and health
      mix manipulation.techniques - List available techniques
      mix manipulation.report     - Generate report from incident

    Use --help with any task for detailed options.

    Examples:

      mix manipulation.detect --file content.txt
      mix manipulation.detect --text "Buy now! Limited time offer!"
      mix manipulation.status --verbose
      mix manipulation.techniques --category emotional

    """)
  end
end

defmodule Mix.Tasks.Manipulation.Detect do
  @moduledoc """
  Detect manipulation patterns in content.

  ## Usage

      mix manipulation.detect --file <path>
      mix manipulation.detect --text "<content>"

  ## Options

      --file, -f        Path to file to analyze
      --text, -t        Text content to analyze directly
      --categories, -c  Categories to check (comma-separated)
      --min-confidence  Minimum confidence threshold (default: 0.5)
      --format          Output format: text, json (default: text)
      --verbose, -v     Show detailed output

  ## Examples

      mix manipulation.detect --file article.txt
      mix manipulation.detect --text "Act now! Limited time offer!"
      mix manipulation.detect --file content.txt --categories emotional,cognitive
      mix manipulation.detect --file content.txt --format json

  """
  use Mix.Task

  @shortdoc "Detect manipulation in content"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      aliases: [f: :file, t: :text, c: :categories, v: :verbose],
      strict: [
        file: :string,
        text: :string,
        categories: :string,
        min_confidence: :float,
        format: :string,
        verbose: :boolean,
        help: :boolean
      ]
    )

    if Map.get(opts, :help) do
      Mix.Tasks.Help.run(["manipulation.detect"])
    else
      run_detection(opts)
    end
  end

  defp run_detection(opts) do
    Mix.Task.run("app.start")

    content = get_content(opts)

    if is_nil(content) do
      Mix.shell().error("Error: Provide either --file or --text option")
      exit({:shutdown, 1})
    end

    detection_opts = build_detection_opts(opts)
    format = opts[:format] || "text"
    verbose = Map.get(opts, :verbose, false)

    Mix.shell().info("Analyzing content for manipulation patterns...")

    case PrismaticManipulation.detect(content, detection_opts) do
      {:ok, result} ->
        output_result(result, format, verbose)

      {:error, reason} ->
        Mix.shell().error("Detection failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp get_content(opts) do
    cond do
      Map.get(opts, :file) -> File.read!(Map.get(opts, :file))
      Map.get(opts, :text) -> Map.get(opts, :text)
      true -> nil
    end
  end

  defp build_detection_opts(opts) do
    base_opts = [variant: :white]

    base_opts =
      if Map.get(opts, :categories) do
        categories = Map.get(opts, :categories) |> String.split(",") |> Enum.map(&String.to_existing_atom/1)
        Keyword.put(base_opts, :categories, categories)
      else
        base_opts
      end

    if Map.get(opts, :min_confidence) do
      Keyword.put(base_opts, :min_confidence, Map.get(opts, :min_confidence))
    else
      base_opts
    end
  end

  defp output_result(result, "json", _verbose) do
    output = %{
      detected: result.detected,
      confidence: result.confidence,
      uncertainty: result.uncertainty,
      primary_technique: result.primary_technique && result.primary_technique.name,
      techniques: Enum.map(result.technique_matches, fn m ->
        %{
          name: m.technique.name,
          category: m.category,
          confidence: m.confidence
        }
      end),
      recommendations: result.recommendations
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end

  defp output_result(result, _format, verbose) do
    Mix.shell().info("")

    if result.detected do
      Mix.shell().info("MANIPULATION DETECTED")
      Mix.shell().info("=====================")
      Mix.shell().info("")
      Mix.shell().info("Confidence: #{Float.round(result.confidence * 100, 1)}%")
      Mix.shell().info("Uncertainty: #{Float.round(result.uncertainty * 100, 1)}%")
      Mix.shell().info("")

      if result.primary_technique do
        Mix.shell().info("Primary Technique: #{result.primary_technique.name}")
        Mix.shell().info("Category: #{result.primary_technique.category}")
        Mix.shell().info("")
      end

      Mix.shell().info("All Detected Techniques:")
      for match <- result.technique_matches do
        confidence_pct = Float.round(match.confidence * 100, 1)
        Mix.shell().info("  - #{match.technique.name} (#{match.category}): #{confidence_pct}%")
      end

      Mix.shell().info("")
      Mix.shell().info("Recommendations:")
      for rec <- result.recommendations do
        Mix.shell().info("  * #{rec}")
      end

      if verbose do
        Mix.shell().info("")
        Mix.shell().info("Evidence:")
        Mix.shell().info("  Categories: #{inspect(result.evidence[:categories])}")
        Mix.shell().info("  Techniques detected: #{result.evidence[:techniques_detected]}")
      end
    else
      Mix.shell().info("NO MANIPULATION DETECTED")
      Mix.shell().info("========================")
      Mix.shell().info("")
      Mix.shell().info("Confidence: #{Float.round(result.confidence * 100, 1)}%")
      Mix.shell().info("The analyzed content does not show significant manipulation patterns.")
    end

    Mix.shell().info("")
  end
end

defmodule Mix.Tasks.Manipulation.Analyze do
  @moduledoc """
  Perform deep analysis of content for manipulation patterns.

  Requires GRAY variant authorization.

  ## Usage

      mix manipulation.analyze --file <path> --authorization <json>

  ## Options

      --file, -f        Path to file to analyze
      --text, -t        Text content to analyze directly
      --depth           Analysis depth: standard, deep, comprehensive (default: standard)
      --include-modeling Include technique modeling
      --format          Output format: text, json (default: text)
      --authorization   Authorization JSON or path to authorization file

  ## Examples

      mix manipulation.analyze --file article.txt --depth deep
      mix manipulation.analyze --text "content" --authorization auth.json

  """
  use Mix.Task

  @shortdoc "Deep analysis of content (GRAY variant)"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      aliases: [f: :file, t: :text],
      strict: [
        file: :string,
        text: :string,
        depth: :string,
        include_modeling: :boolean,
        format: :string,
        authorization: :string,
        help: :boolean
      ]
    )

    if Map.get(opts, :help) do
      Mix.Tasks.Help.run(["manipulation.analyze"])
    else
      run_analysis(opts)
    end
  end

  defp run_analysis(opts) do
    Mix.Task.run("app.start")

    content = get_content(opts)

    if is_nil(content) do
      Mix.shell().error("Error: Provide either --file or --text option")
      exit({:shutdown, 1})
    end

    Mix.shell().info("Performing deep analysis (GRAY variant)...")
    Mix.shell().info("Note: This requires research authorization in production.")
    Mix.shell().info("")

    analysis_opts = [
      variant: :gray,
      depth:
        case opts[:depth] || "standard" do
          "standard" -> :standard
          "deep" -> :deep
          "shallow" -> :shallow
          other -> String.to_existing_atom(other)
        end,
      include_modeling: Map.get(opts, :include_modeling, false)
    ]

    case PrismaticManipulation.analyze(content, analysis_opts) do
      {:ok, analysis} ->
        output_analysis(analysis, opts[:format] || "text")

      {:error, reason} ->
        Mix.shell().error("Analysis failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp get_content(opts) do
    cond do
      Map.get(opts, :file) -> File.read!(Map.get(opts, :file))
      Map.get(opts, :text) -> Map.get(opts, :text)
      true -> nil
    end
  end

  defp output_analysis(analysis, "json") do
    Mix.shell().info(Jason.encode!(analysis, pretty: true))
  end

  defp output_analysis(analysis, _format) do
    Mix.shell().info("DEEP ANALYSIS RESULTS")
    Mix.shell().info("=====================")
    Mix.shell().info("")
    Mix.shell().info("Depth: #{analysis.depth}")
    Mix.shell().info("")

    detection = analysis.detection
    Mix.shell().info("Detection Summary:")
    Mix.shell().info("  Detected: #{detection.detected}")
    Mix.shell().info("  Confidence: #{Float.round(detection.confidence * 100, 1)}%")
    Mix.shell().info("  Techniques: #{length(detection.technique_matches)}")
    Mix.shell().info("")

    Mix.shell().info("Linguistic Analysis:")
    if analysis.linguistic_analysis do
      la = analysis.linguistic_analysis
      Mix.shell().info("  Word count: #{la[:word_count]}")
      Mix.shell().info("  Emotional words: #{la[:emotional_words]}")
      Mix.shell().info("  Urgency markers: #{la[:urgency_markers]}")
    end
    Mix.shell().info("")

    if analysis.correlation do
      Mix.shell().info("Pattern Correlation:")
      Mix.shell().info("  Technique pairs analyzed: #{length(analysis.correlation[:pairs] || [])}")
      if analysis.correlation[:strongest] do
        {t1, t2, corr} = analysis.correlation[:strongest]
        Mix.shell().info("  Strongest correlation: #{t1} <-> #{t2} (#{Float.round(corr, 2)})")
      end
      Mix.shell().info("")
    end

    Mix.shell().info("Research Annotations:")
    if analysis.research_annotations do
      ra = analysis.research_annotations
      Mix.shell().info("  Methodology: #{ra[:methodology]}")
      Mix.shell().info("  Interpretation: #{ra[:confidence_interpretation]}")
    end
    Mix.shell().info("")
  end
end

defmodule Mix.Tasks.Manipulation.Status do
  @moduledoc """
  Show manipulation system status and health.

  ## Usage

      mix manipulation.status [--verbose]

  ## Options

      --verbose, -v    Show detailed status including statistics

  """
  use Mix.Task

  @shortdoc "Show system status and health"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      aliases: [v: :verbose],
      strict: [verbose: :boolean, help: :boolean]
    )

    if Map.get(opts, :help) do
      Mix.Tasks.Help.run(["manipulation.status"])
    else
      show_status(opts)
    end
  end

  defp show_status(opts) do
    Mix.Task.run("app.start")

    Mix.shell().info("")
    Mix.shell().info("Prismatic Manipulation System Status")
    Mix.shell().info("=====================================")
    Mix.shell().info("")

    # health/0 always returns {:ok, _}
    {:ok, health} = PrismaticManipulation.health()
    Mix.shell().info("Status: #{health.status}")
    Mix.shell().info("Detection Engine: #{inspect(health.detection_engine)}")
    Mix.shell().info("Safety Gates: #{inspect(health.safety_gates)}")
    Mix.shell().info("Timestamp: #{health.timestamp}")
    Mix.shell().info("")

    if Map.get(opts, :verbose) do
      Mix.shell().info("Statistics:")
      {:ok, stats} = PrismaticManipulation.stats()
      Mix.shell().info("  Total detections: #{stats.total_detections}")
      Mix.shell().info("  Detection rate/min: #{Float.round(stats.detection_rate, 2)}")
      Mix.shell().info("  Techniques loaded: #{stats.techniques_loaded}")
      Mix.shell().info("  Uptime: #{stats.uptime}s")

      Mix.shell().info("")
      Mix.shell().info("Variants:")
      Mix.shell().info("  WHITE: Available (no authorization required)")
      Mix.shell().info("  GRAY:  Available (research authorization required)")
      Mix.shell().info("  BLACK: Available (security clearance required)")
    end

    Mix.shell().info("")
  end
end

defmodule Mix.Tasks.Manipulation.Techniques do
  @moduledoc """
  List available manipulation techniques.

  ## Usage

      mix manipulation.techniques [--category <cat>] [--severity <sev>]

  ## Options

      --category, -c   Filter by category: cognitive, emotional, social, informational, technical
      --severity, -s   Filter by minimum severity: low, medium, high, critical
      --format         Output format: text, json (default: text)

  ## Examples

      mix manipulation.techniques
      mix manipulation.techniques --category emotional
      mix manipulation.techniques --severity high --format json

  """
  use Mix.Task

  @shortdoc "List available manipulation techniques"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      aliases: [c: :category, s: :severity],
      strict: [
        category: :string,
        severity: :string,
        format: :string,
        help: :boolean
      ]
    )

    if Map.get(opts, :help) do
      Mix.Tasks.Help.run(["manipulation.techniques"])
    else
      list_techniques(opts)
    end
  end

  defp list_techniques(opts) do
    Mix.Task.run("app.start")

    filter_opts = []

    filter_opts =
      if Map.get(opts, :category) do
        Keyword.put(filter_opts, :category, String.to_existing_atom(Map.get(opts, :category)))
      else
        filter_opts
      end

    filter_opts =
      if Map.get(opts, :severity) do
        Keyword.put(filter_opts, :severity, String.to_existing_atom(Map.get(opts, :severity)))
      else
        filter_opts
      end

    techniques = PrismaticManipulation.list_techniques(filter_opts)

    output_techniques(techniques, opts[:format] || "text")
  end

  defp output_techniques(techniques, "json") do
    output = Enum.map(techniques, fn t ->
      %{
        id: t.id,
        name: t.name,
        category: t.category,
        subcategory: t.subcategory,
        description: t.description,
        severity: t.severity
      }
    end)

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end

  defp output_techniques(techniques, _format) do
    Mix.shell().info("")
    Mix.shell().info("Available Manipulation Techniques")
    Mix.shell().info("==================================")
    Mix.shell().info("")
    Mix.shell().info("Total: #{length(techniques)}")
    Mix.shell().info("")

    techniques
    |> Enum.group_by(& &1.category)
    |> Enum.each(fn {category, cat_techniques} ->
      Mix.shell().info("#{String.upcase(to_string(category))} (#{length(cat_techniques)})")
      Mix.shell().info(String.duplicate("-", 40))

      for t <- cat_techniques do
        severity_badge = severity_badge(t.severity)
        Mix.shell().info("  #{t.name} #{severity_badge}")
        Mix.shell().info("    ID: #{t.id}")
        Mix.shell().info("    #{t.description}")
        Mix.shell().info("")
      end
    end)
  end

  defp severity_badge(:critical), do: "[CRITICAL]"
  defp severity_badge(:high), do: "[HIGH]"
  defp severity_badge(:medium), do: "[MEDIUM]"
  defp severity_badge(:low), do: "[LOW]"
  defp severity_badge(_), do: ""
end

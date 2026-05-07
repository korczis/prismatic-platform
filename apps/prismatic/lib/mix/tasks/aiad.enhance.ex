defmodule Mix.Tasks.Aiad.Enhance do
  @moduledoc """
  AIAD Wave 4 Agent Enhancement Automation Tool

  Applies Wave 4 enhancement template to agent files with intelligent
  categorization, quality validation, and comprehensive reporting.

  ## Usage

      # Enhance all agents
      mix aiad.enhance

      # Enhance specific priority level
      mix aiad.enhance --priority 1

      # Dry run (no file writes)
      mix aiad.enhance --dry-run

      # Enhance specific files
      mix aiad.enhance --files file1.md,file2.md,file3.md

      # Skip validation (not recommended)
      mix aiad.enhance --skip-validation

  ## Options

      --priority LEVEL      Enhance only specified priority level (1-5)
      --dry-run             Preview changes without writing files
      --files FILES         Comma-separated list of specific files
      --skip-validation     Skip quality validation (not recommended)
      --parallel N          Number of parallel workers (default: 4)
      --verbose             Enable verbose output

  ## Success Metrics

  - 90% time savings vs manual enhancement
  - 100% AIAD compliance maintained
  - Zero breaking changes to agent specs
  - Comprehensive enhancement reports
  """

  use Mix.Task

  alias Prismatic.AIAD.Enhancement.{
    AgentAnalyzer,
    FileProcessor,
    Reporter,
    TemplateParser,
    Validator
  }

  @shortdoc "Enhance AIAD agents with Wave 4 template"

  @template_path ".claude/reports/2025-11-24-wave4-agent-enhancement-template.md"
  @agents_dir ".claude/agents"
  @reports_dir ".claude/reports"
  @default_parallel 4

  @impl Mix.Task
  def run(args) do
    # Parse command line options
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          priority: :integer,
          dry_run: :boolean,
          files: :string,
          skip_validation: :boolean,
          parallel: :integer,
          verbose: :boolean
        ]
      )

    Mix.shell().info("🚀 AIAD Wave 4 Enhancement Automation Tool")
    Mix.shell().info("=" <> String.duplicate("=", 79))

    # Load and parse template
    Mix.shell().info("\n📋 Loading Wave 4 enhancement template...")

    with {:ok, template} <- load_template(),
         {:ok, parsed_template} <- TemplateParser.parse(template),
         {:ok, agent_files} <- collect_agent_files(opts),
         :ok <- validate_prerequisites(agent_files, opts) do
      Mix.shell().info("✅ Template loaded: #{map_size(parsed_template)} enhancement categories")
      Mix.shell().info("📁 Found #{length(agent_files)} agent files to enhance")

      # Execute enhancement
      execute_enhancement(agent_files, parsed_template, opts)
    else
      {:error, reason} ->
        Mix.shell().error("❌ Enhancement failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  # Load Wave 4 template
  defp load_template do
    template_path = Path.join(File.cwd!(), @template_path)

    case File.read(template_path) do
      {:ok, content} ->
        {:ok, content}

      {:error, reason} ->
        {:error, "Failed to load template: #{inspect(reason)}"}
    end
  end

  # Collect agent files based on options
  defp collect_agent_files(opts) do
    agents_dir = Path.join(File.cwd!(), @agents_dir)

    cond do
      Map.get(opts, :files) ->
        # Specific files provided
        files = String.split(Map.get(opts, :files), ",")
        {:ok, Enum.map(files, &Path.join(agents_dir, String.trim(&1)))}

      Map.get(opts, :priority) ->
        # Filter by priority level
        collect_by_priority(agents_dir, Map.get(opts, :priority))

      true ->
        # All agent files
        collect_all_agents(agents_dir)
    end
  end

  defp collect_all_agents(agents_dir) do
    pattern = Path.join(agents_dir, "**/*.md")
    files = Path.wildcard(pattern)
    {:ok, files}
  end

  defp collect_by_priority(agents_dir, priority) do
    # Priority mapping based on Wave 4 template
    priority_patterns = %{
      1 => ["*supreme*.md", "*archer*.md", "*strategic*.md", "*tactical*.md"],
      2 => ["*squad*.md", "*alpha*.md", "*bravo*.md", "*charlie*.md", "*delta*.md"],
      3 => ["*quality*.md", "*enforcement*.md", "*credo*.md"],
      4 => ["*development*.md", "*dx*.md", "*code*.md", "*refactor*.md"],
      # Everything else
      5 => ["*.md"]
    }

    patterns = Map.get(priority_patterns, priority, ["*.md"])

    files =
      Enum.flat_map(patterns, fn pattern ->
        Path.wildcard(Path.join(agents_dir, "**/" <> pattern))
      end)
      |> Enum.uniq()

    {:ok, files}
  end

  # Validate prerequisites before starting
  defp validate_prerequisites(agent_files, opts) do
    cond do
      Enum.empty?(agent_files) ->
        {:error, "No agent files found to enhance"}

      Map.get(opts, :dry_run) ->
        Mix.shell().info("\n🔍 DRY RUN MODE - No files will be modified")
        :ok

      true ->
        :ok
    end
  end

  # Main enhancement execution
  defp execute_enhancement(agent_files, template, opts) do
    parallel_workers = Map.get(opts, :parallel) || @default_parallel
    dry_run = Map.get(opts, :dry_run, false)
    skip_validation = Map.get(opts, :skip_validation, false)
    verbose = Map.get(opts, :verbose, false)

    Mix.shell().info("\n⚙️  Enhancement Configuration:")
    Mix.shell().info("   - Parallel workers: #{parallel_workers}")
    Mix.shell().info("   - Dry run: #{dry_run}")
    Mix.shell().info("   - Skip validation: #{skip_validation}")
    Mix.shell().info("   - Verbose: #{verbose}")

    Mix.shell().info("\n🔧 Processing #{length(agent_files)} agent files...")

    start_time = System.monotonic_time(:millisecond)

    # Process files in parallel
    results =
      agent_files
      |> Task.async_stream(
        fn file ->
          process_agent_file(file, template, %{
            dry_run: dry_run,
            skip_validation: skip_validation,
            verbose: verbose
          })
        end,
        max_concurrency: parallel_workers,
        # Use bounded timeout (5 minutes per agent file) instead of :infinity
        timeout: 300_000
      )
      |> Enum.map(fn {:ok, result} -> result end)

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Generate comprehensive report
    generate_final_report(results, duration_ms, opts)
  end

  # Process individual agent file
  defp process_agent_file(file_path, template, opts) do
    file_name = Path.basename(file_path)

    if Map.get(opts, :verbose) do
      Mix.shell().info("   Processing: #{file_name}")
    end

    with {:ok, agent_content} <- File.read(file_path),
         {:ok, agent_metadata} <- AgentAnalyzer.analyze(agent_content),
         {:ok, enhancements} <- determine_enhancements(agent_metadata, template),
         {:ok, enhanced_content} <- FileProcessor.enhance(agent_content, enhancements, template),
         {:ok, validation_result} <- maybe_validate(enhanced_content, opts),
         :ok <- maybe_write_file(file_path, enhanced_content, opts) do
      {:ok,
       %{
         file: file_name,
         agent_type: agent_metadata.agent_type,
         enhancements_applied: enhancements,
         validation: validation_result,
         status: :success
       }}
    else
      {:error, reason} ->
        if Map.get(opts, :verbose) do
          Mix.shell().error("   Failed #{file_name}: #{inspect(reason)}")
        end

        {:error,
         %{
           file: file_name,
           reason: reason,
           status: :failed
         }}
    end
  end

  # Determine which enhancements to apply based on agent type
  defp determine_enhancements(agent_metadata, _template) do
    # All agents get Enhanced Operational Protocols
    _enhancements = [:operational_protocols]

    # Determine other enhancements based on agent type
    enhancements =
      cond do
        # Priority 1: Ultimate Authority
        agent_metadata.agent_type in [:meta_coordinator, :supreme_authority] ->
          [:operational_protocols, :async_pattern, :squad_framework, :strategic_intel]

        # Priority 2: Squad Specialists
        agent_metadata.agent_type == :squad_specialist or
            String.contains?(agent_metadata.agent_id || "", ["alpha", "bravo", "charlie", "delta"]) ->
          [:operational_protocols, :async_pattern, :squad_framework]

        # Priority 3: Quality Enforcement
        String.contains?(agent_metadata.agent_id || "", ["quality", "credo", "enforcement"]) ->
          [:operational_protocols, :async_pattern]

        # Priority 4: Development DX
        String.contains?(agent_metadata.agent_id || "", ["development", "dx", "code"]) ->
          [:operational_protocols]

        # Default
        true ->
          [:operational_protocols]
      end

    {:ok, Enum.uniq(enhancements)}
  end

  # Conditionally validate enhanced content
  defp maybe_validate(_content, %{skip_validation: true}) do
    {:ok, %{skipped: true}}
  end

  defp maybe_validate(content, _opts) do
    Validator.validate_enhanced_agent(content)
  end

  # Conditionally write file
  defp maybe_write_file(_file_path, _content, %{dry_run: true}) do
    :ok
  end

  defp maybe_write_file(file_path, content, _opts) do
    case File.write(file_path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, "Failed to write file: #{inspect(reason)}"}
    end
  end

  # Generate comprehensive enhancement report
  defp generate_final_report(results, duration_ms, opts) do
    success_count = Enum.count(results, fn r -> match?({:ok, _}, r) end)
    failure_count = Enum.count(results, fn r -> match?({:error, _}, r) end)
    total_count = length(results)

    success_rate =
      if total_count > 0, do: (success_count / total_count * 100) |> Float.round(2), else: 0.0

    duration_min = (duration_ms / 60_000) |> Float.round(2)

    # Calculate time savings
    # minutes (2.5 hours)
    manual_time_per_agent = 150
    manual_total_time = total_count * manual_time_per_agent
    automated_time = duration_min
    time_saved = manual_total_time - automated_time

    efficiency_gain =
      if manual_total_time > 0,
        do: (time_saved / manual_total_time * 100) |> Float.round(2),
        else: 0.0

    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("📊 ENHANCEMENT SUMMARY")
    Mix.shell().info(String.duplicate("=", 80))
    Mix.shell().info("\n✅ Results:")
    Mix.shell().info("   - Total files processed: #{total_count}")
    Mix.shell().info("   - Successful: #{success_count}")
    Mix.shell().info("   - Failed: #{failure_count}")
    Mix.shell().info("   - Success rate: #{success_rate}%")

    Mix.shell().info("\n⏱️  Performance:")
    Mix.shell().info("   - Total duration: #{duration_min} minutes")

    Mix.shell().info(
      "   - Average per file: #{Float.round(duration_ms / total_count / 1000, 2)}s"
    )

    Mix.shell().info("   - Manual effort (estimated): #{manual_total_time} minutes")
    Mix.shell().info("   - Time saved: #{Float.round(time_saved, 2)} minutes")
    Mix.shell().info("   - Efficiency gain: #{efficiency_gain}%")

    # Generate detailed report file
    unless Map.get(opts, :dry_run) do
      report_content =
        Reporter.generate_report(results, %{
          duration_ms: duration_ms,
          success_count: success_count,
          failure_count: failure_count,
          total_count: total_count,
          efficiency_gain: efficiency_gain
        })

      timestamp =
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.to_string()
        |> String.replace(" ", "-")

      report_path =
        Path.join([
          File.cwd!(),
          @reports_dir,
          "2025-11-24-aiad-wave4-enhancement-#{timestamp}.md"
        ])

      case File.write(report_path, report_content) do
        :ok ->
          Mix.shell().info("\n📄 Detailed report: #{report_path}")

        {:error, reason} ->
          Mix.shell().error("⚠️  Failed to write report: #{inspect(reason)}")
      end
    end

    if success_count == total_count do
      Mix.shell().info("\n🎉 All agents successfully enhanced!")
      Mix.shell().info("✨ Wave 4 propagation complete with #{efficiency_gain}% efficiency gain")
    else
      Mix.shell().error("\n⚠️  Some enhancements failed. Review the report for details.")
    end
  end
end

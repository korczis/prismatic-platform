defmodule Mix.Tasks.Ir.Harvest do
  @shortdoc "Harvests BEAM capabilities from loaded modules"

  @moduledoc """
  Extracts capability information from BEAM modules and exports to various formats.

  ## Usage

      mix ir.harvest                    # Harvest all Prismatic modules
      mix ir.harvest --all              # Harvest all loaded modules
      mix ir.harvest --modules Module1,Module2
      mix ir.harvest --domain storage   # Filter by domain
      mix ir.harvest --category io_bound # Filter by category
      mix ir.harvest --export json      # Export to JSON
      mix ir.harvest --export csv       # Export to CSV
      mix ir.harvest --registry         # Register in ETS
      mix ir.harvest --telemetry        # Enable telemetry

  ## Options

    * `--all` - Scan all loaded modules (not just Prismatic)
    * `--modules` - Comma-separated list of specific modules
    * `--domain` - Filter by domain (:storage, :orchestration, etc.)
    * `--category` - Filter by category (:io_bound, :cpu_bound, etc.)
    * `--performance-class` - Filter by performance class (:instant, :fast, etc.)
    * `--export` - Export format (json, csv, elixir, registry)
    * `--output` - Output file path (default: stdout)
    * `--registry` - Store results in BEAM capability registry
    * `--telemetry` - Enable telemetry events (default: true)
    * `--include-private` - Include private functions (default: false)
    * `--max-modules` - Maximum number of modules to scan
    * `--quiet` - Suppress output except errors

  ## Examples

      # Harvest all Prismatic storage modules
      mix ir.harvest --domain storage --export json --output storage_capabilities.json

      # Quick scan of key modules
      mix ir.harvest --modules "Prismatic.Storage,PrismaticAgents.Coordinator" --registry

      # Performance analysis
      mix ir.harvest --category io_bound --performance-class slow

      # Full platform scan
      mix ir.harvest --all --max-modules 100 --registry --telemetry

  ## Output Formats

    * `json` - JSON array of capability objects
    * `csv` - CSV with capability fields
    * `elixir` - Elixir data structure
    * `registry` - Store in ETS registry only

  ## Integration

  Integrates with existing telemetry infrastructure:
  - `[:prismatic, :ir, :harvest, :start]`
  - `[:prismatic, :ir, :harvest, :stop]`
  - `[:prismatic, :ir, :harvest, :capability_extracted]`
  """

  use Mix.Task

  alias Prismatic.IR.BEAM.{Capability, Registry, Scanner}

  @switches [
    # Scanning options
    all: :boolean,
    modules: :string,
    domain: :string,
    category: :string,
    performance_class: :string,
    include_private: :boolean,
    max_modules: :integer,

    # Output options
    export: :string,
    output: :string,
    quiet: :boolean,

    # Integration options
    registry: :boolean,
    telemetry: :boolean,

    # Help
    help: :boolean
  ]

  @aliases [
    h: :help,
    a: :all,
    m: :modules,
    d: :domain,
    c: :category,
    e: :export,
    o: :output,
    r: :registry,
    t: :telemetry,
    q: :quiet
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _remaining, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      print_help()
      return_success()
    end

    # Start applications if needed
    Application.ensure_all_started(:prismatic)
    Application.ensure_all_started(:prismatic_ir_pvm)

    # Parse options
    scan_opts = build_scan_opts(opts)
    output_opts = build_output_opts(opts)

    unless opts[:quiet] do
      Mix.shell().info("🔍 BEAM Capability Harvester")
      Mix.shell().info("Scanning with options: #{inspect(scan_opts)}")
    end

    try do
      # Execute harvest
      start_time = System.monotonic_time(:millisecond)

      capabilities = case get_target_modules(opts) do
        :all ->
          case Scanner.scan_all(scan_opts) do
            {:ok, caps} -> caps
            {:error, reason} -> Mix.raise("Failed to scan modules: #{inspect(reason)}")
          end

        modules when is_list(modules) ->
          case Scanner.scan_modules(modules, scan_opts) do
            {:ok, caps} -> caps
            {:error, reason} -> Mix.raise("Failed to scan modules: #{inspect(reason)}")
          end
      end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Apply filters
      filtered_capabilities = apply_filters(capabilities, opts)

      unless opts[:quiet] do
        Mix.shell().info("📊 Harvest Results:")
        Mix.shell().info("  Total scanned: #{length(capabilities)}")
        Mix.shell().info("  After filters: #{length(filtered_capabilities)}")
        Mix.shell().info("  Duration: #{duration_ms}ms")
      end

      # Handle empty results
      if Enum.empty?(filtered_capabilities) do
        unless opts[:quiet] do
          Mix.shell().info("⚠️  No capabilities found matching criteria")
        end
        return_success()
      end

      # Store in registry if requested
      if opts[:registry] do
        store_in_registry(filtered_capabilities, opts)
      end

      # Export results
      export_capabilities(filtered_capabilities, output_opts)

      # Print summary
      unless opts[:quiet] do
        print_summary(filtered_capabilities)
      end

      return_success()

    rescue
      error ->
        Mix.shell().error("❌ Harvest failed: #{Exception.message(error)}")
        if Mix.debug?(), do: Mix.shell().error(Exception.format_stacktrace(__STACKTRACE__))
        return_error()
    end
  end

  # Private Functions

  defp build_scan_opts(opts) do
    [
      include_private: opts[:include_private] || false,
      max_modules: opts[:max_modules] || :infinity,
      telemetry: opts[:telemetry] != false  # Default to true
    ]
  end

  # Allowed export formats for IR harvesting
  @allowed_export_formats ~w(elixir json)a

  defp build_output_opts(opts) do
    format = parse_export_format(opts[:export] || "elixir")

    %{
      format: format,
      output_file: opts[:output],
      quiet: opts[:quiet] || false
    }
  end

  defp parse_export_format(format_string) when is_binary(format_string) do
    format_atom = String.to_existing_atom(format_string)

    if format_atom in @allowed_export_formats do
      format_atom
    else
      # Default to elixir if format not in whitelist
      :elixir
    end
  rescue
    ArgumentError ->
      # If atom doesn't exist, default to elixir
      :elixir
  end

  defp parse_export_format(format_atom) when is_atom(format_atom) do
    if format_atom in @allowed_export_formats do
      format_atom
    else
      :elixir
    end
  end

  defp get_target_modules(opts) do
    cond do
      opts[:all] -> :all

      opts[:modules] ->
        opts[:modules]
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(fn mod_str ->
          try do
            Module.safe_concat([mod_str])
          rescue
            ArgumentError -> Mix.raise("Invalid module name: #{mod_str}")
          end
        end)

      true ->
        # Default: scan Prismatic modules only
        get_prismatic_modules()
    end
  end

  defp get_prismatic_modules do
    :code.all_loaded()
    |> Enum.map(&elem(&1, 0))
    |> Enum.filter(fn module ->
      module_str = to_string(module)
      String.starts_with?(module_str, "Elixir.Prismatic")
    end)
  end

  defp apply_filters(capabilities, opts) do
    filters = []
    |> add_filter_if(opts[:domain], fn domain ->
      {:domain, String.to_existing_atom(domain)}
    end)
    |> add_filter_if(opts[:category], fn category ->
      {:category, String.to_existing_atom(category)}
    end)
    |> add_filter_if(opts[:performance_class], fn perf_class ->
      {:performance_class, String.to_existing_atom(perf_class)}
    end)

    if Enum.empty?(filters) do
      capabilities
    else
      Enum.filter(capabilities, fn capability ->
        Enum.all?(filters, fn {key, value} ->
          Map.get(capability, key) == value
        end)
      end)
    end
  rescue
    ArgumentError ->
      Mix.raise("Invalid filter value. Check --domain, --category, --performance-class arguments")
  end

  defp add_filter_if(filters, nil, _fun), do: filters
  defp add_filter_if(filters, value, fun), do: [fun.(value) | filters]

  defp store_in_registry(capabilities, opts) do
    unless opts[:quiet] do
      Mix.shell().info("💾 Storing #{length(capabilities)} capabilities in registry...")
    end

    # Ensure registry is started
    case Registry.start_link(telemetry: opts[:telemetry] != false) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
      {:error, reason} -> Mix.raise("Failed to start registry: #{inspect(reason)}")
    end

    # Store capabilities
    case Registry.register_batch(capabilities) do
      :ok ->
        unless opts[:quiet] do
          Mix.shell().info("✅ Successfully stored in ETS registry")
        end
      {:error, reason} ->
        Mix.raise("Failed to store in registry: #{inspect(reason)}")
    end
  end

  defp export_capabilities(capabilities, %{format: :json, output_file: file, quiet: quiet}) do
    json_data = capabilities
      |> Enum.map(&Capability.to_map/1)
      |> Jason.encode!(pretty: true)

    write_output(json_data, file, quiet)
  end

  defp export_capabilities(capabilities, %{format: :csv, output_file: file, quiet: quiet}) do
    headers = ["module", "function", "arity", "domain", "category", "performance_class", "documentation"]
    rows = Enum.map(capabilities, fn cap ->
      [
        to_string(cap.module),
        to_string(cap.function),
        to_string(cap.arity),
        to_string(cap.domain),
        to_string(cap.category),
        to_string(cap.performance_class),
        cap.documentation || ""
      ]
    end)

    csv_data = [headers | rows]
      |> Enum.map(&Enum.join(&1, ","))
      |> Enum.join("\n")

    write_output(csv_data, file, quiet)
  end

  defp export_capabilities(capabilities, %{format: :elixir, output_file: file, quiet: quiet}) do
    elixir_data = inspect(capabilities, pretty: true, limit: :infinity)
    write_output(elixir_data, file, quiet)
  end

  defp export_capabilities(_capabilities, %{format: :registry}) do
    # Nothing to export - already stored in registry
    :ok
  end

  defp export_capabilities(_capabilities, %{format: format}) do
    Mix.raise("Unsupported export format: #{format}. Use: json, csv, elixir, registry")
  end

  defp write_output(data, nil, false) do
    Mix.shell().info(data)
  end

  defp write_output(_data, nil, true) do
    # Quiet mode, no stdout output
    :ok
  end

  defp write_output(data, file, quiet) do
    File.write!(file, data)
    unless quiet do
      Mix.shell().info("📄 Output written to #{file}")
    end
  end

  defp print_summary(capabilities) do
    stats = %{
      by_domain: group_by(capabilities, :domain),
      by_category: group_by(capabilities, :category),
      by_performance_class: group_by(capabilities, :performance_class)
    }

    Mix.shell().info("\n📈 Capability Summary:")
    Mix.shell().info("  By Domain: #{format_stats(stats.by_domain)}")
    Mix.shell().info("  By Category: #{format_stats(stats.by_category)}")
    Mix.shell().info("  By Performance: #{format_stats(stats.by_performance_class)}")
  end

  defp group_by(capabilities, field) do
    capabilities
    |> Enum.group_by(&Map.get(&1, field))
    |> Enum.map(fn {key, values} -> {key, length(values)} end)
    |> Enum.into(%{})
  end

  defp format_stats(stats_map) do
    stats_map
    |> Enum.map(fn {key, count} -> "#{key}(#{count})" end)
    |> Enum.join(", ")
  end

  defp print_help do
    Mix.shell().info("""
    mix ir.harvest - BEAM Capability Harvester

    Extracts capability information from BEAM modules and exports to various formats.

    USAGE:
        mix ir.harvest [options]

    OPTIONS:
        --all                     Scan all loaded modules
        --modules Module1,Module2 Scan specific modules
        --domain DOMAIN           Filter by domain
        --category CATEGORY       Filter by category
        --performance-class CLASS Filter by performance class
        --export FORMAT           Export format (json|csv|elixir|registry)
        --output FILE             Output file (default: stdout)
        --registry                Store in ETS registry
        --telemetry               Enable telemetry (default: true)
        --include-private         Include private functions
        --max-modules N           Maximum modules to scan
        --quiet                   Suppress output

    EXAMPLES:
        mix ir.harvest --domain storage --export json
        mix ir.harvest --all --max-modules 50 --registry
        mix ir.harvest --modules "Prismatic.Storage" --category io_bound
    """)
  end

  defp return_success, do: :ok
  defp return_error, do: Mix.raise("")
end

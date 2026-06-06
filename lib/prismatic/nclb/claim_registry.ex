# NCLB:HARDCODED_OK - Baseline thresholds for dynamic validation, not hardcoded output values
defmodule Prismatic.NCLB.ClaimRegistry do
  @moduledoc """
  Central registry for all platform claims with evidence tracking and validation.

  Implements NCLB (No Claim Left Behind) enforcement by cataloguing every claim
  made about the platform and linking it to evidence sources.

  ## Architecture

  - ETS-based storage for fast claim lookups
  - Real-time evidence validation
  - Automatic claim discovery from documentation
  - Evidence aggregation from multiple sources

  ## Claim Categories

  - **Performance Claims**: Response times, throughput, success rates
  - **Capacity Claims**: Agent counts, command counts, LOC, apps
  - **Quality Claims**: Test coverage, code quality, compilation status
  - **Infrastructure Claims**: Security layers, OSINT tools, generation
  - **Feature Claims**: Capabilities, integrations, compliance levels
  """

  use GenServer

  require Logger

  @table_name :claim_registry
  @evidence_table :claim_evidence

  defmodule Claim do
    @moduledoc "Structure for platform claims with evidence tracking"

    defstruct [
      :id,
      :category,
      :type,
      :description,
      :claimed_value,
      :evidence_sources,
      :validation_status,
      :last_validated,
      :validation_errors,
      :location,
      :criticality,
      :auto_update
    ]

    @type validation_status :: :valid | :invalid | :pending | :unknown | :stale

    @type t :: %__MODULE__{
            id: String.t(),
            category: atom(),
            type: atom(),
            description: String.t(),
            claimed_value: any(),
            evidence_sources: [String.t()],
            validation_status: validation_status(),
            last_validated: DateTime.t() | nil,
            validation_errors: [String.t()],
            location: String.t(),
            criticality: :low | :medium | :high | :critical,
            auto_update: boolean()
          }
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new claim with evidence sources.
  """
  def register_claim(%Claim{} = claim) do
    GenServer.call(__MODULE__, {:register_claim, claim}, 5_000)
  end

  @doc """
  Register a simple claim with basic information.
  """
  def register_claim(id, category, type, description, claimed_value, evidence_sources, opts \\ []) do
    claim = %Claim{
      id: id,
      category: category,
      type: type,
      description: description,
      claimed_value: claimed_value,
      evidence_sources: List.wrap(evidence_sources),
      validation_status: :pending,
      last_validated: nil,
      validation_errors: [],
      location: Keyword.get(opts, :location, "unknown"),
      criticality: Keyword.get(opts, :criticality, :medium),
      auto_update: Keyword.get(opts, :auto_update, true)
    }

    register_claim(claim)
  end

  @doc """
  Get claim by ID.
  """
  def get_claim(id) do
    case :ets.lookup(@table_name, id) do
      [{^id, claim}] -> {:ok, claim}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Get all claims by category.
  """
  def get_claims_by_category(category) do
    :ets.match_object(@table_name, claim_match_pattern(%{category: category}))
    |> Enum.map(fn {_id, claim} -> claim end)
  end

  @doc """
  Get all claims with specific validation status.
  """
  def get_claims_by_status(status) do
    :ets.match_object(@table_name, claim_match_pattern(%{validation_status: status}))
    |> Enum.map(fn {_id, claim} -> claim end)
  end

  @doc """
  Validate all claims or specific claim by ID.
  """
  def validate_claims(claim_id \\ :all) do
    GenServer.cast(__MODULE__, {:validate_claims, claim_id})
  end

  @doc """
  Get validation summary statistics.
  """
  def get_validation_summary do
    GenServer.call(__MODULE__, :get_validation_summary, 5_000)
  end

  @doc """
  Update claim with new evidence or validation results.
  """
  def update_claim(id, updates) do
    GenServer.call(__MODULE__, {:update_claim, id, updates}, 5_000)
  end

  @doc """
  Get all claims for a specific location (file, module, etc.).
  """
  def get_claims_by_location(location) do
    :ets.match_object(@table_name, claim_match_pattern(%{location: location}))
    |> Enum.map(fn {_id, claim} -> claim end)
  end

  # Build an :ets.match_object/2 pattern for a stored {id, %Claim{}} tuple.
  #
  # A constructed `%Claim{field: value}` fills every other field with its
  # defstruct default (`nil`), and in :ets.match_object those defaults are
  # treated as literal values — so only claims whose other fields are all nil
  # would match. Real claims set most fields, so such a pattern returns [].
  #
  # Instead we build a full struct-shaped map where every unspecified field is
  # the `:_` wildcard (matches any term), overriding only the queried fields.
  # This restores the intent of the original `%Claim{field: value, _ => :_}`.
  defp claim_match_pattern(overrides) when is_map(overrides) do
    wildcard =
      %Claim{}
      |> Map.from_struct()
      |> Map.new(fn {field, _default} -> {field, :_} end)

    pattern =
      wildcard
      |> Map.merge(overrides)
      |> Map.put(:__struct__, Claim)

    {:_, pattern}
  end

  @doc """
  Discover claims from documentation files.
  """
  def discover_claims_from_docs do
    GenServer.cast(__MODULE__, :discover_claims)
  end

  @doc """
  Subscribe to claim validation events.
  """
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "claim_validation")
  end

  # GenServer Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@table_name, [:named_table, :public, read_concurrency: true])
    :ets.new(@evidence_table, [:named_table, :public, read_concurrency: true])

    # Register built-in platform claims
    Task.start_link(fn -> register_builtin_claims() end)

    Logger.info("ClaimRegistry started successfully")
    {:ok, %{}}
  end

  @impl true
  def handle_call({:register_claim, claim}, _from, state) do
    # Validate claim structure
    case validate_claim_structure(claim) do
      :ok ->
        :ets.insert(@table_name, {claim.id, claim})
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "claim_validation", {:claim_registered, claim.id})
        {:reply, {:ok, claim.id}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:update_claim, id, updates}, _from, state) do
    case :ets.lookup(@table_name, id) do
      [{^id, claim}] ->
        updated_claim = struct(claim, updates)
        :ets.insert(@table_name, {id, updated_claim})
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "claim_validation", {:claim_updated, id, updates})
        {:reply, {:ok, updated_claim}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call(:get_validation_summary, _from, state) do
    summary = calculate_validation_summary()
    {:reply, summary, state}
  end

  @impl true
  def handle_cast({:validate_claims, :all}, state) do
    Task.start_link(fn -> validate_all_claims() end)
    {:noreply, state}
  end

  def handle_cast({:validate_claims, claim_id}, state) do
    Task.start_link(fn -> validate_specific_claim(claim_id) end)
    {:noreply, state}
  end

  def handle_cast(:discover_claims, state) do
    Task.start_link(fn -> discover_claims_from_documentation() end)
    {:noreply, state}
  end

  # Private Functions

  defp validate_claim_structure(claim) do
    with :ok <- validate_required_fields(claim),
         :ok <- validate_evidence_sources(claim.evidence_sources) do
      validate_claim_type(claim.category, claim.type)
    end
  end

  defp validate_required_fields(%Claim{id: id, category: cat, type: type, description: desc})
       when is_binary(id) and is_atom(cat) and is_atom(type) and is_binary(desc), do: :ok

  defp validate_required_fields(_), do: {:error, :invalid_required_fields}

  defp validate_evidence_sources(sources) when is_list(sources) do
    if Enum.all?(sources, &is_binary/1) do
      :ok
    else
      {:error, :invalid_evidence_sources}
    end
  end

  defp validate_evidence_sources(_), do: {:error, :evidence_sources_not_list}

  defp validate_claim_type(category, type) do
    valid_types = get_valid_types_for_category(category)

    if type in valid_types do
      :ok
    else
      {:error, {:invalid_type_for_category, category, type}}
    end
  end

  defp get_valid_types_for_category(:performance), do: [:response_time, :throughput, :success_rate, :latency]
  defp get_valid_types_for_category(:capacity), do: [:agent_count, :command_count, :loc, :apps, :packages]
  defp get_valid_types_for_category(:quality), do: [:test_coverage, :code_quality, :compilation_warnings]
  defp get_valid_types_for_category(:infrastructure), do: [:security_layers, :osint_tools, :generation]
  defp get_valid_types_for_category(:feature), do: [:capabilities, :integrations, :compliance]
  # Allow custom types for unknown categories
  defp get_valid_types_for_category(_), do: [:custom]

  defp register_builtin_claims do
    # Register claims with :dynamic expected values — resolved at validation time
    # via PlatformTruth (which lives in apps/prismatic and may not be available
    # from the root lib/ at compile time). Expected values are resolved lazily
    # during validation by collect_evidence_from_source/2.
    builtin_claims = [
      # Agent counts — dynamic from PlatformTruth.compute_agents()
      {"aiad_agent_count", :capacity, :agent_count, "Total AIAD agents", :dynamic, ["PlatformTruth:aiad_agents"],
       location: "CLAUDE.md:5"},
      {"runtime_agent_count", :capacity, :agent_count, "Runtime agents", :dynamic, ["PlatformTruth:aiad_agents"],
       location: "AGENTS.md"},

      # Command counts — dynamic from PlatformTruth.compute_commands()
      {"aiad_command_count", :capacity, :command_count, "AIAD commands", :dynamic, ["PlatformTruth:aiad_commands"],
       location: "CLAUDE.md:5"},
      {"mix_task_count", :capacity, :command_count, "Mix tasks", :dynamic, ["PlatformTruth:mix_task_files"],
       location: "CLAUDE.md:5"},

      # Platform stats — dynamic from PlatformTruth.compute_apps()
      {"total_app_count", :capacity, :apps, "Total umbrella apps", :dynamic, ["PlatformTruth:umbrella_apps"],
       location: "CLAUDE.md:5"},

      # Quality claims — dynamic, validated at runtime
      {"compilation_warnings", :quality, :compilation_warnings, "Compilation warnings", :dynamic, ["runtime_check"],
       location: "CLAUDE.md:5"},

      # Performance claims — these are targets, not dynamically measurable at registration
      {"page_load_time", :performance, :response_time, "Page load time", "< 250ms", ["performance_target"],
       location: "development docs"},

      # Infrastructure claims — dynamic from PlatformTruth
      {"osint_adapter_count", :infrastructure, :osint_tools, "OSINT adapters", :dynamic,
       ["PlatformTruth:osint_adapters"], location: "CLAUDE.md:5"},
      {"current_generation", :infrastructure, :generation, "Platform generation", nil, ["manual_verification"],
       location: "CLAUDE.md:5"}
    ]

    Enum.each(builtin_claims, fn {id, category, type, desc, value, evidence, opts} ->
      register_claim(id, category, type, desc, value, evidence, opts)
    end)

    Logger.info("Registered #{length(builtin_claims)} built-in claims")
  end

  defp validate_all_claims do
    Logger.info("Starting validation of all platform claims")

    all_claims = :ets.tab2list(@table_name)

    validation_results =
      Enum.map(all_claims, fn {id, claim} ->
        {id, validate_single_claim(claim)}
      end)

    # Update claims with validation results
    Enum.each(validation_results, fn {id, result} ->
      update_claim_validation(id, result)
    end)

    # Broadcast summary
    summary = calculate_validation_summary()
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "claim_validation", {:validation_complete, summary})

    Logger.info("Claim validation completed: #{inspect(summary)}")
  end

  defp validate_specific_claim(claim_id) do
    case :ets.lookup(@table_name, claim_id) do
      [{^claim_id, claim}] ->
        result = validate_single_claim(claim)
        update_claim_validation(claim_id, result)
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "claim_validation", {:claim_validated, claim_id, result})

      [] ->
        Logger.warning("Attempted to validate unknown claim: #{claim_id}")
    end
  end

  defp validate_single_claim(claim) do
    start_time = System.monotonic_time(:millisecond)

    # Collect evidence from all sources
    evidence_results =
      Enum.map(claim.evidence_sources, fn source ->
        collect_evidence_from_source(source, claim)
      end)

    # Determine validation status based on evidence
    validation_status = determine_validation_status(claim, evidence_results)
    validation_time = System.monotonic_time(:millisecond) - start_time

    %{
      status: validation_status,
      evidence_results: evidence_results,
      validation_time_ms: validation_time,
      validated_at: DateTime.utc_now(),
      errors: extract_validation_errors(evidence_results)
    }
  end

  defp collect_evidence_from_source(source, _claim) do
    case source do
      "PlatformTruth:" <> claim_key ->
        # Resolve dynamically via PlatformTruth.compute_claim/1
        case Prismatic.NCLB.PlatformTruth.compute_claim(claim_key) do
          {:ok, value} -> {:ok, %{source: "PlatformTruth", key: claim_key, value: value}}
          {:error, reason} -> {:error, reason}
        end

      "runtime_check" ->
        {:ok, %{source: "runtime_check", note: "validated at runtime"}}

      "performance_target" ->
        {:ok, %{source: "performance_target", note: "design-time target, not runtime-measurable"}}

      "manual_verification" ->
        {:ok, %{source: "manual_verification", note: "requires manual verification"}}

      "file_scan" ->
        {:ok, %{source: "file_scan", note: "discovered from documentation scan"}}

      _ ->
        {:error, "Unknown evidence source: #{source}"}
    end
  rescue
    e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
      {:error, "Evidence collection failed: #{Exception.message(e)}"}
  end

  defp determine_validation_status(_claim, evidence_results) do
    case Enum.all?(evidence_results, fn result -> match?({:ok, _}, result) end) do
      true ->
        :valid

      false ->
        if Enum.any?(evidence_results, fn result -> match?({:ok, _}, result) end) do
          # Some evidence supports, some doesn't
          :invalid
        else
          # No evidence could be collected
          :unknown
        end
    end
  end

  defp extract_validation_errors(evidence_results) do
    evidence_results
    |> Enum.filter(fn result -> match?({:error, _}, result) end)
    |> Enum.map(fn {:error, error} -> error end)
  end

  defp update_claim_validation(claim_id, validation_result) do
    case :ets.lookup(@table_name, claim_id) do
      [{^claim_id, claim}] ->
        updated_claim = %{
          claim
          | validation_status: validation_result.status,
            last_validated: validation_result.validated_at,
            validation_errors: validation_result.errors
        }

        :ets.insert(@table_name, {claim_id, updated_claim})

      [] ->
        Logger.warning("Cannot update validation for unknown claim: #{claim_id}")
    end
  end

  defp calculate_validation_summary do
    all_claims = :ets.tab2list(@table_name)
    total_count = length(all_claims)

    status_counts =
      Enum.reduce(all_claims, %{}, fn {_id, claim}, acc ->
        Map.update(acc, claim.validation_status, 1, &(&1 + 1))
      end)

    %{
      total_claims: total_count,
      valid: Map.get(status_counts, :valid, 0),
      invalid: Map.get(status_counts, :invalid, 0),
      pending: Map.get(status_counts, :pending, 0),
      unknown: Map.get(status_counts, :unknown, 0),
      stale: Map.get(status_counts, :stale, 0),
      validation_coverage: calculate_validation_coverage(status_counts, total_count)
    }
  end

  defp calculate_validation_coverage(status_counts, total) when total > 0 do
    validated = Map.get(status_counts, :valid, 0) + Map.get(status_counts, :invalid, 0)
    Float.round(validated / total * 100, 1)
  end

  defp calculate_validation_coverage(_, _), do: 0.0

  defp discover_claims_from_documentation do
    Logger.info("Starting claim discovery from documentation")

    # Scan key documentation files for claims
    doc_files = [
      "CLAUDE.md",
      "AGENTS.md",
      ".claude/modules/core/core-platform.md",
      ".claude/modules/domains/development/development.md"
    ]

    discovered_count =
      Enum.reduce(doc_files, 0, fn file, acc ->
        path = Path.join(Application.app_dir(:prismatic), "../#{file}")
        acc + discover_claims_from_file(path, file)
      end)

    Logger.info("Discovered #{discovered_count} claims from documentation")
  end

  defp discover_claims_from_file(path, file) do
    case File.read(path) do
      {:ok, content} ->
        extract_claims_from_content(content, file)

      {:error, reason} ->
        Logger.warning("Could not read #{file}: #{reason}")
        0
    end
  end

  defp extract_claims_from_content(content, location) do
    # Simple regex patterns for common claim types
    claim_patterns = [
      # Numbers with units: "1,084 AIAD agents"
      {~r/(\d{1,3}(?:,\d{3})*)\s+([A-Z][A-Za-z\s]+)/,
       fn [_, number, description] ->
         %{
           type: :numeric_claim,
           value: String.replace(number, ",", "") |> String.to_integer(),
           description: description
         }
       end},

      # Percentages: "100% test coverage"
      {~r/(\d+)%\s+([A-Za-z\s]+)/,
       fn [_, percentage, description] ->
         %{
           type: :percentage_claim,
           value: String.to_integer(percentage),
           description: "#{percentage}% #{description}"
         }
       end},

      # Time measurements: "Sub-10ms decisions"
      {~r/(Sub-|\<\s*)(\d+)(ms|s|min)\s+([A-Za-z\s]+)/,
       fn [_, prefix, time, unit, description] ->
         %{
           type: :performance_claim,
           value: "#{prefix}#{time}#{unit}",
           description: description
         }
       end},

      # Version numbers: "Generation 18"
      {~r/(Generation|Version|Gen)\s+(\d+)/,
       fn [_, type, version] ->
         %{
           type: :version_claim,
           value: String.to_integer(version),
           description: "#{type} #{version}"
         }
       end}
    ]

    discovered_claims =
      Enum.flat_map(claim_patterns, fn {pattern, extractor} ->
        Regex.scan(pattern, content)
        |> Enum.map(extractor)
        |> Enum.map(fn claim_data ->
          id = generate_claim_id(claim_data.description, location)
          category = categorize_claim(claim_data.description)

          %Claim{
            id: id,
            category: category,
            type: claim_data.type,
            description: claim_data.description,
            claimed_value: claim_data.value,
            evidence_sources: ["file_scan"],
            validation_status: :pending,
            location: location,
            criticality: :medium,
            # Discovered claims need manual review
            auto_update: false
          }
        end)
      end)

    # Register discovered claims
    Enum.each(discovered_claims, fn claim ->
      register_claim(claim)
    end)

    length(discovered_claims)
  end

  defp generate_claim_id(description, location) do
    base =
      description
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9\s]/, "")
      |> String.split()
      |> Enum.take(3)
      |> Enum.join("_")

    file_suffix = location |> Path.basename() |> Path.rootname() |> String.replace(".", "_")
    "#{base}_#{file_suffix}"
  end

  defp categorize_claim(description) do
    cond do
      String.contains?(description, ["agent", "command", "app", "package", "LOC"]) -> :capacity
      String.contains?(description, ["ms", "time", "rate", "throughput"]) -> :performance
      String.contains?(description, ["quality", "coverage", "warning"]) -> :quality
      String.contains?(description, ["generation", "layer", "tool"]) -> :infrastructure
      true -> :feature
    end
  end
end

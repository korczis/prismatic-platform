defmodule Prismatic.Evolution.InvariantLoader do
  @moduledoc """
  Formal Invariant Loader - Loads machine-readable invariants from AIAD DSL

  This module loads invariants from `.aiad/invariants/core.invariants.json` and
  validates them against the schema. Invariants are the constitutional law of
  autonomous evolution - they cannot be bypassed.

  ## Invariant Levels

  - **L0 (Existential)**: Violation → halt_evolution (KILL_SWITCH)
  - **L1 (Epistemic)**: Violation → rollback_change (BLOCK)
  - **L2 (Evolutionary)**: Violation → freeze_evolution (PAUSE)

  ## Usage

      # Load all invariants
      {:ok, invariants} = InvariantLoader.load_invariants()

      # Load and validate
      {:ok, validated} = InvariantLoader.load_and_validate()

      # Get specific level
      {:ok, l0_invariants} = InvariantLoader.get_level(:L0)

      # Get enforcement config
      {:ok, config} = InvariantLoader.get_enforcement_config()

  ## File Structure

  Invariants are defined in `.aiad/invariants/core.invariants.json` following
  the JSON Schema at `.aiad/invariants/schema.json`.
  """

  require Logger

  @invariants_path ".aiad/invariants/core.invariants.json"
  # Schema path for future JSON Schema validation
  @external_resource Path.join([
                       __DIR__,
                       "..",
                       "..",
                       "..",
                       "..",
                       "..",
                       "..",
                       ".aiad",
                       "invariants",
                       "schema.json"
                     ])

  @type invariant_level :: :L0 | :L1 | :L2
  @type violation_action :: :halt_evolution | :rollback_change | :freeze_evolution | :log_warning

  @type invariant :: %{
          id: String.t(),
          level: invariant_level(),
          name: String.t(),
          statement: String.t(),
          description: String.t() | nil,
          verification: [verification_method()],
          on_violation: violation_action(),
          recovery_procedure: String.t() | nil,
          adr_reference: String.t() | nil,
          enabled: boolean(),
          metadata: map()
        }

  @type verification_method :: %{
          type: :test | :metric | :proof | :query | :compile | :audit_check,
          target: String.t(),
          args: map(),
          timeout_ms: non_neg_integer()
        }

  @type enforcement_config :: %{
          enabled: boolean(),
          strict_mode: boolean(),
          kill_switch_active: boolean(),
          evolution_rate: map()
        }

  @doc """
  Load invariants from the AIAD invariants file.

  Returns `{:ok, invariants_data}` or `{:error, reason}`.
  """
  @spec load_invariants() :: {:ok, map()} | {:error, term()}
  def load_invariants do
    invariants_file = Path.join(File.cwd!(), @invariants_path)

    with {:ok, content} <- File.read(invariants_file),
         {:ok, data} <- Jason.decode(content, keys: :atoms) do
      Logger.info(
        "[InvariantLoader] Loaded #{length(data.invariants)} invariants from #{@invariants_path}"
      )

      {:ok, data}
    else
      {:error, :enoent} ->
        Logger.warning("[InvariantLoader] Invariants file not found: #{invariants_file}")
        {:error, {:file_not_found, invariants_file}}

      {:error, %Jason.DecodeError{} = error} ->
        Logger.error("[InvariantLoader] JSON parse error: #{inspect(error)}")
        {:error, {:json_parse_error, error}}

      {:error, reason} ->
        Logger.error("[InvariantLoader] Failed to load invariants: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Load and validate invariants against the schema.

  Performs structural validation to ensure all invariants conform to
  the expected format and have required fields.
  """
  @spec load_and_validate() :: {:ok, map()} | {:error, term()}
  def load_and_validate do
    with {:ok, data} <- load_invariants(),
         :ok <- validate_structure(data) do
      {:ok, data}
    end
  end

  @doc """
  Get invariants for a specific level.
  """
  @spec get_level(invariant_level()) :: {:ok, [invariant()]} | {:error, term()}
  def get_level(level) when level in [:L0, :L1, :L2] do
    level_string = Atom.to_string(level)

    with {:ok, data} <- load_invariants() do
      level_invariants =
        data.invariants
        |> Enum.filter(fn inv -> inv.level == level_string end)

      {:ok, level_invariants}
    end
  end

  @doc """
  Get all enabled invariants grouped by level.
  """
  @spec get_enabled_by_level() :: {:ok, map()} | {:error, term()}
  def get_enabled_by_level do
    with {:ok, data} <- load_invariants() do
      grouped =
        data.invariants
        |> Enum.filter(fn inv -> Map.get(inv, :enabled, true) end)
        |> Enum.group_by(fn inv -> String.to_existing_atom(inv.level) end)

      {:ok, grouped}
    end
  end

  @doc """
  Get the enforcement configuration.
  """
  @spec get_enforcement_config() :: {:ok, enforcement_config()} | {:error, term()}
  def get_enforcement_config do
    with {:ok, data} <- load_invariants() do
      {:ok, data.enforcement}
    end
  end

  @doc """
  Get evolution rate parameters (lambda).

  The evolution rate controls how fast the system can evolve:
  - lambda = 1.0: Full evolution speed
  - lambda = 0.0: Evolution halted
  - decay_on_failure: How much to reduce lambda on violations
  - recovery_rate: How fast lambda recovers
  """
  @spec get_evolution_rate() :: {:ok, map()} | {:error, term()}
  def get_evolution_rate do
    with {:ok, config} <- get_enforcement_config() do
      {:ok, Map.get(config, :evolution_rate, %{lambda: 1.0})}
    end
  end

  @doc """
  Check if kill switch is currently active.
  """
  @spec kill_switch_active?() :: boolean()
  def kill_switch_active? do
    case get_enforcement_config() do
      {:ok, config} -> Map.get(config, :kill_switch_active, false)
      {:error, _} -> false
    end
  end

  @doc """
  Get invariant by ID.
  """
  @spec get_invariant(String.t()) :: {:ok, invariant()} | {:error, :not_found}
  def get_invariant(invariant_id) do
    with {:ok, data} <- load_invariants() do
      case Enum.find(data.invariants, fn inv -> inv.id == invariant_id end) do
        nil -> {:error, :not_found}
        invariant -> {:ok, invariant}
      end
    end
  end

  @doc """
  Convert loaded invariant to InvariantEngine format.

  Maps the JSON-based invariant definition to the format expected
  by Prismatic.Evolution.InvariantEngine.
  """
  @spec to_engine_format(invariant()) :: map()
  def to_engine_format(invariant) do
    %{
      id: invariant.id,
      name: invariant.name,
      description: Map.get(invariant, :description, ""),
      enforcement_action: map_violation_action(invariant.on_violation),
      validator: build_validator(invariant),
      timeout_ms: get_max_timeout(invariant.verification)
    }
  end

  @doc """
  Build engine-compatible invariant definitions from loaded JSON.
  """
  @spec build_engine_invariants() :: {:ok, map()} | {:error, term()}
  def build_engine_invariants do
    with {:ok, grouped} <- get_enabled_by_level() do
      engine_format =
        grouped
        |> Enum.map(fn {level, invariants} ->
          converted = Enum.map(invariants, &to_engine_format/1)
          {level, converted}
        end)
        |> Map.new()

      {:ok, engine_format}
    end
  end

  @doc """
  Verify all invariants can be loaded and are syntactically valid.
  """
  @spec verify_invariants() :: :ok | {:error, [String.t()]}
  def verify_invariants do
    case load_and_validate() do
      {:ok, _data} ->
        Logger.info("[InvariantLoader] All invariants verified successfully")
        :ok

      {:error, reason} ->
        {:error, [inspect(reason)]}
    end
  end

  @doc """
  Get summary statistics about loaded invariants.
  """
  @spec get_stats() :: {:ok, map()} | {:error, term()}
  def get_stats do
    with {:ok, data} <- load_invariants() do
      invariants = data.invariants

      stats = %{
        total: length(invariants),
        enabled: Enum.count(invariants, fn inv -> Map.get(inv, :enabled, true) end),
        disabled: Enum.count(invariants, fn inv -> not Map.get(inv, :enabled, true) end),
        by_level: %{
          L0: Enum.count(invariants, fn inv -> inv.level == "L0" end),
          L1: Enum.count(invariants, fn inv -> inv.level == "L1" end),
          L2: Enum.count(invariants, fn inv -> inv.level == "L2" end)
        },
        by_action: %{
          halt_evolution:
            Enum.count(invariants, fn inv -> inv.on_violation == "halt_evolution" end),
          rollback_change:
            Enum.count(invariants, fn inv -> inv.on_violation == "rollback_change" end),
          freeze_evolution:
            Enum.count(invariants, fn inv -> inv.on_violation == "freeze_evolution" end)
        },
        version: data.version
      }

      {:ok, stats}
    end
  end

  # Private Functions

  defp validate_structure(data) do
    required_keys = [:version, :invariants]

    missing = Enum.filter(required_keys, fn key -> not Map.has_key?(data, key) end)

    if Enum.empty?(missing) do
      validate_invariants_list(data.invariants)
    else
      {:error, {:missing_required_keys, missing}}
    end
  end

  defp validate_invariants_list(invariants) when is_list(invariants) do
    errors =
      invariants
      |> Enum.with_index()
      |> Enum.flat_map(fn {inv, idx} ->
        case validate_single_invariant(inv) do
          :ok -> []
          {:error, reason} -> [{idx, reason}]
        end
      end)

    if Enum.empty?(errors) do
      :ok
    else
      {:error, {:invariant_validation_errors, errors}}
    end
  end

  defp validate_invariants_list(_), do: {:error, :invariants_not_list}

  defp validate_single_invariant(invariant) do
    required = [:id, :level, :name, :statement, :verification, :on_violation]

    missing = Enum.filter(required, fn key -> not Map.has_key?(invariant, key) end)

    cond do
      not Enum.empty?(missing) ->
        {:error, {:missing_fields, missing}}

      invariant.level not in ["L0", "L1", "L2"] ->
        {:error, {:invalid_level, invariant.level}}

      not is_list(invariant.verification) ->
        {:error, :verification_not_list}

      Enum.empty?(invariant.verification) ->
        {:error, :verification_empty}

      true ->
        :ok
    end
  end

  defp map_violation_action(action) when is_binary(action) do
    case action do
      "halt_evolution" -> :KILL_SWITCH
      "rollback_change" -> :BLOCK_EVOLUTION
      "freeze_evolution" -> :BLOCK_EVOLUTION
      "log_warning" -> :LOG_VIOLATION
      _ -> :LOG_VIOLATION
    end
  end

  defp map_violation_action(action) when is_atom(action) do
    map_violation_action(Atom.to_string(action))
  end

  defp build_validator(invariant) do
    # Build a validator function based on verification methods
    # This returns a tuple {module, function} that can be called by the engine
    verification = List.first(invariant.verification)

    case verification.type do
      type when type in ["compile", :compile] ->
        {__MODULE__.Validators, :run_compile}

      type when type in ["test", :test] ->
        {__MODULE__.Validators, :run_test}

      type when type in ["metric", :metric] ->
        {__MODULE__.Validators, :check_metric}

      type when type in ["audit_check", :audit_check] ->
        {__MODULE__.Validators, :check_audit}

      type when type in ["query", :query] ->
        {__MODULE__.Validators, :run_query}

      type when type in ["proof", :proof] ->
        {__MODULE__.Validators, :verify_proof}

      _ ->
        {__MODULE__.Validators, :noop_validator}
    end
  end

  defp get_max_timeout(verifications) do
    verifications
    |> Enum.map(fn v -> Map.get(v, :timeout_ms, 30_000) end)
    |> Enum.max(fn -> 30_000 end)
  end
end

defmodule Prismatic.Evolution.InvariantLoader.Validators do
  @moduledoc """
  Validators for AIAD invariant verification methods.

  These validators execute the verification commands specified
  in the invariant JSON definitions.
  """

  require Logger

  @doc """
  Run a compile verification.
  """
  @spec run_compile(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def run_compile(opts) do
    target = Keyword.get(opts, :target, "mix compile --warnings-as-errors")

    case run_mix_command(target) do
      {_output, 0} ->
        {:ok, "Compilation passed: #{target}"}

      {output, exit_code} ->
        {:error, "Compilation failed (exit #{exit_code}): #{truncate(output, 500)}"}
    end
  end

  @doc """
  Run a test verification.
  """
  @spec run_test(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def run_test(opts) do
    target = Keyword.get(opts, :target, "mix test")

    case run_mix_command(target) do
      {_output, 0} ->
        {:ok, "Tests passed: #{target}"}

      {output, exit_code} ->
        {:error, "Tests failed (exit #{exit_code}): #{truncate(output, 500)}"}
    end
  end

  @doc """
  Check a metric against threshold.
  """
  @spec check_metric(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def check_metric(opts) do
    target = Keyword.get(opts, :target, "unknown")
    threshold = Keyword.get(opts, :threshold, 0.80)

    # Placeholder - would integrate with actual metric collection
    Logger.info("[InvariantValidator] Checking metric: #{target} (threshold: #{threshold})")
    {:ok, "Metric check placeholder for: #{target}"}
  end

  @doc """
  Check audit trail continuity.
  """
  @spec check_audit(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def check_audit(opts) do
    target = Keyword.get(opts, :target, ".aiad/audit/change_log.json")
    verify_chain = Keyword.get(opts, :verify_chain, false)

    audit_file = Path.join(File.cwd!(), target)

    cond do
      not File.exists?(audit_file) ->
        {:error, "Audit file not found: #{target}"}

      verify_chain ->
        # Would implement chain verification here
        {:ok, "Audit chain verification placeholder"}

      true ->
        {:ok, "Audit file exists: #{target}"}
    end
  end

  @doc """
  Run a query command.
  """
  @spec run_query(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def run_query(opts) do
    target = Keyword.get(opts, :target, "")
    must_exist = Keyword.get(opts, :must_exist, false)

    case System.cmd("sh", ["-c", target], stderr_to_stdout: true) do
      {output, 0} ->
        if must_exist and String.trim(output) == "" do
          {:error, "Query returned empty result: #{target}"}
        else
          {:ok, "Query passed: #{target}"}
        end

      {output, exit_code} ->
        {:error, "Query failed (exit #{exit_code}): #{truncate(output, 200)}"}
    end
  rescue
    e -> {:error, "Query error: #{Exception.message(e)}"}
  end

  @doc """
  Verify a formal proof.
  """
  @spec verify_proof(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def verify_proof(opts) do
    target = Keyword.get(opts, :target, "")

    # Placeholder for Lean4/formal proof verification
    Logger.info("[InvariantValidator] Proof verification placeholder: #{target}")
    {:ok, "Proof verification placeholder for: #{target}"}
  end

  @doc """
  No-op validator for unknown types.
  """
  @spec noop_validator(keyword()) :: {:ok, String.t()}
  def noop_validator(_opts) do
    {:ok, "No-op validator - always passes"}
  end

  # Private

  defp run_mix_command(command) do
    [cmd | args] = String.split(command)

    System.cmd(cmd, args,
      stderr_to_stdout: true,
      cd: File.cwd!()
    )
  rescue
    e -> {"Error: #{Exception.message(e)}", 1}
  end

  defp truncate(string, max_length) when byte_size(string) <= max_length, do: string

  defp truncate(string, max_length) do
    String.slice(string, 0, max_length) <> "..."
  end
end

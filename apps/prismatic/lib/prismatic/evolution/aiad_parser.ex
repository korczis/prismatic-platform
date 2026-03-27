defmodule Prismatic.Evolution.AIADParser do
  @moduledoc """
  AIAD DSL Parser - Deterministic parser for AIAD invariant specification files.

  Parses `.aiad.dsl` files into machine-readable Elixir structures that can be
  consumed by the InvariantEngine and AIADValidator for autonomous validation.

  ## DSL Syntax

  The AIAD DSL uses a block-structured format:

      INVARIANT_LEVEL L0 KILL_SWITCH
      INVARIANT I0.1 "Reproducibility" CRITICAL
        CONDITION: forall (commit, env): build(commit, env) -> artifact DETERMINISTIC
        VALIDATOR: mix_compile_zero_warnings()
        ENFORCEMENT: KILL_SWITCH
        RECOVERY: "recovery procedure here"
        TIMEOUT: 30000
        ENABLED: true
      END_INVARIANT

  ## Usage

      # Parse DSL file
      {:ok, ast} = AIADParser.parse_file(".aiad/invariants/invariants.aiad.dsl")

      # Parse DSL string
      {:ok, ast} = AIADParser.parse("INVARIANT I0.1 ...")

      # Convert to JSON-compatible format
      {:ok, json} = AIADParser.to_json(ast)

      # Convert to InvariantEngine format
      {:ok, engine_format} = AIADParser.to_engine_format(ast)

  ## Determinism Guarantee

  This parser is fully deterministic - same input always produces same output.
  No randomness, no external state dependencies.
  """

  require Logger

  @type parse_result :: {:ok, parsed_dsl()} | {:error, parse_error()}
  @type parsed_dsl :: %{
          metadata: metadata(),
          rate_control: rate_control(),
          kill_switch: kill_switch_config(),
          invariants: %{L0: [invariant()], L1: [invariant()], L2: [invariant()]},
          validators: [validator_def()],
          audit: audit_config()
        }
  @type metadata :: %{
          version: String.t(),
          schema: String.t(),
          doctrine: String.t(),
          doctrine_version: String.t(),
          audit_trail: atom(),
          timestamp: String.t()
        }
  @type rate_control :: %{
          max_evolutions_per_hour: pos_integer(),
          max_evolutions_per_day: pos_integer(),
          burst_limit: pos_integer(),
          check_interval_ms: pos_integer(),
          cooldown_ms: pos_integer()
        }
  @type kill_switch_config :: %{
          enabled: boolean(),
          manual_reset_required: boolean(),
          auto_recovery_after_ms: pos_integer(),
          triggers: [trigger()]
        }
  @type trigger :: %{
          invariant: String.t(),
          consecutive_failures: pos_integer(),
          time_window_ms: pos_integer()
        }
  @type invariant :: %{
          id: String.t(),
          name: String.t(),
          severity: atom(),
          level: atom(),
          condition: String.t(),
          description: String.t(),
          validator: String.t(),
          enforcement: atom(),
          recovery: String.t(),
          adr: String.t(),
          timeout: pos_integer(),
          enabled: boolean(),
          telemetry: telemetry_config(),
          metadata: map()
        }
  @type telemetry_config :: %{event_prefix: String.t(), measurements: [String.t()]}
  @type validator_def :: %{
          name: String.t(),
          module: String.t(),
          function: String.t(),
          args: keyword()
        }
  @type audit_config :: %{
          enabled: boolean(),
          log_path: String.t(),
          json_log_path: String.t(),
          retention_days: pos_integer(),
          fields: [String.t()]
        }
  @type parse_error :: {:parse_error, String.t(), pos_integer()} | {:file_error, term()}

  @default_dsl_path ".aiad/invariants/invariants.aiad.dsl"

  # Parser State
  defmodule State do
    @moduledoc false
    defstruct [
      :lines,
      :current_line,
      :line_num,
      :current_level,
      :current_enforcement,
      metadata: %{},
      rate_control: %{},
      kill_switch: %{},
      invariants: %{L0: [], L1: [], L2: []},
      validators: [],
      audit: %{},
      errors: []
    ]
  end

  # Public API

  @doc """
  Parse the default AIAD DSL file.
  """
  @spec parse_default() :: parse_result()
  def parse_default do
    path = Path.join(File.cwd!(), @default_dsl_path)
    parse_file(path)
  end

  @doc """
  Parse an AIAD DSL file.
  """
  @spec parse_file(String.t()) :: parse_result()
  def parse_file(path) do
    case File.read(path) do
      {:ok, content} ->
        Logger.info("[AIADParser] Parsing DSL file: #{path}")
        parse(content)

      {:error, reason} ->
        Logger.error("[AIADParser] Failed to read file #{path}: #{inspect(reason)}")
        {:error, {:file_error, reason}}
    end
  end

  @doc """
  Parse AIAD DSL content string.
  """
  @spec parse(String.t()) :: parse_result()
  def parse(content) when is_binary(content) do
    lines =
      content
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.map(fn {line, num} -> {String.trim(line), num} end)
      |> Enum.reject(fn {line, _} -> line == "" or String.starts_with?(line, "#") end)

    initial_state = %State{lines: lines, current_line: nil, line_num: 0}

    case parse_blocks(initial_state) do
      %State{errors: []} = state ->
        result = build_result(state)

        Logger.info(
          "[AIADParser] Successfully parsed DSL: #{count_invariants(result)} invariants"
        )

        {:ok, result}

      %State{errors: errors} ->
        first_error = List.first(errors)
        Logger.error("[AIADParser] Parse error: #{inspect(first_error)}")
        {:error, first_error}
    end
  end

  @doc """
  Convert parsed DSL to JSON-compatible map.
  """
  @spec to_json(parsed_dsl()) :: {:ok, map()} | {:error, term()}
  def to_json(parsed) do
    json = %{
      version: Map.get(parsed.metadata, :version, "1.0.0"),
      invariants: flatten_invariants(parsed.invariants),
      enforcement: %{
        enabled: true,
        strict_mode: true,
        kill_switch_active: false,
        evolution_rate: %{
          lambda: 1.0,
          min_lambda: 0.0,
          max_lambda: 1.0,
          decay_on_failure: 0.5,
          recovery_rate: 0.1
        }
      },
      rate_control: parsed.rate_control,
      kill_switch: parsed.kill_switch
    }

    {:ok, json}
  end

  @doc """
  Convert parsed DSL to InvariantEngine format.
  """
  @spec to_engine_format(parsed_dsl()) :: {:ok, map()} | {:error, term()}
  def to_engine_format(parsed) do
    engine_format =
      parsed.invariants
      |> Enum.map(fn {level, invariants} ->
        converted =
          Enum.map(invariants, fn inv ->
            validator_def = find_validator(inv.validator, parsed.validators)

            %{
              id: inv.id,
              name: inv.name,
              description: inv.description,
              enforcement_action: inv.enforcement,
              validator: build_validator_tuple(validator_def),
              timeout_ms: inv.timeout
            }
          end)

        {level, converted}
      end)
      |> Map.new()

    {:ok, engine_format}
  end

  @doc """
  Validate DSL syntax without full parsing.
  """
  @spec validate_syntax(String.t()) :: :ok | {:error, [String.t()]}
  def validate_syntax(content) do
    case parse(content) do
      {:ok, _} -> :ok
      {:error, error} -> {:error, [format_error(error)]}
    end
  end

  @doc """
  Get statistics about parsed DSL.
  """
  @spec get_stats(parsed_dsl()) :: map()
  def get_stats(parsed) do
    %{
      version: parsed.metadata[:version],
      invariant_count: count_invariants(parsed),
      by_level: %{
        L0: length(parsed.invariants[:L0] || []),
        L1: length(parsed.invariants[:L1] || []),
        L2: length(parsed.invariants[:L2] || [])
      },
      validator_count: length(parsed.validators),
      audit_enabled: Map.get(parsed.audit, :enabled, false)
    }
  end

  # Private Parsing Functions

  defp parse_blocks(%State{lines: []} = state), do: state

  defp parse_blocks(%State{lines: [{line, num} | rest]} = state) do
    state = %{state | current_line: line, line_num: num, lines: rest}

    new_state =
      cond do
        String.starts_with?(line, "METADATA") ->
          parse_metadata_block(state)

        String.starts_with?(line, "RATE_CONTROL") ->
          parse_rate_control_block(state)

        String.starts_with?(line, "KILL_SWITCH") ->
          parse_kill_switch_block(state)

        String.starts_with?(line, "INVARIANT_LEVEL") ->
          parse_invariant_level(state)

        String.starts_with?(line, "INVARIANT ") ->
          parse_invariant_block(state)

        String.starts_with?(line, "VALIDATORS") ->
          parse_validators_block(state)

        String.starts_with?(line, "AUDIT") ->
          parse_audit_block(state)

        true ->
          state
      end

    parse_blocks(new_state)
  end

  defp parse_metadata_block(state) do
    {metadata_lines, rest} = take_until_end(state.lines, "END_METADATA")

    metadata =
      metadata_lines
      |> Enum.map(&parse_key_value/1)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    %{state | metadata: metadata, lines: rest}
  end

  defp parse_rate_control_block(state) do
    {control_lines, rest} = take_until_end(state.lines, "END_RATE_CONTROL")

    rate_control =
      control_lines
      |> Enum.map(&parse_key_value/1)
      |> Enum.reject(&is_nil/1)
      |> Map.new()
      |> atomize_keys()
      |> convert_numeric_values()

    %{state | rate_control: rate_control, lines: rest}
  end

  defp parse_kill_switch_block(state) do
    {switch_lines, rest} = take_until_end(state.lines, "END_KILL_SWITCH")

    # Parse triggers separately
    {triggers, other_lines} = extract_triggers(switch_lines)

    kill_switch =
      other_lines
      |> Enum.map(&parse_key_value/1)
      |> Enum.reject(&is_nil/1)
      |> Map.new()
      |> atomize_keys()
      |> convert_boolean_values()
      |> convert_numeric_values()
      |> Map.put(:triggers, triggers)

    %{state | kill_switch: kill_switch, lines: rest}
  end

  defp parse_invariant_level(state) do
    case parse_level_line(state.current_line) do
      {:ok, level, enforcement} ->
        %{state | current_level: level, current_enforcement: enforcement}

      :error ->
        add_error(state, "Invalid INVARIANT_LEVEL format")
    end
  end

  defp parse_invariant_block(state) do
    case parse_invariant_header(state.current_line) do
      {:ok, id, name, severity} ->
        {inv_lines, rest} = take_until_end(state.lines, "END_INVARIANT")
        invariant = build_invariant(id, name, severity, inv_lines, state)

        level = state.current_level || :L0
        current_list = state.invariants[level] || []
        updated_invariants = Map.put(state.invariants, level, current_list ++ [invariant])

        %{state | invariants: updated_invariants, lines: rest}

      :error ->
        add_error(state, "Invalid INVARIANT format")
    end
  end

  defp parse_validators_block(state) do
    {validator_lines, rest} = take_until_end(state.lines, "END_VALIDATORS")

    validators = parse_validator_functions(validator_lines)

    %{state | validators: validators, lines: rest}
  end

  defp parse_audit_block(state) do
    {audit_lines, rest} = take_until_end(state.lines, "END_AUDIT")

    # Extract fields separately
    {fields, other_lines} = extract_audit_fields(audit_lines)

    audit =
      other_lines
      |> Enum.map(&parse_key_value/1)
      |> Enum.reject(&is_nil/1)
      |> Map.new()
      |> atomize_keys()
      |> convert_boolean_values()
      |> convert_numeric_values()
      |> Map.put(:fields, fields)

    %{state | audit: audit, lines: rest}
  end

  # Helper Functions

  defp take_until_end(lines, end_marker) do
    {block_lines, rest} =
      Enum.split_while(lines, fn {line, _} ->
        not String.starts_with?(line, end_marker)
      end)

    # Skip the end marker line
    rest = if Enum.any?(rest), do: tl(rest), else: []

    block_lines_only = Enum.map(block_lines, fn {line, _} -> line end)
    {block_lines_only, rest}
  end

  # Parse a key-value line into an atom-value tuple.
  # Safety Guarantees:
  # - Uses whitelist-based atom conversion to prevent atom table overflow
  # - Only creates atoms for known AIAD DSL keys
  # - Falls back to :unknown for unrecognized keys
  @spec parse_key_value(String.t()) :: {atom(), String.t()} | nil
  defp parse_key_value(line) do
    case String.split(line, ":", parts: 2) do
      [key, value] ->
        key = key |> String.trim() |> String.downcase() |> String.replace(" ", "_")
        value = String.trim(value) |> strip_quotes()
        key_atom = safe_dsl_key_atom(key)
        {key_atom, value}

      _ ->
        nil
    end
  end

  # Safe atom conversion for AIAD DSL keys with comprehensive whitelist
  @valid_dsl_keys ~w[
    condition validator enforcement recovery timeout enabled
    invariant_level level description priority status
    meta_level meta_enforcement meta_validator
  ]

  @spec safe_dsl_key_atom(String.t()) :: atom()
  defp safe_dsl_key_atom(key) when key in @valid_dsl_keys do
    String.to_existing_atom(key)
  end

  defp safe_dsl_key_atom(_unknown_key) do
    :unknown
  end

  # Parse an INVARIANT_LEVEL line with safety guarantees.
  # Safety Guarantees:
  # - Only accepts valid AIAD levels (L0, L1, L2)
  # - Uses whitelist-based atom conversion for enforcement levels
  # - No unbounded atom creation from user input
  @spec parse_level_line(String.t()) :: {:ok, atom(), atom()} | :error
  defp parse_level_line(line) do
    case String.split(line, " ", parts: 3) do
      ["INVARIANT_LEVEL", level, enforcement] ->
        level_atom = safe_level_atom(level)
        enforcement_atom = safe_enforcement_atom(enforcement)

        if level_atom != :invalid and enforcement_atom != :invalid do
          {:ok, level_atom, enforcement_atom}
        else
          :error
        end

      _ ->
        :error
    end
  end

  # Safe level atom conversion with strict whitelist
  @valid_levels ~w[L0 L1 L2]

  @spec safe_level_atom(String.t()) :: atom()
  defp safe_level_atom(level) when level in @valid_levels do
    String.to_existing_atom(level)
  end

  defp safe_level_atom(_invalid_level), do: :invalid

  # Safe enforcement atom conversion with comprehensive whitelist
  @valid_enforcements ~w[
    KILL_SWITCH WARN BLOCK NOTIFY ALERT CRITICAL
    kill_switch warn block notify alert critical
  ]

  @spec safe_enforcement_atom(String.t()) :: atom()
  defp safe_enforcement_atom(enforcement) do
    normalized = String.downcase(enforcement)

    if normalized in @valid_enforcements do
      String.to_existing_atom(normalized)
    else
      :invalid
    end
  end

  # Parse an INVARIANT header line with safety guarantees.
  # Safety Guarantees:
  # - Uses whitelist-based atom conversion for severity levels
  # - No unbounded atom creation from user input
  # - Only accepts valid AIAD severity levels
  @spec parse_invariant_header(String.t()) :: {:ok, String.t(), String.t(), atom()} | :error
  defp parse_invariant_header(line) do
    # INVARIANT I0.1 "Reproducibility" CRITICAL
    regex = ~r/INVARIANT\s+(\S+)\s+"([^"]+)"\s+(\w+)/

    case Regex.run(regex, line) do
      [_, id, name, severity] ->
        severity_atom = safe_severity_atom(severity)

        if severity_atom != :invalid do
          {:ok, id, name, severity_atom}
        else
          :error
        end

      _ ->
        :error
    end
  end

  # Safe severity atom conversion with comprehensive whitelist
  @valid_severities ~w[
    CRITICAL HIGH MEDIUM LOW INFO WARN WARNING
    critical high medium low info warn warning
  ]

  @spec safe_severity_atom(String.t()) :: atom()
  defp safe_severity_atom(severity) do
    normalized = String.downcase(severity)

    if normalized in @valid_severities do
      String.to_existing_atom(normalized)
    else
      :invalid
    end
  end

  defp build_invariant(id, name, severity, lines, state) do
    # Parse main fields
    fields =
      lines
      |> Enum.reject(fn line ->
        String.starts_with?(line, "TELEMETRY") or
          String.starts_with?(line, "END_TELEMETRY") or
          String.starts_with?(line, "METADATA") or
          String.starts_with?(line, "END_METADATA") or
          String.starts_with?(line, "EVENT_PREFIX") or
          String.starts_with?(line, "MEASUREMENTS") or
          String.starts_with?(line, "PRIORITY") or
          String.starts_with?(line, "CRITICAL") or
          String.starts_with?(line, "FIRST_DEFINED") or
          String.starts_with?(line, "AUTHOR") or
          String.starts_with?(line, "THRESHOLD_PCT") or
          String.starts_with?(line, "MAX_DELTA")
      end)
      |> Enum.map(&parse_key_value/1)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    # Parse telemetry
    telemetry = parse_nested_block(lines, "TELEMETRY", "END_TELEMETRY")

    # Parse metadata
    inv_metadata = parse_nested_block(lines, "METADATA", "END_METADATA")

    %{
      id: id,
      name: name,
      severity: severity,
      level: state.current_level || :L0,
      condition: Map.get(fields, :condition, ""),
      description: Map.get(fields, :description, ""),
      validator: Map.get(fields, :validator, ""),
      enforcement: parse_enforcement(Map.get(fields, :enforcement, "LOG_VIOLATION")),
      recovery: Map.get(fields, :recovery, ""),
      adr: Map.get(fields, :adr, ""),
      timeout: parse_int(Map.get(fields, :timeout, "30000")),
      enabled: parse_bool(Map.get(fields, :enabled, "true")),
      telemetry: telemetry,
      metadata: inv_metadata
    }
  end

  defp parse_nested_block(lines, start_marker, end_marker) do
    in_block = false

    lines
    |> Enum.reduce({in_block, []}, fn line, {in_block, acc} ->
      cond do
        String.starts_with?(line, start_marker) ->
          {true, acc}

        String.starts_with?(line, end_marker) ->
          {false, acc}

        in_block ->
          case parse_key_value(line) do
            nil -> {in_block, acc}
            kv -> {in_block, [kv | acc]}
          end

        true ->
          {in_block, acc}
      end
    end)
    |> elem(1)
    |> Map.new()
  end

  defp parse_validator_functions(lines) do
    lines
    |> Enum.chunk_by(fn line -> String.starts_with?(line, "FUNCTION ") end)
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [header_lines, body_lines] ->
        case header_lines do
          [header | _] ->
            case parse_function_header(header) do
              {:ok, name} ->
                validator = parse_function_body(name, body_lines)
                [validator]

              :error ->
                []
            end

          _ ->
            []
        end

      _ ->
        []
    end)
  end

  defp parse_function_header(line) do
    regex = ~r/FUNCTION\s+(\w+)\(\)/

    case Regex.run(regex, line) do
      [_, name] -> {:ok, name}
      _ -> :error
    end
  end

  defp parse_function_body(name, lines) do
    fields =
      lines
      |> Enum.reject(fn line -> String.starts_with?(line, "END_FUNCTION") end)
      |> Enum.map(&parse_key_value/1)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    %{
      name: name,
      module: Map.get(fields, :module, ""),
      function: Map.get(fields, :elixir_function, ""),
      args: parse_args(Map.get(fields, :args, "[]"))
    }
  end

  defp extract_triggers(lines) do
    {_in_triggers, triggers, other} =
      Enum.reduce(lines, {false, [], []}, fn line, {in_triggers, triggers, other} ->
        cond do
          String.starts_with?(line, "TRIGGERS:") ->
            {true, triggers, other}

          String.starts_with?(line, "END_TRIGGERS") ->
            {false, triggers, other}

          in_triggers and String.starts_with?(line, "- INVARIANT:") ->
            trigger = parse_trigger_line(line)
            {true, [trigger | triggers], other}

          in_triggers ->
            {true, triggers, other}

          true ->
            {false, triggers, [line | other]}
        end
      end)

    {Enum.reverse(triggers), Enum.reverse(other)}
  end

  defp parse_trigger_line(line) do
    # Parse: - INVARIANT: I0.1, CONSECUTIVE_FAILURES: 1, TIME_WINDOW_MS: 60000
    parts =
      line
      |> String.replace("- ", "")
      |> String.split(", ")
      |> Enum.map(fn part ->
        case String.split(part, ": ", parts: 2) do
          [key, value] -> {String.downcase(key) |> String.to_existing_atom(), String.trim(value)}
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    %{
      invariant: Map.get(parts, :invariant, ""),
      consecutive_failures: parse_int(Map.get(parts, :consecutive_failures, "1")),
      time_window_ms: parse_int(Map.get(parts, :time_window_ms, "60000"))
    }
  end

  defp extract_audit_fields(lines) do
    {_in_fields, fields, other} =
      Enum.reduce(lines, {false, [], []}, fn line, {in_fields, fields, other} ->
        cond do
          String.starts_with?(line, "FIELDS:") ->
            {true, fields, other}

          String.starts_with?(line, "END_FIELDS") ->
            {false, fields, other}

          in_fields and String.starts_with?(line, "- ") ->
            field = line |> String.replace("- ", "") |> String.trim()
            {true, [field | fields], other}

          in_fields ->
            {true, fields, other}

          true ->
            {false, fields, [line | other]}
        end
      end)

    {Enum.reverse(fields), Enum.reverse(other)}
  end

  defp build_result(state) do
    %{
      metadata: state.metadata,
      rate_control: state.rate_control,
      kill_switch: state.kill_switch,
      invariants: state.invariants,
      validators: state.validators,
      audit: state.audit
    }
  end

  defp flatten_invariants(invariants) do
    Enum.flat_map(invariants, fn {level, invs} ->
      Enum.map(invs, fn inv ->
        %{
          id: inv.id,
          level: Atom.to_string(level),
          name: inv.name,
          statement: inv.condition,
          description: inv.description,
          verification: [
            %{
              type: "validator",
              target: inv.validator,
              timeout_ms: inv.timeout
            }
          ],
          on_violation: map_enforcement_to_action(inv.enforcement),
          recovery_procedure: inv.recovery,
          adr_reference: inv.adr,
          enabled: inv.enabled,
          metadata: inv.metadata
        }
      end)
    end)
  end

  defp find_validator(validator_name, validators) do
    # Extract function name from "function_name()"
    name =
      validator_name
      |> String.replace("()", "")
      |> String.trim()

    Enum.find(validators, fn v -> v.name == name end)
  end

  defp build_validator_tuple(nil) do
    {Prismatic.Evolution.AIADValidator.Validators, :noop_validator}
  end

  defp build_validator_tuple(validator_def) do
    module =
      validator_def.module
      |> String.split(".")
      |> Enum.map(&String.to_existing_atom/1)
      |> Module.concat()

    function = String.to_existing_atom(validator_def.function)

    {module, function}
  end

  defp parse_enforcement(value) when is_binary(value) do
    case String.upcase(value) do
      "KILL_SWITCH" -> :KILL_SWITCH
      "BLOCK_EVOLUTION" -> :BLOCK_EVOLUTION
      "LOG_VIOLATION" -> :LOG_VIOLATION
      "AUTO_CORRECT" -> :AUTO_CORRECT
      _ -> :LOG_VIOLATION
    end
  end

  defp map_enforcement_to_action(enforcement) do
    case enforcement do
      :KILL_SWITCH -> "halt_evolution"
      :BLOCK_EVOLUTION -> "rollback_change"
      :LOG_VIOLATION -> "log_warning"
      :AUTO_CORRECT -> "auto_correct"
      _ -> "log_warning"
    end
  end

  defp strip_quotes(value) do
    value
    |> String.trim_leading("\"")
    |> String.trim_trailing("\"")
  end

  defp atomize_keys(map) do
    Map.new(map, fn
      {key, value} when is_binary(key) ->
        atom_key =
          key |> String.downcase() |> String.replace(" ", "_") |> String.to_existing_atom()

        {atom_key, value}

      {key, value} ->
        {key, value}
    end)
  end

  defp convert_boolean_values(map) do
    Map.new(map, fn
      {key, "true"} -> {key, true}
      {key, "false"} -> {key, false}
      {key, value} -> {key, value}
    end)
  end

  defp convert_numeric_values(map) do
    Map.new(map, fn
      {key, value} when is_binary(value) ->
        case Integer.parse(value) do
          {int, ""} -> {key, int}
          _ -> {key, value}
        end

      {key, value} ->
        {key, value}
    end)
  end

  defp parse_int(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> 30_000
    end
  end

  defp parse_int(value) when is_integer(value), do: value
  defp parse_int(_), do: 30_000

  defp parse_bool("true"), do: true
  defp parse_bool("false"), do: false
  defp parse_bool(true), do: true
  defp parse_bool(false), do: false
  defp parse_bool(_), do: true

  defp parse_args(args_string) when is_binary(args_string) do
    # Simple argument parsing - expects [key: value, key: value]
    args_string
    |> String.trim_leading("[")
    |> String.trim_trailing("]")
    |> String.split(", ")
    |> Enum.map(fn pair ->
      case String.split(pair, ": ", parts: 2) do
        [key, value] ->
          {String.to_existing_atom(key), parse_arg_value(value)}

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_args(_), do: []

  defp parse_arg_value(value) do
    cond do
      value == "true" -> true
      value == "false" -> false
      String.starts_with?(value, ":") -> String.to_existing_atom(String.trim_leading(value, ":"))
      String.starts_with?(value, "[") -> parse_list_value(value)
      match?({_, ""}, Integer.parse(value)) -> String.to_integer(value)
      true -> strip_quotes(value)
    end
  end

  defp parse_list_value(value) do
    value
    |> String.trim_leading("[")
    |> String.trim_trailing("]")
    |> String.split(", ")
    |> Enum.map(fn item ->
      item = String.trim(item)

      cond do
        String.starts_with?(item, ":") -> String.to_existing_atom(String.trim_leading(item, ":"))
        true -> strip_quotes(item)
      end
    end)
  end

  defp count_invariants(parsed) do
    parsed.invariants
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end

  defp add_error(state, message) do
    error = {:parse_error, message, state.line_num}
    %{state | errors: [error | state.errors]}
  end

  defp format_error({:parse_error, message, line_num}) do
    "Line #{line_num}: #{message}"
  end

  defp format_error({:file_error, reason}) do
    "File error: #{inspect(reason)}"
  end
end

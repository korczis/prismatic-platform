defmodule Prismatic.Blitzkrieg.QualityGates do
  @moduledoc """
  Quality gate verification system for Blitzkrieg Perfecta lane execution.

  Provides deterministic verification of lane execution results through a composable
  gate system supporting completion checks, schema validation, and business rules.

  ## Gate Types

  - **Completion Gates**: Verify all required steps finished
  - **Schema Gates**: Validate output matches expected JSON schema
  - **Bounds Gates**: Verify numeric values within valid ranges
  - **Business Gates**: Custom domain-specific validation rules

  ## Gate Chaining

  Gates are executed in sequence with fail-fast behavior:

      {:ok, result} = QualityGates.verify_all(lane_result, [
        {:completion, %{required_steps: ["osint", "analysis", "synthesis"]}},
        {:schema, %{schema: investigation_schema()}},
        {:bounds, %{field: [:risk_score], min: 0.0, max: 1.0}}
      ])

  ## Telemetry

  Emits telemetry events for monitoring:

  - `[:prismatic, :blitzkrieg, :gate, :checked]` - Gate verification completed
  - `[:prismatic, :blitzkrieg, :gate, :passed]` - Gate passed
  - `[:prismatic, :blitzkrieg, :gate, :failed]` - Gate failed

  ## Strictness Levels

  - `:strict` - All gates must pass (default)
  - `:lenient` - Warnings on soft failures, errors on hard failures
  - `:permissive` - Log all failures but continue execution

  ## Usage Examples

      # Define gates for ARCHER_FAST_INVESTIGATE lane
      gates = [
        {:completion, %{required_steps: ["dns_lookup", "domain_intel", "risk_assessment"]}},
        {:schema, %{schema: investigation_result_schema()}},
        {:bounds, %{field: [:risk_score], min: 0.0, max: 1.0}}
      ]

      # Verify lane result
      case QualityGates.verify_all(lane_result, gates) do
        {:ok, verified_result} ->
          # Proceed with verified result
          {:ok, verified_result}

        {:error, %{gate: gate_name, reason: reason, details: details}} ->
          # Handle verification failure
          {:error, {:gate_failed, gate_name, reason}}
      end

  """

  require Logger

  # ============================================================================
  # Type Definitions
  # ============================================================================

  @type gate_name :: :completion | :schema | :bounds | :business | atom()
  @type gate_config :: map()
  @type gate_spec :: {gate_name(), gate_config()}

  @type gate_result ::
          {:pass, map()}
          | {:fail, %{reason: String.t(), details: map()}}
          | {:warning, %{reason: String.t(), details: map()}}

  @type verification_result ::
          {:ok, map()}
          | {:error, %{gate: gate_name(), reason: String.t(), details: map()}}

  @type strictness :: :strict | :lenient | :permissive

  @type lane_result :: %{
          run_id: String.t(),
          lane_id: String.t(),
          status: atom(),
          steps: map(),
          output: map(),
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Verify lane result against a list of quality gates.

  Executes gates in sequence with fail-fast behavior for strict mode.

  ## Parameters

    - `lane_result` - The lane execution result to verify
    - `gates` - List of gate specifications `[{gate_name, config}, ...]`
    - `opts` - Options:
      - `:strictness` - `:strict` (default), `:lenient`, or `:permissive`
      - `:context` - Additional context passed to gates

  ## Returns

    - `{:ok, verified_result}` - All gates passed
    - `{:error, failure_details}` - Gate verification failed

  ## Examples

      iex> gates = [{:completion, %{required_steps: ["step1", "step2"]}}]
      iex> result = %{steps: %{"step1" => %{status: :completed}, "step2" => %{status: :completed}}}
      iex> {:ok, _verified} = QualityGates.verify_all(result, gates)

  """
  @spec verify_all(lane_result(), [gate_spec()], keyword()) :: verification_result()
  def verify_all(lane_result, gates, opts \\ []) do
    strictness = Keyword.get(opts, :strictness, :strict)
    context = Keyword.get(opts, :context, %{})

    start_time = System.monotonic_time(:microsecond)

    {final_result, warnings} =
      Enum.reduce_while(gates, {{:ok, lane_result}, []}, fn {gate_name, config},
                                                            {{:ok, result}, warnings} ->
        gate_start = System.monotonic_time(:microsecond)

        case verify_gate(gate_name, result, config, context) do
          {:pass, gate_details} ->
            emit_gate_telemetry(:passed, gate_name, gate_start, gate_details)
            {:cont, {{:ok, result}, warnings}}

          {:warning, warning_details} ->
            emit_gate_telemetry(:warning, gate_name, gate_start, warning_details)

            case strictness do
              :strict ->
                {:halt, {{:error, Map.put(warning_details, :gate, gate_name)}, warnings}}

              _ ->
                {:cont, {{:ok, result}, [warning_details | warnings]}}
            end

          {:fail, failure_details} ->
            emit_gate_telemetry(:failed, gate_name, gate_start, failure_details)

            case strictness do
              :permissive ->
                Logger.warning(
                  "Gate #{gate_name} failed (permissive mode): #{failure_details.reason}"
                )

                {:cont, {{:ok, result}, [failure_details | warnings]}}

              _ ->
                {:halt, {{:error, Map.put(failure_details, :gate, gate_name)}, warnings}}
            end
        end
      end)

    duration_us = System.monotonic_time(:microsecond) - start_time

    emit_verification_telemetry(final_result, gates, duration_us, warnings)

    case final_result do
      {:ok, result} ->
        {:ok,
         Map.merge(result, %{
           __gate_metadata__: %{
             gates_checked: length(gates),
             warnings: Enum.reverse(warnings),
             duration_us: duration_us,
             strictness: strictness
           }
         })}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Verify a single gate against lane result.

  ## Parameters

    - `gate_name` - Type of gate to verify
    - `lane_result` - The lane execution result
    - `config` - Gate-specific configuration
    - `context` - Additional context

  ## Returns

    - `{:pass, details}` - Gate passed
    - `{:fail, details}` - Gate failed
    - `{:warning, details}` - Gate soft failure

  """
  @spec verify_gate(gate_name(), lane_result(), gate_config(), map()) :: gate_result()
  def verify_gate(gate_name, lane_result, config, context \\ %{}) do
    case gate_name do
      :completion -> verify_completion_gate(lane_result, config, context)
      :schema -> verify_schema_gate(lane_result, config, context)
      :bounds -> verify_bounds_gate(lane_result, config, context)
      :business -> verify_business_gate(lane_result, config, context)
      custom_gate -> verify_custom_gate(custom_gate, lane_result, config, context)
    end
  end

  # ============================================================================
  # Gate Implementations
  # ============================================================================

  @doc """
  Verify all required steps completed successfully.

  ## Config

    - `:required_steps` - List of step IDs that must be completed
    - `:allow_partial` - If true, allow some steps to fail (default: false)
    - `:min_success_rate` - Minimum percentage of steps that must succeed (0.0-1.0)

  ## Examples

      iex> config = %{required_steps: ["dns", "whois", "risk"]}
      iex> result = %{steps: %{"dns" => %{status: :completed}, "whois" => %{status: :completed}, "risk" => %{status: :completed}}}
      iex> {:pass, _} = QualityGates.verify_completion_gate(result, config, %{})

  """
  @spec verify_completion_gate(lane_result(), gate_config(), map()) :: gate_result()
  def verify_completion_gate(lane_result, config, _context) do
    required_steps = Map.get(config, :required_steps, [])
    allow_partial = Map.get(config, :allow_partial, false)
    min_success_rate = Map.get(config, :min_success_rate, 1.0)

    steps = Map.get(lane_result, :steps, %{})

    {completed, failed, missing} =
      Enum.reduce(required_steps, {[], [], []}, fn step_id, {completed, failed, missing} ->
        case Map.get(steps, step_id) do
          nil ->
            {completed, failed, [step_id | missing]}

          %{status: status} when status in [:completed, :success] ->
            {[step_id | completed], failed, missing}

          %{status: status} ->
            {completed, [{step_id, status} | failed], missing}

          step_data when is_map(step_data) ->
            # Handle step without explicit status
            {[step_id | completed], failed, missing}
        end
      end)

    total = length(required_steps)
    completed_count = length(completed)
    success_rate = if total > 0, do: completed_count / total, else: 1.0

    cond do
      missing != [] and not allow_partial ->
        {:fail,
         %{
           reason: "Missing required steps",
           details: %{
             missing_steps: Enum.reverse(missing),
             completed_steps: Enum.reverse(completed),
             failed_steps: Enum.reverse(failed)
           }
         }}

      failed != [] and not allow_partial ->
        {:fail,
         %{
           reason: "Required steps failed",
           details: %{
             failed_steps: Enum.reverse(failed),
             completed_steps: Enum.reverse(completed),
             missing_steps: Enum.reverse(missing)
           }
         }}

      success_rate < min_success_rate ->
        {:fail,
         %{
           reason: "Success rate below threshold",
           details: %{
             success_rate: success_rate,
             required_rate: min_success_rate,
             completed_count: completed_count,
             total_required: total
           }
         }}

      failed != [] or missing != [] ->
        # Partial success in lenient mode
        {:warning,
         %{
           reason: "Partial completion",
           details: %{
             success_rate: success_rate,
             completed_steps: Enum.reverse(completed),
             failed_steps: Enum.reverse(failed),
             missing_steps: Enum.reverse(missing)
           }
         }}

      true ->
        {:pass,
         %{
           completed_steps: Enum.reverse(completed),
           total_steps: total,
           success_rate: success_rate
         }}
    end
  end

  @doc """
  Validate output matches expected JSON schema.

  ## Config

    - `:schema` - Map defining expected structure
    - `:required_fields` - List of fields that must be present
    - `:field_types` - Map of field paths to expected types

  ## Schema Structure

      %{
        required_fields: ["id", "risk_score", "summary"],
        field_types: %{
          [:risk_score] => :float,
          [:findings] => :list,
          [:metadata, :timestamp] => :datetime
        }
      }

  """
  @spec verify_schema_gate(lane_result(), gate_config(), map()) :: gate_result()
  def verify_schema_gate(lane_result, config, _context) do
    output = Map.get(lane_result, :output, %{})
    schema = Map.get(config, :schema, %{})
    required_fields = Map.get(schema, :required_fields, Map.get(config, :required_fields, []))
    field_types = Map.get(schema, :field_types, Map.get(config, :field_types, %{}))

    # Check required fields
    missing_fields =
      required_fields
      |> Enum.reject(fn field ->
        field_path = if is_list(field), do: field, else: [field]
        get_in_safe(output, field_path) != nil
      end)

    # Check field types
    type_errors =
      field_types
      |> Enum.reduce([], fn {field_path, expected_type}, errors ->
        path = if is_list(field_path), do: field_path, else: [field_path]
        value = get_in_safe(output, path)

        if value != nil and not type_matches?(value, expected_type) do
          [{path, expected_type, typeof(value)} | errors]
        else
          errors
        end
      end)

    cond do
      missing_fields != [] ->
        {:fail,
         %{
           reason: "Missing required fields",
           details: %{
             missing_fields: missing_fields,
             present_fields: Map.keys(output)
           }
         }}

      type_errors != [] ->
        {:fail,
         %{
           reason: "Field type mismatch",
           details: %{
             type_errors:
               Enum.map(type_errors, fn {path, expected, actual} ->
                 %{path: path, expected: expected, actual: actual}
               end)
           }
         }}

      true ->
        {:pass,
         %{
           validated_fields: length(required_fields),
           type_checks: length(Map.keys(field_types))
         }}
    end
  end

  @doc """
  Verify numeric values within valid ranges.

  ## Config

    - `:field` - Field path (list of keys) to the value
    - `:min` - Minimum allowed value (inclusive)
    - `:max` - Maximum allowed value (inclusive)
    - `:allow_nil` - Allow nil values (default: false)

  ## Examples

      iex> config = %{field: [:risk_score], min: 0.0, max: 1.0}
      iex> result = %{output: %{risk_score: 0.75}}
      iex> {:pass, _} = QualityGates.verify_bounds_gate(result, config, %{})

  """
  @spec verify_bounds_gate(lane_result(), gate_config(), map()) :: gate_result()
  def verify_bounds_gate(lane_result, config, _context) do
    field_path = Map.get(config, :field, [])
    min_value = Map.get(config, :min)
    max_value = Map.get(config, :max)
    allow_nil = Map.get(config, :allow_nil, false)

    # Try output first, then top-level
    output = Map.get(lane_result, :output, %{})
    value = get_in_safe(output, field_path) || get_in_safe(lane_result, field_path)

    cond do
      value == nil and allow_nil ->
        {:pass, %{field: field_path, value: nil, bounds: {min_value, max_value}}}

      value == nil ->
        {:fail,
         %{
           reason: "Required field is nil",
           details: %{field: field_path, expected_bounds: {min_value, max_value}}
         }}

      not is_number(value) ->
        {:fail,
         %{
           reason: "Field is not numeric",
           details: %{field: field_path, value: value, type: typeof(value)}
         }}

      min_value != nil and value < min_value ->
        {:fail,
         %{
           reason: "Value below minimum",
           details: %{field: field_path, value: value, min: min_value, max: max_value}
         }}

      max_value != nil and value > max_value ->
        {:fail,
         %{
           reason: "Value above maximum",
           details: %{field: field_path, value: value, min: min_value, max: max_value}
         }}

      true ->
        {:pass, %{field: field_path, value: value, bounds: {min_value, max_value}}}
    end
  end

  @doc """
  Verify business rules using custom validation function.

  ## Config

    - `:validator` - Function `(lane_result, context) -> gate_result()`
    - `:rule_name` - Name of the business rule being checked
    - `:params` - Additional parameters for the validator

  ## Examples

      iex> config = %{
      ...>   rule_name: "risk_findings_consistency",
      ...>   validator: &MyValidator.check_risk_findings/2
      ...> }
      iex> QualityGates.verify_business_gate(result, config, %{})

  """
  @spec verify_business_gate(lane_result(), gate_config(), map()) :: gate_result()
  def verify_business_gate(lane_result, config, context) do
    validator = Map.get(config, :validator)
    rule_name = Map.get(config, :rule_name, "custom_business_rule")
    params = Map.get(config, :params, %{})

    if is_function(validator, 2) do
      try do
        context_with_params = Map.merge(context, %{params: params, rule_name: rule_name})

        case validator.(lane_result, context_with_params) do
          {:pass, details} ->
            {:pass, Map.put(details, :rule_name, rule_name)}

          {:fail, details} ->
            {:fail, Map.put(details, :rule_name, rule_name)}

          {:warning, details} ->
            {:warning, Map.put(details, :rule_name, rule_name)}

          true ->
            {:pass, %{rule_name: rule_name}}

          false ->
            {:fail, %{reason: "Business rule failed", details: %{rule_name: rule_name}}}

          other ->
            {:fail,
             %{
               reason: "Invalid validator return",
               details: %{rule_name: rule_name, returned: inspect(other)}
             }}
        end
      rescue
        error ->
          {:fail,
           %{
             reason: "Validator raised exception",
             details: %{rule_name: rule_name, error: Exception.message(error)}
           }}
      end
    else
      {:fail,
       %{
         reason: "Invalid validator function",
         details: %{rule_name: rule_name, validator_type: typeof(validator)}
       }}
    end
  end

  @doc """
  Verify using a custom gate module.

  Custom gates must implement `verify/3` callback:

      defmodule MyCustomGate do
        def verify(lane_result, config, context) do
          # Return {:pass, details} | {:fail, details} | {:warning, details}
        end
      end

  ## Config

    - `:module` - Module implementing custom gate
    - Additional config passed to module's verify/3

  """
  @spec verify_custom_gate(gate_name(), lane_result(), gate_config(), map()) :: gate_result()
  def verify_custom_gate(gate_name, lane_result, config, context) do
    module = Map.get(config, :module)

    cond do
      module == nil ->
        {:fail,
         %{
           reason: "Custom gate module not specified",
           details: %{gate_name: gate_name}
         }}

      not Code.ensure_loaded?(module) ->
        {:fail,
         %{
           reason: "Custom gate module not found",
           details: %{gate_name: gate_name, module: module}
         }}

      not function_exported?(module, :verify, 3) ->
        {:fail,
         %{
           reason: "Custom gate missing verify/3 function",
           details: %{gate_name: gate_name, module: module}
         }}

      true ->
        try do
          apply(module, :verify, [lane_result, config, context])
        rescue
          error ->
            {:fail,
             %{
               reason: "Custom gate raised exception",
               details: %{
                 gate_name: gate_name,
                 module: module,
                 error: Exception.message(error)
               }
             }}
        end
    end
  end

  # ============================================================================
  # ARCHER_FAST_INVESTIGATE Specific Gates
  # ============================================================================

  @doc """
  Get predefined gates for ARCHER_FAST_INVESTIGATE lane.

  Returns the 3 required gates:
  1. Completion gate - verify all steps finished
  2. Schema gate - validate output structure
  3. Bounds gate - verify risk score in valid range

  """
  @spec archer_fast_investigate_gates() :: [gate_spec()]
  def archer_fast_investigate_gates do
    [
      {:completion,
       %{
         required_steps: ["dns_lookup", "domain_intel", "risk_assessment", "synthesis"],
         allow_partial: false
       }},
      {:schema,
       %{
         schema: %{
           required_fields: ["risk_score", "summary", "findings"],
           field_types: %{
             [:risk_score] => :float,
             [:findings] => :list,
             [:summary] => :string,
             [:target] => :string
           }
         }
       }},
      {:bounds,
       %{
         field: [:risk_score],
         min: 0.0,
         max: 1.0
       }}
    ]
  end

  @doc """
  Verify ARCHER_FAST_INVESTIGATE lane result with predefined gates.

  ## Parameters

    - `lane_result` - The lane execution result
    - `opts` - Options passed to verify_all/3

  ## Examples

      iex> result = %{
      ...>   steps: %{
      ...>     "dns_lookup" => %{status: :completed},
      ...>     "domain_intel" => %{status: :completed},
      ...>     "risk_assessment" => %{status: :completed},
      ...>     "synthesis" => %{status: :completed}
      ...>   },
      ...>   output: %{
      ...>     risk_score: 0.65,
      ...>     summary: "Investigation completed",
      ...>     findings: [%{type: "dns", data: %{}}]
      ...>   }
      ...> }
      iex> {:ok, verified} = QualityGates.verify_archer_fast_investigate(result)

  """
  @spec verify_archer_fast_investigate(lane_result(), keyword()) :: verification_result()
  def verify_archer_fast_investigate(lane_result, opts \\ []) do
    gates = archer_fast_investigate_gates()
    verify_all(lane_result, gates, opts)
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @doc false
  @spec get_in_safe(map(), [atom() | String.t()]) :: any()
  defp get_in_safe(data, []), do: data

  defp get_in_safe(data, [key | rest]) when is_map(data) do
    value = Map.get(data, key) || Map.get(data, to_string(key))
    get_in_safe(value, rest)
  end

  defp get_in_safe(_, _), do: nil

  @doc false
  @spec type_matches?(any(), atom()) :: boolean()
  defp type_matches?(value, expected_type) do
    case expected_type do
      :string -> is_binary(value)
      :integer -> is_integer(value)
      :float -> is_float(value) or is_integer(value)
      :number -> is_number(value)
      :boolean -> is_boolean(value)
      :list -> is_list(value)
      :map -> is_map(value)
      :atom -> is_atom(value)
      :datetime -> match?(%DateTime{}, value) or is_binary(value)
      :any -> true
      _ -> false
    end
  end

  @doc false
  @spec typeof(any()) :: atom()
  defp typeof(value) when is_binary(value), do: :string
  defp typeof(value) when is_integer(value), do: :integer
  defp typeof(value) when is_float(value), do: :float
  defp typeof(value) when is_boolean(value), do: :boolean
  defp typeof(value) when is_list(value), do: :list
  defp typeof(value) when is_map(value), do: :map
  defp typeof(value) when is_atom(value), do: :atom
  defp typeof(nil), do: nil
  defp typeof(_), do: :unknown

  # ============================================================================
  # Telemetry
  # ============================================================================

  @doc false
  @spec emit_gate_telemetry(atom(), gate_name(), integer(), map()) :: :ok
  defp emit_gate_telemetry(status, gate_name, start_time, details) do
    duration_us = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic, :blitzkrieg, :gate, :checked],
      %{duration_us: duration_us},
      %{
        gate: gate_name,
        status: status,
        details: details,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )

    :telemetry.execute(
      [:prismatic, :blitzkrieg, :gate, status],
      %{duration_us: duration_us},
      %{gate: gate_name, details: details}
    )

    :ok
  end

  @doc false
  @spec emit_verification_telemetry(verification_result(), [gate_spec()], integer(), [map()]) ::
          :ok
  defp emit_verification_telemetry(result, gates, duration_us, warnings) do
    status =
      case result do
        {:ok, _} -> :passed
        {:error, _} -> :failed
      end

    :telemetry.execute(
      [:prismatic, :blitzkrieg, :verification, :complete],
      %{
        duration_us: duration_us,
        gates_checked: length(gates),
        warnings_count: length(warnings)
      },
      %{
        status: status,
        gates: Enum.map(gates, fn {name, _} -> name end),
        warnings: warnings,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )

    :ok
  end
end

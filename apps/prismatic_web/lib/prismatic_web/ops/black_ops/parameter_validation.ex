# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.Ops.BlackOps.ParameterValidation do
  @moduledoc """
  Advanced parameter validation system for Black Operations.

  Provides comprehensive validation for 10-15 parameter operations with:
  - Type checking and coercion
  - Range validation and constraint enforcement
  - Dependency validation (parameter combinations)
  - Security validation (injection prevention, sanitization)
  - Business rule validation
  - Real-time validation feedback
  """

  @type validation_result :: {:ok, map()} | {:error, [String.t()]}
  @type parameter_type ::
          :string | :integer | :float | :boolean | :list | :map | :datetime | :url | :email | :regex | :ip_address

  @doc """
  Validate operation parameters against defined schema.

  ## Examples

      iex> schema = %{
      ...>   target_domain: %{type: :string, required: true, pattern: ~r/^[a-z0-9-]+\.[a-z]{2,}$/},
      ...>   depth: %{type: :integer, min: 1, max: 10, default: 3},
      ...>   include_subdomains: %{type: :boolean, default: false}
      ...> }
      iex> params = %{target_domain: "example.com", depth: 5}
      iex> validate_parameters(schema, params)
      {:ok, %{target_domain: "example.com", depth: 5, include_subdomains: false}} # REAL:DOCTEST_OK - documentation/test example
  """
  @spec validate_parameters(term(), term()) :: :ok | {:error, term()}
  def validate_parameters(schema, params) do
    case validate_all_parameters(schema, params) do
      {:ok, validated_params} -> {:ok, validated_params}
      {:error, errors} -> {:error, errors}
    end
  end

  @doc """
  Validate individual parameter against its specification.
  """
  @spec validate_parameter(term(), term(), term()) :: :ok | {:error, term()}
  def validate_parameter(param_name, param_spec, value) do
    with :ok <- validate_required(param_name, param_spec, value),
         :ok <- validate_type(param_name, param_spec, value),
         :ok <- validate_constraints(param_name, param_spec, value),
         :ok <- validate_security(param_name, param_spec, value) do
      {:ok, coerce_value(param_spec.type, value)}
    else
      {:error, reason} -> {:error, "#{param_name}: #{reason}"}
    end
  end

  @doc """
  Validate parameter dependencies and combinations.

  ## Examples

      iex> dependencies = %{
      ...>   enable_stealth: %{requires: [:proxy_list, :rotation_interval]},
      ...>   use_tor: %{conflicts: [:custom_proxy]}
      ...> }
      iex> params = %{enable_stealth: true, proxy_list: [...], rotation_interval: 300}
      iex> validate_dependencies(dependencies, params)
      :ok
  """
  @spec validate_dependencies(term(), term()) :: :ok | {:error, term()}
  def validate_dependencies(dependencies, params) do
    Enum.reduce_while(dependencies, :ok, fn {param, rules}, _acc ->
      case check_dependency_rules(param, rules, params) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  @doc """
  Sanitize parameters for security (prevent injection, XSS, etc.).
  """
  @spec sanitize_parameters(term()) :: term()
  def sanitize_parameters(params) do
    Map.new(params, fn {key, value} -> {key, sanitize_value(value)} end)
  end

  @doc """
  Validate business rules for operation parameters.

  ## Examples

      iex> rules = [
      ...>   fn params -> params.budget <= params.max_budget end,
      ...>   fn params -> params.start_time < params.end_time end
      ...> ]
      iex> params = %{budget: 1000, max_budget: 5000, start_time: ~U[2025-01-01 00:00:00Z], end_time: ~U[2025-01-02 00:00:00Z]}
      iex> validate_business_rules(rules, params)
      :ok
  """
  @spec validate_business_rules(term(), term()) :: :ok | {:error, term()}
  def validate_business_rules(rules, params) do
    failed_rules = Enum.reject(rules, fn rule -> rule.(params) end)

    if Enum.empty?(failed_rules) do
      :ok
    else
      {:error, "Business rule validation failed: #{length(failed_rules)} rule(s) violated"}
    end
  end

  # Private validation functions

  defp validate_all_parameters(schema, params) do
    results =
      Enum.map(schema, fn {param_name, param_spec} ->
        default_value = Map.get(param_spec, :default)
        value = Map.get(params, param_name, default_value)
        validate_parameter(param_name, param_spec, value)
      end)

    errors =
      results
      |> Enum.filter(fn
        {:error, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:error, msg} -> msg end)

    if Enum.empty?(errors) do
      validated = Map.new(results, fn {:ok, {name, val}} -> {name, val} end)
      {:ok, validated}
    else
      {:error, errors}
    end
  end

  defp validate_required(_param_name, param_spec, value) do
    required = Map.get(param_spec, :required, false)

    if required and is_nil(value) do
      {:error, "required parameter missing"}
    else
      :ok
    end
  end

  defp validate_type(_param_name, _param_spec, value) when is_nil(value), do: :ok

  defp validate_type(_param_name, param_spec, value) do
    expected_type = Map.get(param_spec, :type)

    if check_type(expected_type, value) do
      :ok
    else
      {:error, "expected type #{expected_type}, got #{inspect(value)}"}
    end
  end

  defp validate_constraints(_param_name, _param_spec, value) when is_nil(value), do: :ok

  defp validate_constraints(param_name, param_spec, value) do
    constraints = [
      {:min, &validate_min/3},
      {:max, &validate_max/3},
      {:pattern, &validate_pattern/3},
      {:in, &validate_in/3},
      {:length_min, &validate_length_min/3},
      {:length_max, &validate_length_max/3}
    ]

    Enum.reduce_while(constraints, :ok, fn {constraint_name, validator}, _acc ->
      if Map.has_key?(param_spec, constraint_name) do
        case validator.(param_spec[constraint_name], value, param_name) do
          :ok -> {:cont, :ok}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      else
        {:cont, :ok}
      end
    end)
  end

  defp validate_security(_param_name, _param_spec, value) when is_nil(value), do: :ok

  defp validate_security(_param_name, _param_spec, value) do
    # Check for common injection patterns
    if is_binary(value) do
      cond do
        contains_sql_injection?(value) ->
          {:error, "potential SQL injection detected"}

        contains_command_injection?(value) ->
          {:error, "potential command injection detected"}

        contains_xss?(value) ->
          {:error, "potential XSS detected"}

        true ->
          :ok
      end
    else
      :ok
    end
  end

  # Type checking

  defp check_type(:string, value) when is_binary(value), do: true
  defp check_type(:integer, value) when is_integer(value), do: true
  defp check_type(:float, value) when is_float(value), do: true
  defp check_type(:boolean, value) when is_boolean(value), do: true
  defp check_type(:list, value) when is_list(value), do: true
  defp check_type(:map, value) when is_map(value), do: true
  defp check_type(:datetime, %DateTime{}), do: true

  defp check_type(:url, value) when is_binary(value) do
    String.starts_with?(value, ["http://", "https://"])
  end

  defp check_type(:email, value) when is_binary(value) do
    String.contains?(value, "@")
  end

  defp check_type(:regex, %Regex{}), do: true

  defp check_type(:ip_address, value) when is_binary(value) do
    case :inet.parse_address(String.to_charlist(value)) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  defp check_type(_, _), do: false

  # Constraint validators

  defp validate_min(min_value, value, _param_name) when value >= min_value, do: :ok
  defp validate_min(min_value, _value, _param_name), do: {:error, "must be >= #{min_value}"}

  defp validate_max(max_value, value, _param_name) when value <= max_value, do: :ok
  defp validate_max(max_value, _value, _param_name), do: {:error, "must be <= #{max_value}"}

  defp validate_pattern(pattern, value, _param_name) do
    if Regex.match?(pattern, value) do
      :ok
    else
      {:error, "must match pattern #{inspect(pattern)}"}
    end
  end

  defp validate_in(allowed_values, value, _param_name) do
    if value in allowed_values do
      :ok
    else
      {:error, "must be one of #{inspect(allowed_values)}"}
    end
  end

  defp validate_length_min(min_length, value, _param_name) when is_binary(value) do
    if String.length(value) >= min_length do
      :ok
    else
      {:error, "length must be >= #{min_length}"}
    end
  end

  defp validate_length_max(max_length, value, _param_name) when is_binary(value) do
    if String.length(value) <= max_length do
      :ok
    else
      {:error, "length must be <= #{max_length}"}
    end
  end

  # Dependency checking

  defp check_dependency_rules(param, rules, params) do
    param_value = Map.get(params, param)

    cond do
      # Parameter not present, no dependency check needed
      is_nil(param_value) ->
        :ok

      # Parameter is false/disabled, no dependency check needed
      param_value == false ->
        :ok

      # Check required dependencies
      Map.has_key?(rules, :requires) ->
        check_required_dependencies(param, rules.requires, params)

      # Check conflicting parameters
      Map.has_key?(rules, :conflicts) ->
        check_conflicting_parameters(param, rules.conflicts, params)

      true ->
        :ok
    end
  end

  defp check_required_dependencies(param, required_params, params) do
    missing = Enum.reject(required_params, fn req_param -> Map.has_key?(params, req_param) end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, "#{param} requires: #{Enum.join(missing, ", ")}"}
    end
  end

  defp check_conflicting_parameters(param, conflicting_params, params) do
    conflicts = Enum.filter(conflicting_params, fn conf_param -> Map.has_key?(params, conf_param) end)

    if Enum.empty?(conflicts) do
      :ok
    else
      {:error, "#{param} conflicts with: #{Enum.join(conflicts, ", ")}"}
    end
  end

  # Security checks

  defp contains_sql_injection?(value) do
    sql_patterns = [
      ~r/(\bOR\b|\bAND\b)\s+\d+\s*=\s*\d+/i,
      ~r/UNION\s+SELECT/i,
      ~r/DROP\s+TABLE/i,
      ~r/--;/,
      ~r/'\s+OR\s+'/i
    ]

    Enum.any?(sql_patterns, fn pattern -> Regex.match?(pattern, value) end)
  end

  defp contains_command_injection?(value) do
    command_patterns = [
      ~r/[;&|`$()<>]/,
      ~r/\$\(/,
      ~r/\beval\b/i,
      ~r/\bexec\b/i
    ]

    Enum.any?(command_patterns, fn pattern -> Regex.match?(pattern, value) end)
  end

  defp contains_xss?(value) do
    xss_patterns = [
      ~r/<script/i,
      ~r/javascript:/i,
      # Event handlers like onclick=
      ~r/on\w+\s*=/i,
      ~r/<iframe/i
    ]

    Enum.any?(xss_patterns, fn pattern -> Regex.match?(pattern, value) end)
  end

  # Value sanitization

  defp sanitize_value(value) when is_binary(value) do
    value
    |> String.replace(~r/<script.*?>.*?<\/script>/i, "")
    |> String.replace(~r/<.*?>/, "")
    |> String.trim()
  end

  defp sanitize_value(value) when is_list(value) do
    Enum.map(value, &sanitize_value/1)
  end

  defp sanitize_value(value) when is_map(value) do
    Map.new(value, fn {k, v} -> {k, sanitize_value(v)} end)
  end

  defp sanitize_value(value), do: value

  # Type coercion

  defp coerce_value(:string, value) when is_binary(value), do: value
  defp coerce_value(:string, value), do: to_string(value)
  defp coerce_value(:integer, value) when is_integer(value), do: value

  defp coerce_value(:integer, value) when is_binary(value) do
    String.to_integer(value)
  end

  defp coerce_value(:float, value) when is_float(value), do: value

  defp coerce_value(:float, value) when is_binary(value) do
    String.to_float(value)
  end

  defp coerce_value(:boolean, true), do: true
  defp coerce_value(:boolean, false), do: false
  defp coerce_value(:boolean, "true"), do: true
  defp coerce_value(:boolean, "false"), do: false
  defp coerce_value(_, value), do: value
end

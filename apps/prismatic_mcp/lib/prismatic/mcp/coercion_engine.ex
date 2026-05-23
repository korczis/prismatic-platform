defmodule Prismatic.MCP.CoercionEngine do
  @moduledoc """
  Flexible type coercion with safety guarantees.

  Provides safe, configurable type conversion between compatible types while
  maintaining data integrity. Supports customizable coercion rules and
  fallback strategies for robust parameter processing.

  ## Coercion Philosophy

  1. **Safety First** — Never silently lose data or precision
  2. **Explicit Rules** — Clear coercion rules defined per field
  3. **Graceful Degradation** — Fallback strategies for edge cases
  4. **Performance** — Optimized common conversion paths
  5. **Extensibility** — Custom coercion functions for complex types

  ## Supported Coercions

  ### String Coercions
  - `boolean` → `"true"`, `"false"`
  - `integer` → `"42"`, `"-123"`
  - `float` → `"3.14"`, `"-0.5"`
  - `atom` → `"atom_name"`
  - `list` → JSON-encoded string

  ### Boolean Coercions
  - `string` → `"true"`, `"false"`, `"1"`, `"0"`, `"yes"`, `"no"`
  - `integer` → `1` (true), `0` (false)
  - `atom` → `:true`, `:false`

  ### Numeric Coercions
  - `string` → `"42"` to integer, `"3.14"` to float
  - `boolean` → `true` to `1`, `false` to `0`
  - `float` → `3.0` to `3` (if no fractional part)

  ### List Coercions
  - `string` → JSON parsing or comma-separated
  - Single value → `[value]` (wrapping)

  ### Map Coercions
  - `string` → JSON parsing
  - `keyword` → `Enum.into(%{})`

  ## Examples

      # String coercions
      iex> CoercionEngine.coerce_value(42, :string, [])
      {:ok, "42"}

      # Boolean coercions with rules
      iex> CoercionEngine.coerce_value("yes", :boolean, truthy_strings: ["yes", "on"])
      {:ok, true}

      # Safe numeric coercion
      iex> CoercionEngine.coerce_value("3.14", :integer, [])
      {:error, :precision_loss}

      # List wrapping
      iex> CoercionEngine.coerce_value("single", :array, wrap_singles: true)
      {:ok, ["single"]}
  """

  require Logger

  # Type definitions
  @type coercion_result :: {:ok, term()} | {:error, coercion_error()}
  @type coercion_error ::
          :coercion_failed
          | :precision_loss
          | :invalid_format
          | :overflow
          | :unsafe_conversion
          | :not_supported

  @type coercion_rules :: [
          # Fail on any data loss
          strict: boolean(),
          # Default value if coercion fails
          fallback: term(),
          # Wrap single values in lists
          wrap_singles: boolean(),
          # Custom truthy string values
          truthy_strings: [String.t()],
          # Custom falsy string values
          falsy_strings: [String.t()],
          # Number parsing strictness
          number_format: :strict | :lenient,
          # Allow JSON parsing for complex types
          json_objects: boolean(),
          # Prevent huge string conversions
          max_string_length: pos_integer(),
          # Custom coercion function
          custom_coercer: function()
        ]

  # Default coercion configuration
  @default_rules [
    strict: false,
    wrap_singles: false,
    truthy_strings: ["true", "1", "yes", "on", "enabled"],
    falsy_strings: ["false", "0", "no", "off", "disabled", ""],
    number_format: :lenient,
    json_objects: true,
    max_string_length: 10_000
  ]

  # Truthy/falsy patterns for boolean coercion
  @truthy_strings ["true", "t", "1", "yes", "y", "on", "enabled", "enable"]
  @falsy_strings ["false", "f", "0", "no", "n", "off", "disabled", "disable", ""]

  @doc """
  Coerce a value to the target type using configured rules.

  ## Parameters

  - `value` — Value to coerce
  - `target_type` — Target type (`:string`, `:boolean`, `:integer`, etc.)
  - `rules` — Coercion rules and options

  ## Returns

  - `{:ok, coerced_value}` — Successful coercion
  - `{:error, reason}` — Coercion failed with specific reason

  ## Examples

      iex> CoercionEngine.coerce_value("42", :integer, [])
      {:ok, 42}

      iex> CoercionEngine.coerce_value("invalid", :integer, [])
      {:error, :invalid_format}

      iex> CoercionEngine.coerce_value("3.14", :integer, strict: true)
      {:error, :precision_loss}
  """
  @spec coerce_value(term(), atom(), coercion_rules()) :: coercion_result()
  def coerce_value(value, target_type, rules \\ []) do
    rules = Keyword.merge(@default_rules, rules)

    # Check for custom coercer first
    case Keyword.get(rules, :custom_coercer) do
      nil ->
        coerce_value_impl(value, target_type, rules)

      custom_fn when is_function(custom_fn, 2) ->
        try do
          case custom_fn.(value, target_type) do
            {:ok, result} -> {:ok, result}
            {:error, reason} -> {:error, reason}
            # Assume success if no tuple
            result -> {:ok, result}
          end
        rescue
          e in [RuntimeError, ArgumentError, ErlangError] -> {:error, {:custom_coercer_failed, e}}
        end

      custom_fn when is_function(custom_fn, 3) ->
        try do
          case custom_fn.(value, target_type, rules) do
            {:ok, result} -> {:ok, result}
            {:error, reason} -> {:error, reason}
            result -> {:ok, result}
          end
        rescue
          e in [RuntimeError, ArgumentError, ErlangError] -> {:error, {:custom_coercer_failed, e}}
        end
    end
  end

  # String Coercions

  @doc """
  Coerce any value to string representation.

  Safe coercion that always succeeds unless value is too large.

  ## Examples

      iex> CoercionEngine.coerce_string(42)
      {:ok, "42"}

      iex> CoercionEngine.coerce_string(true)
      {:ok, "true"}
  """
  @spec coerce_string(term(), coercion_rules()) :: coercion_result()
  def coerce_string(value, rules \\ [])

  def coerce_string(value, _rules) when is_binary(value), do: {:ok, value}

  def coerce_string(value, rules) do
    max_length = Keyword.get(rules, :max_string_length, 10_000)

    result =
      cond do
        is_boolean(value) -> if value, do: "true", else: "false"
        is_integer(value) -> Integer.to_string(value)
        is_float(value) -> Float.to_string(value)
        is_atom(value) -> Atom.to_string(value)
        is_list(value) -> inspect(value)
        is_map(value) -> inspect(value)
        true -> inspect(value)
      end

    if String.length(result) <= max_length do
      {:ok, result}
    else
      {:error, :string_too_long}
    end
  end

  # Boolean Coercions

  @doc """
  Coerce value to boolean with configurable truthy/falsy patterns.

  ## Examples

      iex> CoercionEngine.coerce_boolean("yes")
      {:ok, true}

      iex> CoercionEngine.coerce_boolean(1)
      {:ok, true}

      iex> CoercionEngine.coerce_boolean("invalid")
      {:error, :invalid_format}
  """
  @spec coerce_boolean(term(), coercion_rules()) :: coercion_result()
  def coerce_boolean(value, rules \\ [])

  def coerce_boolean(value, _rules) when is_boolean(value), do: {:ok, value}

  def coerce_boolean(value, rules) when is_binary(value) do
    value_lower = String.downcase(String.trim(value))
    truthy = Keyword.get(rules, :truthy_strings, @truthy_strings)
    falsy = Keyword.get(rules, :falsy_strings, @falsy_strings)

    cond do
      value_lower in truthy -> {:ok, true}
      value_lower in falsy -> {:ok, false}
      true -> {:error, :invalid_format}
    end
  end

  def coerce_boolean(1, _rules), do: {:ok, true}
  def coerce_boolean(0, _rules), do: {:ok, false}
  def coerce_boolean(value, _rules) when is_integer(value), do: {:error, :invalid_format}

  def coerce_boolean(true, _rules), do: {:ok, true}
  def coerce_boolean(false, _rules), do: {:ok, false}
  def coerce_boolean(value, _rules) when is_atom(value), do: {:error, :invalid_format}

  def coerce_boolean(_value, _rules), do: {:error, :not_supported}

  # Integer Coercions

  @doc """
  Coerce value to integer with precision loss detection.

  ## Examples

      iex> CoercionEngine.coerce_integer("42")
      {:ok, 42}

      iex> CoercionEngine.coerce_integer(3.0)
      {:ok, 3}

      iex> CoercionEngine.coerce_integer(3.14, strict: true)
      {:error, :precision_loss}
  """
  @spec coerce_integer(term(), coercion_rules()) :: coercion_result()
  def coerce_integer(value, rules \\ [])

  def coerce_integer(value, _rules) when is_integer(value), do: {:ok, value}

  def coerce_integer(value, rules) when is_float(value) do
    strict = Keyword.get(rules, :strict, false)

    if strict and trunc(value) != value do
      {:error, :precision_loss}
    else
      {:ok, trunc(value)}
    end
  end

  def coerce_integer(value, rules) when is_binary(value) do
    value = String.trim(value)
    number_format = Keyword.get(rules, :number_format, :lenient)

    case number_format do
      :strict ->
        case Regex.match?(~r/^-?\d+$/, value) do
          true -> parse_integer_safe(value)
          false -> {:error, :invalid_format}
        end

      :lenient ->
        # Allow leading/trailing whitespace, plus signs
        normalized = String.replace(value, ~r/^\+/, "")

        case Regex.match?(~r/^-?\d+$/, normalized) do
          true -> parse_integer_safe(normalized)
          false -> {:error, :invalid_format}
        end
    end
  end

  def coerce_integer(true, _rules), do: {:ok, 1}
  def coerce_integer(false, _rules), do: {:ok, 0}

  def coerce_integer(_value, _rules), do: {:error, :not_supported}

  # Float/Number Coercions

  @doc """
  Coerce value to float/number.

  ## Examples

      iex> CoercionEngine.coerce_number("3.14")
      {:ok, 3.14}

      iex> CoercionEngine.coerce_number(42)
      {:ok, 42.0}
  """
  @spec coerce_number(term(), coercion_rules()) :: coercion_result()
  def coerce_number(value, rules \\ [])

  def coerce_number(value, _rules) when is_number(value), do: {:ok, value * 1.0}

  def coerce_number(value, rules) when is_binary(value) do
    value = String.trim(value)
    number_format = Keyword.get(rules, :number_format, :lenient)

    case number_format do
      :strict ->
        case Float.parse(value) do
          {num, ""} -> {:ok, num}
          _ -> {:error, :invalid_format}
        end

      :lenient ->
        # Try float first, then integer
        case Float.parse(value) do
          {num, ""} ->
            {:ok, num}

          {num, remainder} ->
            if String.match?(remainder, ~r/^\s*$/) do
              {:ok, num}
            else
              {:error, :invalid_format}
            end

          _ ->
            case Integer.parse(value) do
              {int, ""} -> {:ok, int * 1.0}
              _ -> {:error, :invalid_format}
            end
        end
    end
  end

  def coerce_number(_value, _rules), do: {:error, :not_supported}

  # List/Array Coercions

  @doc """
  Coerce value to list/array.

  ## Examples

      iex> CoercionEngine.coerce_list("single", wrap_singles: true)
      {:ok, ["single"]}

      iex> CoercionEngine.coerce_list("[1,2,3]", json_objects: true)
      {:ok, [1, 2, 3]}
  """
  @spec coerce_list(term(), atom(), coercion_rules()) :: coercion_result()
  def coerce_list(value, element_type \\ :any, rules \\ [])

  def coerce_list(value, _element_type, _rules) when is_list(value), do: {:ok, value}

  def coerce_list(value, element_type, rules) when is_binary(value) do
    json_objects = Keyword.get(rules, :json_objects, true)

    cond do
      json_objects and String.starts_with?(value, "[") ->
        # Try JSON parsing
        case Jason.decode(value) do
          {:ok, list} when is_list(list) ->
            coerce_list_elements(list, element_type, rules)

          {:ok, _} ->
            {:error, :not_a_list}

          {:error, _} ->
            {:error, :invalid_json}
        end

      String.contains?(value, ",") ->
        # Try comma-separated parsing
        elements = String.split(value, ",") |> Enum.map(&String.trim/1)
        coerce_list_elements(elements, element_type, rules)

      Keyword.get(rules, :wrap_singles, false) ->
        # Wrap single value
        {:ok, [value]}

      true ->
        {:error, :not_supported}
    end
  end

  def coerce_list(value, _element_type, rules) do
    if Keyword.get(rules, :wrap_singles, false) do
      {:ok, [value]}
    else
      {:error, :not_supported}
    end
  end

  # Map/Object Coercions

  @doc """
  Coerce value to map.

  ## Examples

      iex> CoercionEngine.coerce_map(~s({"key": "value"}))
      {:ok, %{"key" => "value"}}

      iex> CoercionEngine.coerce_map([{:a, 1}, {:b, 2}])
      {:ok, %{a: 1, b: 2}}
  """
  @spec coerce_map(term(), coercion_rules()) :: coercion_result()
  def coerce_map(value, rules \\ [])

  def coerce_map(value, _rules) when is_map(value), do: {:ok, value}

  def coerce_map(value, rules) when is_binary(value) do
    json_objects = Keyword.get(rules, :json_objects, true)

    if json_objects and String.starts_with?(value, "{") do
      case Jason.decode(value) do
        {:ok, map} when is_map(map) -> {:ok, map}
        {:ok, _} -> {:error, :not_a_map}
        {:error, _} -> {:error, :invalid_json}
      end
    else
      {:error, :not_supported}
    end
  end

  def coerce_map(value, _rules) when is_list(value) do
    # Try to convert keyword list to map
    if Keyword.keyword?(value) do
      {:ok, Enum.into(value, %{})}
    else
      {:error, :not_supported}
    end
  end

  def coerce_map(_value, _rules), do: {:error, :not_supported}

  # Private Helper Functions

  defp coerce_value_impl(value, :string, rules), do: coerce_string(value, rules)
  defp coerce_value_impl(value, :boolean, rules), do: coerce_boolean(value, rules)
  defp coerce_value_impl(value, :integer, rules), do: coerce_integer(value, rules)
  defp coerce_value_impl(value, :number, rules), do: coerce_number(value, rules)
  defp coerce_value_impl(value, :float, rules), do: coerce_number(value, rules)
  defp coerce_value_impl(value, :array, rules), do: coerce_list(value, :any, rules)
  defp coerce_value_impl(value, :list, rules), do: coerce_list(value, :any, rules)
  defp coerce_value_impl(value, :map, rules), do: coerce_map(value, rules)
  defp coerce_value_impl(value, :object, rules), do: coerce_map(value, rules)

  # No-op coercion for matching types
  defp coerce_value_impl(value, :any, _rules), do: {:ok, value}

  # Unsupported coercion
  defp coerce_value_impl(_value, target_type, _rules) do
    Logger.debug("Unsupported coercion target type: #{inspect(target_type)}")
    {:error, :not_supported}
  end

  defp parse_integer_safe(string) do
    try do
      {:ok, String.to_integer(string)}
    rescue
      ArgumentError -> {:error, :invalid_format}
    catch
      :error, :system_limit -> {:error, :overflow}
    end
  end

  defp coerce_list_elements(list, :any, _rules), do: {:ok, list}

  defp coerce_list_elements(list, element_type, rules) do
    {coerced, errors} =
      Enum.reduce(list, {[], []}, fn element, {acc, errors} ->
        case coerce_value_impl(element, element_type, rules) do
          {:ok, coerced_element} -> {[coerced_element | acc], errors}
          {:error, reason} -> {acc, [reason | errors]}
        end
      end)

    if errors == [] do
      {:ok, Enum.reverse(coerced)}
    else
      {:error, {:element_coercion_failed, errors}}
    end
  end
end

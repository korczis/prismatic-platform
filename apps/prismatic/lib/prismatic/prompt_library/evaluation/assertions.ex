defmodule Prismatic.PromptLibrary.Evaluation.Assertions do
  @moduledoc """
  Deterministic assertion checks over an execution outcome (Phase 8).

  Each assertion is a *pure function* of the actual output plus assertion
  params. Every check returns `{:pass, term()} | {:fail, reason :: String.t()}`
  and **never raises** — assertion specs come from untrusted golden-dataset
  data, so malformed input must degrade to a clean `{:fail, ...}`, never a crash.

  ## The `actual` shape

  All checks take an `actual` map matching the execution-outcome shape produced
  elsewhere in the subsystem (dependency injection — this module does not depend
  on any `Execution.Result` module):

      %{
        output: term(),        # validated/parsed output (may be nil)
        raw_text: String.t(),  # raw model text
        latency_ms: integer(),
        usage: map(),
        valid?: boolean()
      }

  Only `:output` and `:raw_text` are consulted by the assertions here. Both atom
  and string keys are accepted so an already-decoded external record still works.

  ## Output vs. raw_text precedence

  For structured checks (`exact_match`, `field_*`, `list_min_length`,
  `numeric_range`) the *validated/parsed* `:output` is preferred when it is a
  non-nil map/list (or, for `exact_match`, any non-nil term). Only when `:output`
  is absent/`nil` do we fall back to decoding `:raw_text` as JSON. This means a
  contract-validated structured output is compared directly, without a lossy
  re-parse, while unvalidated text still works via JSON decode.

  ## Registered custom evaluators

  `custom/3` (and the `"custom"` dispatch) looks a name up in a *caller-supplied*
  registry map of `name => (actual -> {:pass, term()} | {:fail, String.t()})`.
  The caller owns and passes in this trusted function map; this module never
  evaluates arbitrary code or converts strings to atoms/modules. That is how the
  "registered custom evaluator" capability works without a dynamic-code hazard.
  """

  @type actual :: map()
  @type result :: {:pass, term()} | {:fail, String.t()}
  @type registry :: %{optional(String.t()) => (actual() -> result())}

  @doc """
  Dispatches an assertion spec to its check.

  `assertion` is a JSON-ish map like `%{"type" => "contains", "substring" => "x"}`.
  Unknown or malformed specs return `{:fail, ...}` — never a crash.
  """
  @spec run_assertion(actual(), map(), registry()) :: result()
  def run_assertion(actual, assertion, custom_registry \\ %{})

  def run_assertion(actual, %{"type" => type} = assertion, custom_registry)
      when is_map(actual) do
    dispatch(type, actual, assertion, custom_registry)
    # ZERO:BARE_RESCUE_OK - dispatch runs a possibly-custom, untrusted
    # evaluator; a raise here must degrade to {:fail, _}, never crash.
  rescue
    error -> {:fail, "assertion raised: #{Exception.message(error)}"}
  catch
    kind, value -> {:fail, "assertion threw: #{inspect({kind, value})}"}
  end

  def run_assertion(actual, %{type: type} = assertion, custom_registry) when is_map(actual) do
    # Tolerate atom-keyed specs by normalizing to the string-keyed form.
    run_assertion(
      actual,
      stringify_keys(assertion) |> Map.put("type", to_string(type)),
      custom_registry
    )
  end

  def run_assertion(_actual, assertion, _custom_registry) when is_map(assertion) do
    {:fail, "malformed assertion spec: missing \"type\""}
  end

  def run_assertion(_actual, _assertion, _custom_registry) do
    {:fail, "malformed assertion spec: not a map"}
  end

  # --- dispatch ---

  defp dispatch("response_not_empty", actual, params, _reg),
    do: response_not_empty(actual, params)

  defp dispatch("valid_json", actual, params, _reg), do: valid_json(actual, params)

  defp dispatch("matches_json_schema", actual, params, _reg),
    do: matches_json_schema(actual, params)

  defp dispatch("contains", actual, params, _reg), do: contains(actual, params)
  defp dispatch("not_contains", actual, params, _reg), do: not_contains(actual, params)
  defp dispatch("regex", actual, params, _reg), do: regex(actual, params)
  defp dispatch("exact_match", actual, params, _reg), do: exact_match(actual, params)
  defp dispatch("field_equals", actual, params, _reg), do: field_equals(actual, params)
  defp dispatch("field_present", actual, params, _reg), do: field_present(actual, params)
  defp dispatch("list_min_length", actual, params, _reg), do: list_min_length(actual, params)
  defp dispatch("numeric_range", actual, params, _reg), do: numeric_range(actual, params)
  defp dispatch("custom", actual, params, reg), do: custom(actual, params, reg)

  defp dispatch(other, _actual, _params, _reg),
    do: {:fail, "unknown assertion type: #{inspect(other)}"}

  # --- individual checks ---

  @doc "Passes when `raw_text` is present and non-blank after trimming."
  @spec response_not_empty(actual(), map()) :: result()
  def response_not_empty(actual, _params) do
    case raw_text(actual) do
      text when is_binary(text) ->
        if String.trim(text) == "" do
          {:fail, "response is empty/blank"}
        else
          {:pass, text}
        end

      _ ->
        {:fail, "response has no raw_text"}
    end
  end

  @doc "Passes when `raw_text` parses as JSON."
  @spec valid_json(actual(), map()) :: result()
  def valid_json(actual, _params) do
    case decode_raw(actual) do
      {:ok, decoded} -> {:pass, decoded}
      {:error, reason} -> {:fail, "not valid JSON: #{reason}"}
    end
  end

  @doc "Passes when the JSON output validates against the given JSON Schema."
  @spec matches_json_schema(actual(), map()) :: result()
  def matches_json_schema(actual, %{"schema" => schema}) when is_map(schema) do
    with {:ok, decoded} <- decode_for_structured(actual),
         {:ok, resolved} <- resolve_schema(schema) do
      case ExJsonSchema.Validator.validate(resolved, decoded) do
        :ok -> {:pass, decoded}
        {:error, errors} -> {:fail, "does not conform to schema: #{format_schema_errors(errors)}"}
      end
    else
      {:error, reason} -> {:fail, reason}
    end
  end

  def matches_json_schema(_actual, _params),
    do: {:fail, "matches_json_schema requires a map \"schema\" param"}

  @doc "Passes when `raw_text` contains `substring`."
  @spec contains(actual(), map()) :: result()
  def contains(actual, %{"substring" => s}) when is_binary(s) do
    text = raw_text(actual)

    if is_binary(text) and String.contains?(text, s) do
      {:pass, s}
    else
      {:fail, "does not contain #{inspect(s)}"}
    end
  end

  def contains(_actual, _params), do: {:fail, "contains requires a string \"substring\" param"}

  @doc "Passes when `raw_text` does NOT contain `substring`."
  @spec not_contains(actual(), map()) :: result()
  def not_contains(actual, %{"substring" => s}) when is_binary(s) do
    text = raw_text(actual)

    if is_binary(text) and String.contains?(text, s) do
      {:fail, "unexpectedly contains #{inspect(s)}"}
    else
      {:pass, s}
    end
  end

  def not_contains(_actual, _params),
    do: {:fail, "not_contains requires a string \"substring\" param"}

  @doc "Passes when `raw_text` matches the given regex `pattern`."
  @spec regex(actual(), map()) :: result()
  def regex(actual, %{"pattern" => p}) when is_binary(p) do
    case Regex.compile(p) do
      {:ok, compiled} ->
        text = raw_text(actual)

        if is_binary(text) and Regex.match?(compiled, text) do
          {:pass, p}
        else
          {:fail, "does not match pattern #{inspect(p)}"}
        end

      {:error, {reason, at}} ->
        {:fail, "invalid regex pattern: #{inspect(reason)} at #{at}"}

      {:error, reason} ->
        {:fail, "invalid regex pattern: #{inspect(reason)}"}
    end
  end

  def regex(_actual, _params), do: {:fail, "regex requires a string \"pattern\" param"}

  @doc """
  Passes when the output exactly equals `expected`.

  Compares the validated `:output` when it is non-nil, otherwise the `:raw_text`.
  """
  @spec exact_match(actual(), map()) :: result()
  def exact_match(actual, %{"expected" => e}) do
    value =
      case output(actual) do
        nil -> raw_text(actual)
        other -> other
      end

    if value == e do
      {:pass, value}
    else
      {:fail, "expected #{inspect(e)}, got #{inspect(value)}"}
    end
  end

  def exact_match(_actual, _params), do: {:fail, "exact_match requires an \"expected\" param"}

  @doc "Passes when the value at `path` equals `expected`."
  @spec field_equals(actual(), map()) :: result()
  def field_equals(actual, %{"path" => path, "expected" => e}) when is_list(path) do
    with {:ok, decoded} <- decode_for_structured(actual),
         {:ok, value} <- navigate(decoded, path) do
      if value == e do
        {:pass, value}
      else
        {:fail, "field #{format_path(path)}: expected #{inspect(e)}, got #{inspect(value)}"}
      end
    else
      {:error, reason} -> {:fail, reason}
    end
  end

  def field_equals(_actual, _params),
    do: {:fail, "field_equals requires a list \"path\" and an \"expected\" param"}

  @doc "Passes when a value exists at `path`."
  @spec field_present(actual(), map()) :: result()
  def field_present(actual, %{"path" => path}) when is_list(path) do
    with {:ok, decoded} <- decode_for_structured(actual),
         {:ok, value} <- navigate(decoded, path) do
      {:pass, value}
    else
      {:error, reason} -> {:fail, reason}
    end
  end

  def field_present(_actual, _params), do: {:fail, "field_present requires a list \"path\" param"}

  @doc "Passes when the list at `path` has at least `min` elements."
  @spec list_min_length(actual(), map()) :: result()
  def list_min_length(actual, %{"path" => path, "min" => n})
      when is_list(path) and is_integer(n) do
    with {:ok, decoded} <- decode_for_structured(actual),
         {:ok, value} <- navigate(decoded, path) do
      cond do
        not is_list(value) ->
          {:fail, "field #{format_path(path)} is not a list"}

        length(value) >= n ->
          {:pass, length(value)}

        true ->
          {:fail, "field #{format_path(path)} has #{length(value)} elements, need >= #{n}"}
      end
    else
      {:error, reason} -> {:fail, reason}
    end
  end

  def list_min_length(_actual, _params),
    do: {:fail, "list_min_length requires a list \"path\" and an integer \"min\" param"}

  @doc """
  Passes when the number at `path` lies within `[min, max]`.

  Either bound may be `nil`/absent, meaning unbounded on that side. The value at
  `path` may be an integer, a float, or a string that parses cleanly to a number.
  """
  @spec numeric_range(actual(), map()) :: result()
  def numeric_range(actual, %{"path" => path} = params) when is_list(path) do
    min = Map.get(params, "min")
    max = Map.get(params, "max")

    with {:ok, decoded} <- decode_for_structured(actual),
         {:ok, value} <- navigate(decoded, path),
         {:ok, number} <- coerce_number(value),
         {:ok, lower} <- coerce_bound(min, "min"),
         {:ok, upper} <- coerce_bound(max, "max") do
      cond do
        not is_nil(lower) and number < lower ->
          {:fail, "field #{format_path(path)} = #{number} is below min #{lower}"}

        not is_nil(upper) and number > upper ->
          {:fail, "field #{format_path(path)} = #{number} is above max #{upper}"}

        true ->
          {:pass, number}
      end
    else
      {:error, reason} -> {:fail, reason}
    end
  end

  def numeric_range(_actual, _params), do: {:fail, "numeric_range requires a list \"path\" param"}

  @doc """
  Passes/fails per the caller-supplied evaluator named by `params["evaluator"]`.

  The registry maps a name to a `(actual -> {:pass, _} | {:fail, _})` function.
  An unknown name — or an evaluator returning a bad shape — is a clean `{:fail}`.
  """
  @spec custom(actual(), map(), registry()) :: result()
  def custom(actual, %{"evaluator" => name}, registry)
      when is_binary(name) and is_map(registry) do
    case Map.fetch(registry, name) do
      {:ok, fun} when is_function(fun, 1) ->
        case fun.(actual) do
          {:pass, _} = pass ->
            pass

          {:fail, reason} = fail when is_binary(reason) ->
            fail

          other ->
            {:fail,
             "custom evaluator #{inspect(name)} returned invalid result: #{inspect(other)}"}
        end

      {:ok, _not_a_fun} ->
        {:fail, "custom evaluator #{inspect(name)} is not an arity-1 function"}

      :error ->
        {:fail, "unknown custom evaluator: #{inspect(name)}"}
    end
  end

  def custom(_actual, _params, _registry),
    do: {:fail, "custom requires a string \"evaluator\" param and a registry map"}

  # --- shared helpers ---

  defp raw_text(actual) do
    Map.get(actual, :raw_text) || Map.get(actual, "raw_text")
  end

  defp output(actual) do
    case Map.fetch(actual, :output) do
      {:ok, value} -> value
      :error -> Map.get(actual, "output")
    end
  end

  # Decode raw_text specifically (for valid_json).
  defp decode_raw(actual) do
    case raw_text(actual) do
      text when is_binary(text) ->
        case Jason.decode(text) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, error} -> {:error, decode_reason(error)}
        end

      _ ->
        {:error, "no raw_text to decode"}
    end
  end

  # For structured checks: prefer validated output when it is a map/list,
  # otherwise decode raw_text as JSON.
  defp decode_for_structured(actual) do
    case output(actual) do
      value when is_map(value) or is_list(value) ->
        {:ok, value}

      _ ->
        decode_raw(actual)
    end
  end

  defp resolve_schema(schema) do
    {:ok, ExJsonSchema.Schema.resolve(schema)}
  rescue
    error in [ExJsonSchema.Schema.InvalidSchemaError] ->
      {:error, "invalid JSON schema: #{Exception.message(error)}"}
  end

  defp format_schema_errors(errors) when is_list(errors) do
    errors
    |> Enum.map(fn
      {message, path} -> "#{to_string(message)} (#{to_string(path)})"
      other -> inspect(other)
    end)
    |> Enum.join("; ")
  end

  defp format_schema_errors(other), do: inspect(other)

  # Navigate a list of string/integer keys into decoded JSON (maps & lists).
  defp navigate(data, path), do: navigate(data, path, [])

  defp navigate(value, [], _seen), do: {:ok, value}

  defp navigate(data, [key | rest], seen) when is_map(data) do
    string_key = if is_binary(key), do: key, else: to_string(key)

    case Map.fetch(data, string_key) do
      {:ok, value} ->
        navigate(value, rest, [key | seen])

      :error ->
        # Also try the raw key (atom-keyed decoded structures).
        case Map.fetch(data, key) do
          {:ok, value} -> navigate(value, rest, [key | seen])
          :error -> {:error, "field not found: #{format_path(Enum.reverse([key | seen]))}"}
        end
    end
  end

  defp navigate(data, [key | rest], seen) when is_list(data) do
    case to_index(key) do
      {:ok, index} when index >= 0 and index < length(data) ->
        navigate(Enum.at(data, index), rest, [key | seen])

      _ ->
        {:error,
         "field not found: #{format_path(Enum.reverse([key | seen]))} (invalid list index)"}
    end
  end

  defp navigate(_data, [key | _rest] = remaining, seen) do
    _ = key

    {:error,
     "field not found: #{format_path(Enum.reverse(seen) ++ remaining)} (path continues past a scalar)"}
  end

  defp to_index(key) when is_integer(key), do: {:ok, key}

  defp to_index(key) when is_binary(key) do
    case Integer.parse(key) do
      {index, ""} -> {:ok, index}
      _ -> :error
    end
  end

  defp to_index(_key), do: :error

  defp coerce_number(value) when is_integer(value) or is_float(value), do: {:ok, value}

  defp coerce_number(value) when is_binary(value) do
    case parse_number(value) do
      {:ok, number} -> {:ok, number}
      :error -> {:error, "value #{inspect(value)} is not numeric"}
    end
  end

  defp coerce_number(value), do: {:error, "value #{inspect(value)} is not numeric"}

  defp coerce_bound(nil, _label), do: {:ok, nil}
  defp coerce_bound(value, _label) when is_integer(value) or is_float(value), do: {:ok, value}

  defp coerce_bound(value, label) when is_binary(value) do
    case parse_number(value) do
      {:ok, number} -> {:ok, number}
      :error -> {:error, "#{label} bound #{inspect(value)} is not numeric"}
    end
  end

  defp coerce_bound(value, label), do: {:error, "#{label} bound #{inspect(value)} is not numeric"}

  defp parse_number(value) do
    trimmed = String.trim(value)

    case Integer.parse(trimmed) do
      {int, ""} ->
        {:ok, int}

      _ ->
        case Float.parse(trimmed) do
          {float, ""} -> {:ok, float}
          _ -> :error
        end
    end
  end

  defp format_path(path) do
    path
    |> Enum.map(&to_string/1)
    |> Enum.join(".")
  end

  defp decode_reason(%Jason.DecodeError{} = error), do: Exception.message(error)
  defp decode_reason(other), do: inspect(other)

  defp stringify_keys(map) do
    Map.new(map, fn {k, v} -> {to_string(k), v} end)
  end
end

defmodule Prismatic.PromptLibrary.VariableValidator do
  @moduledoc """
  Render-time variable **value** validation and coercion for the canonical
  Prompt Library (Phase 2).

  This is distinct from `Prismatic.PromptLibrary.Version.changeset/2`, which
  performs *shape* validation on a `variable_schema` (does the schema definition
  look right). This module takes an already-shape-valid `variable_schema` and a
  map of `supplied` values and validates/coerces those VALUES against the
  declared types and constraints, producing a `resolved` map that the renderer
  consumes.

  ## Semantics (exact)

  For each declared variable `name => spec`:

    * If `supplied` has **no key** for `name`:
      * apply the schema `"default"` if one is declared, otherwise
      * emit `:missing_variable` if the variable is required
        (required defaults to `true` when the `"required"` key is absent), otherwise
      * resolve to `nil` (optional, no default).
    * A **present** `nil` for a required variable is `:missing_variable` too.
    * A present `false` or `""` is a valid, present value and flows to type
      validation — only an ABSENT key ever triggers the default.

  Keys present in `supplied` but not declared in the schema are rejected with
  `:unknown_variable` unless `opts[:permissive] == true`.

  All per-variable problems are collected into ONE returned
  `Prismatic.PromptLibrary.Error`, with the full list under
  `details.errors` (ordered by variable name for determinism). The top-level
  `code` is the single failure class when homogeneous, otherwise the general
  `:invalid_variable` bucket.

  ## Sensitivity

  `redact/2` masks every variable whose spec has `"sensitive" => true` with the
  literal `"[REDACTED]"` — use it before logging/telemetry. This module never
  echoes a raw supplied value in any error `message`/`details` (failure reasons
  describe the failure by TYPE, never the offending value), so sensitive values
  cannot leak through an error even without redaction.

  This module never raises: every failure mode returns
  `{:error, %Prismatic.PromptLibrary.Error{}}`.
  """

  alias Prismatic.PromptLibrary.Error

  @redacted "[REDACTED]"

  # Resource limits (mission §16.3) — defense-in-depth runtime bounds,
  # independent of whatever a version's own variable_schema constraints
  # declare, so a malicious/malformed schema or payload can never force
  # unbounded work here.
  @max_variable_count 200
  @max_string_bytes 1_000_000

  # General 8-4-4-4-12 hex shape; deliberately not version/variant-strict.
  @uuid_regex ~r/\A[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\z/

  # Reasonably strict but not paranoid: local@domain.tld shape.
  @email_regex ~r/\A[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+\z/

  @typedoc "A single per-variable validation problem (value-free, safe to log)."
  @type var_error :: %{variable: String.t(), code: Error.error_code(), reason: String.t()}

  @doc """
  Validates and coerces `supplied` values against an already-shape-valid
  `variable_schema`.

  Returns `{:ok, resolved}` where `resolved` maps every declared variable name
  to its coerced value (defaults applied), or `{:error, %Error{}}` collecting
  all problems.

  ## Options

    * `:permissive` — when `true`, silently ignore keys in `supplied` that are
      not declared in the schema (default `false` / strict).
  """
  @spec validate(map(), map(), keyword()) ::
          {:ok, map()} | {:error, Error.t()}
  def validate(variable_schema, supplied, opts \\ [])

  def validate(variable_schema, supplied, _opts)
      when is_map(variable_schema) and is_map(supplied) and
             map_size(variable_schema) > @max_variable_count do
    {:error,
     Error.new(
       :invalid_variable_schema,
       "variable schema declares #{map_size(variable_schema)} variables, exceeding the maximum of #{@max_variable_count}",
       details: %{max_variable_count: @max_variable_count, actual: map_size(variable_schema)}
     )}
  end

  def validate(variable_schema, supplied, opts)
      when is_map(variable_schema) and is_map(supplied) do
    permissive = is_list(opts) and Keyword.get(opts, :permissive, false) == true
    supplied_norm = normalize_keys(supplied)

    unknown_errors =
      if permissive do
        []
      else
        supplied_norm
        |> Map.keys()
        |> Enum.reject(&Map.has_key?(variable_schema, &1))
        |> Enum.map(&unknown_error/1)
      end

    {resolved, var_errors} =
      Enum.reduce(variable_schema, {%{}, []}, fn {name, spec}, {res, errs} ->
        case resolve_variable(name, spec, supplied_norm) do
          {:ok, value} -> {Map.put(res, name, value), errs}
          {:error, err} -> {res, [err | errs]}
        end
      end)

    case unknown_errors ++ var_errors do
      [] -> {:ok, resolved}
      errors -> {:error, build_error(errors)}
    end
  end

  def validate(variable_schema, _supplied, _opts) when not is_map(variable_schema) do
    {:error, Error.new(:invalid_variable_schema, "variable schema must be a map")}
  end

  def validate(_variable_schema, supplied, _opts) when not is_map(supplied) do
    {:error, Error.new(:invalid_variable, "supplied variables must be a map")}
  end

  @doc """
  Returns a copy of `resolved` with every variable whose schema spec has
  `"sensitive" => true` replaced by the literal string `"[REDACTED]"`.

  Intended for human-facing display / logging / telemetry / error context.
  """
  @spec redact(map(), map()) :: map()
  def redact(variable_schema, resolved) when is_map(variable_schema) and is_map(resolved) do
    Map.new(resolved, fn {name, value} ->
      if sensitive?(variable_schema, name), do: {name, @redacted}, else: {name, value}
    end)
  end

  @doc """
  Returns `true` when the variable `name` is declared `"sensitive" => true` in
  `variable_schema`.
  """
  @spec sensitive?(map(), String.t()) :: boolean()
  def sensitive?(variable_schema, name) when is_map(variable_schema) do
    case Map.get(variable_schema, name) do
      spec when is_map(spec) ->
        Map.get(spec, "sensitive") == true or Map.get(spec, :sensitive) == true

      _ ->
        false
    end
  end

  def sensitive?(_variable_schema, _name), do: false

  # --- resolution ---

  defp resolve_variable(name, spec, supplied) when is_map(spec) do
    cond do
      not Map.has_key?(supplied, name) ->
        resolve_absent(name, spec)

      is_nil(Map.get(supplied, name)) ->
        if required?(spec), do: {:error, missing_error(name)}, else: {:ok, nil}

      true ->
        validate_value(name, spec, Map.get(supplied, name))
    end
  end

  defp resolve_variable(name, _spec, _supplied) do
    {:error,
     %{variable: to_string(name), code: :invalid_variable, reason: "variable spec is not a map"}}
  end

  defp resolve_absent(name, spec) do
    cond do
      Map.has_key?(spec, "default") -> validate_value(name, spec, Map.get(spec, "default"))
      Map.has_key?(spec, :default) -> validate_value(name, spec, Map.get(spec, :default))
      required?(spec) -> {:error, missing_error(name)}
      true -> {:ok, nil}
    end
  end

  defp validate_value(name, spec, value) do
    case validate_scalar(fetch_type(spec), value, constraints(spec)) do
      {:ok, coerced} -> {:ok, coerced}
      {:error, reason} -> {:error, invalid_error(name, reason)}
    end
  end

  # --- per-type scalar validation/coercion (reused for list items) ---

  @doc false
  @spec validate_scalar(term(), term(), map()) :: {:ok, term()} | {:error, String.t()}
  def validate_scalar("string", v, c), do: validate_string(v, c)
  def validate_scalar("text", v, c), do: validate_string(v, c)

  def validate_scalar("integer", v, c) do
    with {:ok, i} <- coerce_integer(v), do: check_min_max(i, c)
  end

  def validate_scalar("float", v, c) do
    with {:ok, f} <- coerce_float(v), do: check_min_max(f, c)
  end

  def validate_scalar("decimal", v, c) do
    with {:ok, d} <- coerce_decimal(v), do: check_decimal_bounds(d, c)
  end

  def validate_scalar("boolean", v, _c) when is_boolean(v), do: {:ok, v}
  def validate_scalar("boolean", _v, _c), do: {:error, "must be a boolean (true or false)"}

  def validate_scalar("enum", v, c), do: validate_enum(v, c)
  def validate_scalar("list", v, c), do: validate_list(v, c)

  def validate_scalar("map", v, _c) when is_map(v), do: {:ok, v}
  def validate_scalar("map", _v, _c), do: {:error, "must be a map"}

  def validate_scalar("json", v, _c), do: validate_json(v)
  def validate_scalar("date", v, _c), do: coerce_date(v)
  def validate_scalar("datetime", v, _c), do: coerce_datetime(v)
  def validate_scalar("uuid", v, _c), do: validate_uuid(v)
  def validate_scalar("url", v, _c), do: validate_url(v)
  def validate_scalar("email", v, _c), do: validate_email(v)
  def validate_scalar(_unknown, _v, _c), do: {:error, "unknown variable type"}

  defp validate_string(v, _c) when is_binary(v) and byte_size(v) > @max_string_bytes do
    {:error, "exceeds the maximum of #{@max_string_bytes} bytes"}
  end

  defp validate_string(v, c) when is_binary(v) do
    size = String.length(v)

    with :ok <- check_min_length(size, c),
         :ok <- check_max_length(size, c),
         :ok <- check_pattern(v, c) do
      {:ok, v}
    end
  end

  defp validate_string(_v, _c), do: {:error, "must be a string"}

  defp coerce_integer(v) when is_integer(v), do: {:ok, v}

  defp coerce_integer(v) when is_binary(v) do
    case Integer.parse(String.trim(v)) do
      {i, ""} -> {:ok, i}
      _ -> {:error, "must be an integer"}
    end
  end

  defp coerce_integer(_), do: {:error, "must be an integer"}

  defp coerce_float(v) when is_float(v), do: {:ok, v}
  defp coerce_float(v) when is_integer(v), do: {:ok, v * 1.0}

  defp coerce_float(v) when is_binary(v) do
    case Float.parse(String.trim(v)) do
      {f, ""} -> {:ok, f}
      _ -> {:error, "must be a number"}
    end
  end

  defp coerce_float(_), do: {:error, "must be a number"}

  defp coerce_decimal(%Decimal{} = d), do: {:ok, d}
  defp coerce_decimal(v) when is_integer(v), do: {:ok, Decimal.new(v)}
  defp coerce_decimal(v) when is_float(v), do: {:ok, Decimal.from_float(v)}

  defp coerce_decimal(v) when is_binary(v) do
    case Decimal.parse(String.trim(v)) do
      {d, ""} -> {:ok, d}
      _ -> {:error, "must be a decimal"}
    end
  end

  defp coerce_decimal(_), do: {:error, "must be a decimal"}

  defp validate_enum(v, c) do
    case Map.get(c, "allowed_values") do
      values when is_list(values) ->
        if v in values, do: {:ok, v}, else: {:error, "must be one of the allowed values"}

      _ ->
        {:error, "enum variable has no allowed_values configured"}
    end
  end

  defp validate_list(v, c) when is_list(v) do
    with {:ok, items} <- validate_list_items(v, Map.get(c, "items")),
         :ok <- check_min_length(length(items), c),
         :ok <- check_max_length(length(items), c) do
      {:ok, items}
    end
  end

  defp validate_list(_v, _c), do: {:error, "must be a list"}

  defp validate_list_items(list, item_type) when is_binary(item_type) do
    result =
      Enum.reduce_while(list, {:ok, []}, fn elem, {:ok, acc} ->
        case validate_scalar(item_type, elem, %{}) do
          {:ok, coerced} -> {:cont, {:ok, [coerced | acc]}}
          {:error, reason} -> {:halt, {:error, "list element invalid: #{reason}"}}
        end
      end)

    case result do
      {:ok, acc} -> {:ok, Enum.reverse(acc)}
      err -> err
    end
  end

  defp validate_list_items(list, _no_item_type), do: {:ok, list}

  defp validate_json(v) when is_binary(v) do
    case Jason.decode(v) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, _} -> {:error, "must be valid JSON"}
    end
  end

  defp validate_json(v) when is_map(v) or is_list(v), do: {:ok, v}
  defp validate_json(_), do: {:error, "must be a JSON value"}

  defp coerce_date(%Date{} = d), do: {:ok, d}

  defp coerce_date(v) when is_binary(v) do
    case Date.from_iso8601(String.trim(v)) do
      {:ok, d} -> {:ok, d}
      {:error, _} -> {:error, "must be an ISO8601 date"}
    end
  end

  defp coerce_date(_), do: {:error, "must be a date"}

  defp coerce_datetime(%DateTime{} = d), do: {:ok, d}

  defp coerce_datetime(v) when is_binary(v) do
    case DateTime.from_iso8601(String.trim(v)) do
      {:ok, d, _offset} -> {:ok, d}
      {:error, _} -> {:error, "must be an ISO8601 datetime"}
    end
  end

  defp coerce_datetime(_), do: {:error, "must be a datetime"}

  defp validate_uuid(v) when is_binary(v) do
    if Regex.match?(@uuid_regex, v), do: {:ok, v}, else: {:error, "must be a UUID"}
  end

  defp validate_uuid(_), do: {:error, "must be a UUID"}

  defp validate_url(v) when is_binary(v) do
    case URI.new(v) do
      {:ok, %URI{scheme: scheme, host: host}}
      when is_binary(scheme) and is_binary(host) and host != "" ->
        {:ok, v}

      _ ->
        {:error, "must be a valid URL with scheme and host"}
    end
  end

  defp validate_url(_), do: {:error, "must be a URL"}

  defp validate_email(v) when is_binary(v) do
    if Regex.match?(@email_regex, v),
      do: {:ok, v},
      else: {:error, "must be a valid email address"}
  end

  defp validate_email(_), do: {:error, "must be an email address"}

  # --- constraint helpers ---

  defp check_min_max(value, c) do
    min = Map.get(c, "min")
    max = Map.get(c, "max")

    cond do
      is_number(min) and value < min -> {:error, "must be >= #{min}"}
      is_number(max) and value > max -> {:error, "must be <= #{max}"}
      true -> {:ok, value}
    end
  end

  defp check_decimal_bounds(value, c) do
    min = to_decimal(Map.get(c, "min"))
    max = to_decimal(Map.get(c, "max"))

    cond do
      match?(%Decimal{}, min) and Decimal.compare(value, min) == :lt ->
        {:error, "must be >= #{Map.get(c, "min")}"}

      match?(%Decimal{}, max) and Decimal.compare(value, max) == :gt ->
        {:error, "must be <= #{Map.get(c, "max")}"}

      true ->
        {:ok, value}
    end
  end

  defp to_decimal(nil), do: nil
  defp to_decimal(%Decimal{} = d), do: d
  defp to_decimal(v) when is_integer(v), do: Decimal.new(v)
  defp to_decimal(v) when is_float(v), do: Decimal.from_float(v)

  defp to_decimal(v) when is_binary(v) do
    case Decimal.parse(v) do
      {d, ""} -> d
      _ -> nil
    end
  end

  defp to_decimal(_), do: nil

  defp check_min_length(size, c) when is_integer(size) do
    case Map.get(c, "min_length") do
      n when is_integer(n) and size < n -> {:error, "length must be >= #{n}"}
      _ -> :ok
    end
  end

  defp check_max_length(size, c) when is_integer(size) do
    case Map.get(c, "max_length") do
      n when is_integer(n) and size > n -> {:error, "length must be <= #{n}"}
      _ -> :ok
    end
  end

  defp check_pattern(v, c) do
    case Map.get(c, "pattern") do
      nil ->
        :ok

      pattern when is_binary(pattern) ->
        case Regex.compile(pattern) do
          {:ok, re} -> match_pattern(re, v)
          {:error, _} -> {:error, "invalid pattern constraint"}
        end

      %Regex{} = re ->
        match_pattern(re, v)

      _ ->
        {:error, "invalid pattern constraint"}
    end
  end

  defp match_pattern(re, v) do
    if Regex.match?(re, v), do: :ok, else: {:error, "does not match required pattern"}
  end

  # --- spec helpers ---

  defp required?(spec) do
    cond do
      Map.has_key?(spec, "required") -> Map.get(spec, "required") == true
      Map.has_key?(spec, :required) -> Map.get(spec, :required) == true
      true -> true
    end
  end

  defp fetch_type(spec), do: Map.get(spec, "type", Map.get(spec, :type))

  defp constraints(spec) do
    case Map.get(spec, "constraints", Map.get(spec, :constraints, %{})) do
      c when is_map(c) -> c
      _ -> %{}
    end
  end

  defp normalize_keys(map), do: Map.new(map, fn {k, v} -> {to_string(k), v} end)

  # --- error construction (value-free) ---

  defp missing_error(name),
    do: %{
      variable: to_string(name),
      code: :missing_variable,
      reason: "is required but was not supplied"
    }

  defp unknown_error(name),
    do: %{
      variable: to_string(name),
      code: :unknown_variable,
      reason: "is not declared in the variable schema"
    }

  defp invalid_error(name, reason),
    do: %{variable: to_string(name), code: :invalid_variable, reason: reason}

  defp build_error(errors) do
    sorted = Enum.sort_by(errors, & &1.variable)

    code =
      case sorted |> Enum.map(& &1.code) |> Enum.uniq() do
        [single] -> single
        _ -> :invalid_variable
      end

    Error.new(code, "variable validation failed (#{length(sorted)} problem(s))",
      details: %{errors: sorted}
    )
  end
end

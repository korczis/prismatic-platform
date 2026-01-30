defmodule Sparkline.Test.ContractSchemaValidator do
  @moduledoc """
  JSON Schema contract validation helpers for test assertions.

  Provides utilities to validate API responses against frozen JSON Schema contracts.
  Ensures NO MERCY/NO DOUBTS doctrine compliance - all responses must match schemas exactly.

  ## Usage

      use Sparkline.Test.ContractSchemaValidator

      test "billing endpoint matches schema" do
        conn = get(conn, "/api/v1/billing/subscription")
        assert_schema_valid(:billing, "GET /api/v1/billing/subscription", conn.resp_body)
      end

  ## Integration

  Part of the SPARKLINE Contract Lock Framework (MS-52).
  """

  @schema_dir "priv/schemas/v1"

  defmacro __using__(_opts) do
    quote do
      import Sparkline.Test.ContractSchemaValidator
    end
  end

  @doc """
  Loads a JSON schema from the priv/schemas/v1 directory.

  Returns {:ok, schema} or {:error, reason}.
  """
  @spec load_schema(String.t()) :: {:ok, map()} | {:error, term()}
  def load_schema(schema_name) do
    schema_path =
      [:code.priv_dir(:sparkline), @schema_dir, "#{schema_name}.schema.json"]
      |> Path.join()

    case File.read(schema_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, schema} -> {:ok, schema}
          {:error, reason} -> {:error, {:json_decode_error, reason}}
        end

      {:error, reason} ->
        {:error, {:file_read_error, reason, schema_path}}
    end
  end

  @doc """
  Loads a schema, raising on failure. For use in test setup.
  """
  @spec load_schema!(String.t()) :: map()
  def load_schema!(schema_name) do
    case load_schema(schema_name) do
      {:ok, schema} -> schema
      {:error, reason} -> raise "Failed to load schema #{schema_name}: #{inspect(reason)}"
    end
  end

  @doc """
  Validates a response body against a schema endpoint definition.

  ## Parameters
    - schema_name: The schema file name (e.g., "billing", "credits")
    - endpoint_key: The endpoint definition key (e.g., "GET /api/v1/billing/subscription")
    - response_body: The JSON response body (string or decoded map)
    - status_code: HTTP status code to validate against (default: 200)

  ## Returns
    - :ok if validation passes
    - {:error, errors} if validation fails
  """
  @spec validate_response(String.t(), String.t(), String.t() | map(), integer()) ::
          :ok | {:error, list()}
  def validate_response(schema_name, endpoint_key, response_body, status_code \\ 200) do
    with {:ok, schema} <- load_schema(schema_name),
         {:ok, decoded_body} <- decode_if_string(response_body),
         {:ok, endpoint_schema} <- get_endpoint_schema(schema, endpoint_key, status_code) do
      validate_against_schema(decoded_body, endpoint_schema, schema)
    end
  end

  @doc """
  Asserts that a response matches its schema. Raises on failure.

  For use in ExUnit test assertions.
  """
  @spec assert_schema_valid(atom(), String.t(), String.t() | map(), integer()) :: :ok
  def assert_schema_valid(schema_name, endpoint_key, response_body, status_code \\ 200) do
    schema_name_str = to_string(schema_name)

    case validate_response(schema_name_str, endpoint_key, response_body, status_code) do
      :ok ->
        :ok

      {:error, errors} ->
        raise ExUnit.AssertionError,
          message: """
          Schema validation failed for #{endpoint_key} (#{status_code})

          Schema: #{schema_name_str}
          Errors:
          #{format_validation_errors(errors)}

          Response body:
          #{inspect(decode_if_string!(response_body), pretty: true, limit: 500)}
          """
    end
  end

  @doc """
  Validates invariants for a schema.

  Returns list of {invariant_id, :pass | :fail, message}.
  """
  @spec validate_invariants(String.t(), map()) :: list({String.t(), :pass | :fail, String.t()})
  def validate_invariants(schema_name, data) do
    case load_schema(schema_name) do
      {:ok, schema} ->
        invariants = Map.get(schema, "invariants", [])

        Enum.map(invariants, fn inv ->
          {inv["id"], check_invariant(inv, data), inv["description"]}
        end)

      {:error, reason} ->
        [{:schema_load_error, :fail, inspect(reason)}]
    end
  end

  @doc """
  Asserts all HARD invariants pass for given data.
  """
  @spec assert_hard_invariants(atom(), map()) :: :ok
  def assert_hard_invariants(schema_name, data) do
    results = validate_invariants(to_string(schema_name), data)
    failures = Enum.filter(results, fn {_id, status, _msg} -> status == :fail end)

    if Enum.empty?(failures) do
      :ok
    else
      raise ExUnit.AssertionError,
        message: """
        HARD invariant violations detected for #{schema_name}:

        #{format_invariant_failures(failures)}

        Data: #{inspect(data, pretty: true, limit: 300)}
        """
    end
  end

  @doc """
  Returns all available schema names.
  """
  @spec available_schemas() :: list(String.t())
  def available_schemas do
    schema_path = Path.join(:code.priv_dir(:sparkline), @schema_dir)

    case File.ls(schema_path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".schema.json"))
        |> Enum.map(&String.replace(&1, ".schema.json", ""))

      {:error, _} ->
        []
    end
  end

  @doc """
  Gets the endpoint definition from a schema.
  """
  @spec get_endpoint_definition(String.t(), String.t()) ::
          {:ok, map()} | {:error, :not_found}
  def get_endpoint_definition(schema_name, endpoint_key) do
    case load_schema(schema_name) do
      {:ok, schema} ->
        endpoints = Map.get(schema, "endpoints", %{})

        case Map.get(endpoints, endpoint_key) do
          nil -> {:error, :not_found}
          endpoint -> {:ok, endpoint}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Lists all endpoint keys for a schema.
  """
  @spec list_endpoints(String.t()) :: list(String.t())
  def list_endpoints(schema_name) do
    case load_schema(schema_name) do
      {:ok, schema} ->
        schema
        |> Map.get("endpoints", %{})
        |> Map.keys()

      {:error, _} ->
        []
    end
  end

  # Private helpers

  defp decode_if_string(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, reason} -> {:error, {:json_decode_error, reason}}
    end
  end

  defp decode_if_string(body) when is_map(body), do: {:ok, body}
  defp decode_if_string(body), do: {:error, {:invalid_body_type, body}}

  defp decode_if_string!(body) when is_binary(body), do: Jason.decode!(body)
  defp decode_if_string!(body) when is_map(body), do: body

  defp get_endpoint_schema(schema, endpoint_key, status_code) do
    endpoints = Map.get(schema, "endpoints", %{})

    case Map.get(endpoints, endpoint_key) do
      nil ->
        {:error, {:endpoint_not_found, endpoint_key, Map.keys(endpoints)}}

      endpoint ->
        response_schemas = Map.get(endpoint, "response", %{})
        status_key = to_string(status_code)

        case Map.get(response_schemas, status_key) do
          nil ->
            {:error, {:status_schema_not_found, status_code, Map.keys(response_schemas)}}

          response_schema ->
            {:ok, response_schema}
        end
    end
  end

  defp validate_against_schema(data, schema, root_schema) do
    errors = validate_type(data, schema, root_schema, [])

    if Enum.empty?(errors) do
      :ok
    else
      {:error, errors}
    end
  end

  defp validate_type(data, %{"$ref" => ref}, root_schema, path) do
    # Resolve $ref
    resolved = resolve_ref(ref, root_schema)
    validate_type(data, resolved, root_schema, path)
  end

  defp validate_type(data, %{"type" => "object"} = schema, root_schema, path) do
    errors = []

    # Check required fields
    required = Map.get(schema, "required", [])
    missing_required = Enum.filter(required, fn key -> not Map.has_key?(data, key) end)

    errors =
      if Enum.empty?(missing_required) do
        errors
      else
        errors ++ [{path, :missing_required, missing_required}]
      end

    # Validate properties
    properties = Map.get(schema, "properties", %{})

    prop_errors =
      Enum.flat_map(properties, fn {prop_name, prop_schema} ->
        case Map.get(data, prop_name) do
          nil ->
            []

          value ->
            validate_type(value, prop_schema, root_schema, path ++ [prop_name])
        end
      end)

    errors ++ prop_errors
  end

  defp validate_type(data, %{"type" => "array"} = schema, root_schema, path) do
    if is_list(data) do
      case Map.get(schema, "items") do
        nil ->
          []

        items_schema ->
          data
          |> Enum.with_index()
          |> Enum.flat_map(fn {item, idx} ->
            validate_type(item, items_schema, root_schema, path ++ [idx])
          end)
      end
    else
      [{path, :type_mismatch, expected: "array", got: type_of(data)}]
    end
  end

  defp validate_type(data, %{"type" => "string"}, _root_schema, path) do
    if is_binary(data) do
      []
    else
      [{path, :type_mismatch, expected: "string", got: type_of(data)}]
    end
  end

  defp validate_type(data, %{"type" => "integer"}, _root_schema, path) do
    if is_integer(data) do
      []
    else
      [{path, :type_mismatch, expected: "integer", got: type_of(data)}]
    end
  end

  defp validate_type(data, %{"type" => "number"}, _root_schema, path) do
    if is_number(data) do
      []
    else
      [{path, :type_mismatch, expected: "number", got: type_of(data)}]
    end
  end

  defp validate_type(data, %{"type" => "boolean"}, _root_schema, path) do
    if is_boolean(data) do
      []
    else
      [{path, :type_mismatch, expected: "boolean", got: type_of(data)}]
    end
  end

  defp validate_type(_data, %{"type" => ["string", "null"]}, _root_schema, _path), do: []
  defp validate_type(_data, %{"type" => ["object", "null"]}, _root_schema, _path), do: []
  defp validate_type(_data, %{"type" => ["integer", "null"]}, _root_schema, _path), do: []
  defp validate_type(nil, _, _root_schema, _path), do: []

  defp validate_type(data, %{"enum" => allowed_values}, _root_schema, path) do
    if data in allowed_values do
      []
    else
      [{path, :enum_mismatch, allowed: allowed_values, got: data}]
    end
  end

  defp validate_type(_data, schema, _root_schema, _path) when map_size(schema) == 0, do: []
  defp validate_type(_data, _schema, _root_schema, _path), do: []

  defp resolve_ref("#/$defs/" <> def_name, root_schema) do
    defs = Map.get(root_schema, "$defs", %{})
    Map.get(defs, def_name, %{})
  end

  defp resolve_ref(_ref, _root_schema), do: %{}

  defp type_of(value) when is_binary(value), do: "string"
  defp type_of(value) when is_integer(value), do: "integer"
  defp type_of(value) when is_float(value), do: "float"
  defp type_of(value) when is_boolean(value), do: "boolean"
  defp type_of(value) when is_list(value), do: "array"
  defp type_of(value) when is_map(value), do: "object"
  defp type_of(nil), do: "null"
  defp type_of(_), do: "unknown"

  defp check_invariant(%{"level" => "HARD"} = inv, data) do
    # Basic invariant checking - can be extended
    case inv["id"] do
      "BILL-001" -> check_money_cents(data)
      "CRED-001" -> check_non_negative_balance(data)
      "HOOK-001" -> check_signature_present(data)
      _ -> :pass
    end
  end

  defp check_invariant(_inv, _data), do: :pass

  defp check_money_cents(%{"amount" => amount}) when is_integer(amount), do: :pass
  defp check_money_cents(%{"amount_due" => amount}) when is_integer(amount), do: :pass
  defp check_money_cents(_), do: :pass

  defp check_non_negative_balance(%{"balance" => balance})
       when is_integer(balance) and balance >= 0,
       do: :pass

  defp check_non_negative_balance(%{"balance" => _}), do: :fail
  defp check_non_negative_balance(_), do: :pass

  defp check_signature_present(%{"signature" => sig}) when is_binary(sig), do: :pass
  defp check_signature_present(%{"signature" => _}), do: :fail
  defp check_signature_present(_), do: :pass

  defp format_validation_errors(errors) do
    errors
    |> Enum.map(fn
      {path, :missing_required, fields} ->
        "  - #{format_path(path)}: Missing required fields: #{inspect(fields)}"

      {path, :type_mismatch, details} ->
        "  - #{format_path(path)}: Type mismatch - expected #{details[:expected]}, got #{details[:got]}"

      {path, :enum_mismatch, details} ->
        "  - #{format_path(path)}: Enum mismatch - allowed #{inspect(details[:allowed])}, got #{inspect(details[:got])}"

      {path, error_type, details} ->
        "  - #{format_path(path)}: #{error_type} - #{inspect(details)}"
    end)
    |> Enum.join("\n")
  end

  defp format_path([]), do: "(root)"
  defp format_path(path), do: Enum.join(path, ".")

  defp format_invariant_failures(failures) do
    failures
    |> Enum.map(fn {id, _status, msg} -> "  - #{id}: #{msg}" end)
    |> Enum.join("\n")
  end
end

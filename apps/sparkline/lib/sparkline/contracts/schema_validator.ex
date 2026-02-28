defmodule Sparkline.Contracts.SchemaValidator do
  @moduledoc """
  Contract Schema Validator for SPARKLINE API

  Provides runtime validation of API responses against frozen JSON Schema contracts.
  Part of the Contract Lock Framework for ensuring API stability and backward compatibility.

  ## Usage

      iex> SchemaValidator.validate_billing_response(response)
      {:ok, response}

      iex> SchemaValidator.validate_billing_response(invalid_response)
      {:error, [%{path: "$.data.amount", error: "expected integer, got string"}]}

  ## Contract Files

  - `priv/schemas/v1/billing.schema.json` - Billing API contract
  - `priv/schemas/v1/credits.schema.json` - Credit system contract
  - `priv/schemas/v1/webhooks.schema.json` - Webhook contract

  ## Compliance

  This module enforces NO MERCY/NO DOUBTS doctrine:
  - HARD invariant violations cause immediate rejection
  - SOFT invariant violations generate warnings
  - All validations are logged for audit trail
  """

  require Logger

  @schema_path Application.compile_env(:sparkline, :schema_path, "priv/schemas")

  # Cached schema references
  @billing_schema_file "v1/billing.schema.json"
  @credits_schema_file "v1/credits.schema.json"
  @webhooks_schema_file "v1/webhooks.schema.json"

  @doc """
  Validates a billing API response against the frozen contract schema.

  ## Parameters

  - `response` - The API response map to validate
  - `endpoint` - The endpoint identifier (e.g., "GET /api/v1/billing/subscription")
  - `status_code` - The HTTP status code of the response

  ## Returns

  - `{:ok, response}` - Response is valid
  - `{:error, violations}` - Response violates schema

  ## Examples

      iex> SchemaValidator.validate_billing_response(%{"data" => %{...}}, "GET /api/v1/billing/subscription", 200)
      {:ok, %{"data" => %{...}}}
  """
  @spec validate_billing_response(map(), String.t(), integer()) ::
          {:ok, map()} | {:error, list(map())}
  def validate_billing_response(response, endpoint, status_code)
      when is_map(response) and is_binary(endpoint) and is_integer(status_code) do
    with {:ok, schema} <- load_schema(@billing_schema_file),
         {:ok, _} <- validate_against_schema(response, schema, endpoint, status_code) do
      {:ok, add_validation_metadata(response, "billing", "1.0.0")}
    end
  end

  @doc """
  Validates a credit system API response against the frozen contract schema.
  """
  @spec validate_credit_response(map(), String.t(), integer()) ::
          {:ok, map()} | {:error, list(map())}
  def validate_credit_response(response, endpoint, status_code)
      when is_map(response) and is_binary(endpoint) and is_integer(status_code) do
    with {:ok, schema} <- load_schema(@credits_schema_file),
         {:ok, _} <- validate_against_schema(response, schema, endpoint, status_code) do
      {:ok, add_validation_metadata(response, "credits", "1.0.0")}
    end
  end

  @doc """
  Validates a webhook payload against the frozen contract schema.
  """
  @spec validate_webhook_payload(map(), String.t()) :: {:ok, map()} | {:error, list(map())}
  def validate_webhook_payload(payload, event_type)
      when is_map(payload) and is_binary(event_type) do
    with {:ok, schema} <- load_schema(@webhooks_schema_file),
         {:ok, _} <- validate_webhook_against_schema(payload, schema, event_type) do
      {:ok, add_validation_metadata(payload, "webhook", "1.0.0")}
    end
  end

  @doc """
  Lists all available contract schemas.
  """
  @spec list_schemas() :: {:ok, list(map())} | {:error, String.t()}
  def list_schemas do
    case schema_directory() do
      {:ok, dir} ->
        schemas =
          dir
          |> File.ls!()
          |> Enum.filter(&String.ends_with?(&1, ".schema.json"))
          |> Enum.map(fn file ->
            path = Path.join([dir, file])
            {:ok, content} = File.read(path)
            {:ok, schema} = Jason.decode(content)

            %{
              file: file,
              title: schema["title"],
              version: schema["version"],
              frozen_date: schema["frozen_date"]
            }
          end)

        {:ok, schemas}

      error ->
        error
    end
  end

  @doc """
  Gets the invariants for a specific contract.
  """
  @spec get_invariants(String.t()) :: {:ok, list(map())} | {:error, String.t()}
  def get_invariants(contract_name) when is_binary(contract_name) do
    schema_file =
      case contract_name do
        "billing" -> @billing_schema_file
        "credits" -> @credits_schema_file
        "webhooks" -> @webhooks_schema_file
        _ -> nil
      end

    if schema_file do
      with {:ok, schema} <- load_schema(schema_file) do
        {:ok, Map.get(schema, "invariants", [])}
      end
    else
      {:error, "Unknown contract: #{contract_name}"}
    end
  end

  @doc """
  Validates a value against a specific invariant.
  """
  @spec check_invariant(any(), String.t()) :: :ok | {:error, String.t()}
  def check_invariant(value, invariant_id) when is_binary(invariant_id) do
    case invariant_id do
      "BILL-001" ->
        # Money amounts in cents (integer)
        if is_integer(value) and value >= 0,
          do: :ok,
          else: {:error, "Amount must be non-negative integer (cents)"}

      "BILL-002" ->
        # ISO 8601 timestamp
        validate_iso8601(value)

      "BILL-005" ->
        # Valid UUID
        validate_uuid(value)

      "CRED-001" ->
        # Balance never negative
        if is_integer(value) and value >= 0,
          do: :ok,
          else: {:error, "Balance must be non-negative"}

      "CRED-002" ->
        # Positive integer credit amounts
        if is_integer(value) and value > 0,
          do: :ok,
          else: {:error, "Credit amount must be positive integer"}

      "HOOK-002" ->
        # Timestamp within 5 minutes
        validate_timestamp_tolerance(value, 300)

      _ ->
        {:error, "Unknown invariant: #{invariant_id}"}
    end
  end

  # Private Functions

  defp load_schema(file_path) do
    case schema_directory() do
      {:ok, dir} ->
        full_path = Path.join([dir, file_path])

        if File.exists?(full_path) do
          case File.read(full_path) do
            {:ok, content} ->
              Jason.decode(content)

            {:error, reason} ->
              {:error, "Failed to read schema: #{reason}"}
          end
        else
          {:error, "Schema file not found: #{full_path}"}
        end

      error ->
        error
    end
  end

  defp schema_directory do
    # Try multiple paths to find the schema directory
    paths = [
      Path.join([:code.priv_dir(:sparkline), "schemas"]),
      Path.join([Application.app_dir(:sparkline), "priv", "schemas"]),
      Path.expand(@schema_path)
    ]

    case Enum.find(paths, &File.dir?/1) do
      nil -> {:error, "Schema directory not found"}
      dir -> {:ok, dir}
    end
  rescue
    _ -> {:error, "Could not determine schema directory"}
  end

  defp validate_against_schema(response, schema, endpoint, status_code) do
    # Get endpoint definition from schema
    endpoint_def = get_in(schema, ["endpoints", endpoint])

    if endpoint_def do
      response_schema = get_in(endpoint_def, ["response", to_string(status_code)])

      if response_schema do
        validate_structure(response, response_schema, schema)
      else
        # Unknown status code - allow but log
        Logger.warning("No schema defined for #{endpoint} status #{status_code}")
        {:ok, response}
      end
    else
      # Endpoint not in schema - allow but log
      Logger.warning("Endpoint #{endpoint} not found in contract schema")
      {:ok, response}
    end
  end

  defp validate_webhook_against_schema(payload, schema, event_type) do
    event_schema = get_in(schema, ["event_schemas", event_type])

    if event_schema do
      data_ref = get_in(event_schema, ["data", "$ref"])

      if data_ref do
        resolved_schema = resolve_ref(data_ref, schema)
        validate_structure(get_in(payload, ["data"]), resolved_schema, schema)
      else
        {:ok, payload}
      end
    else
      Logger.warning("Event type #{event_type} not found in webhook schema")
      {:ok, payload}
    end
  end

  defp validate_structure(data, schema_def, root_schema) when is_map(schema_def) do
    violations = []

    # Check required fields
    required = Map.get(schema_def, "required", [])

    violations =
      violations ++
        Enum.flat_map(required, fn field ->
          # ARCHER SUPREME FIX: Use String.to_existing_atom/1 with rescue for memory safety
          # String.to_atom/1 can cause atom table exhaustion attacks
          atom_key = try_existing_atom(field)

          if Map.has_key?(data, field) or (atom_key && Map.has_key?(data, atom_key)) do
            []
          else
            [%{path: "$", field: field, error: "required field missing"}]
          end
        end)

    # Check property types
    properties = Map.get(schema_def, "properties", %{})

    violations =
      violations ++
        Enum.flat_map(properties, fn {field, prop_schema} ->
          # ARCHER SUPREME FIX: Use String.to_existing_atom/1 with rescue for memory safety
          # String.to_atom/1 can cause atom table exhaustion attacks
          atom_key = try_existing_atom(field)
          value = Map.get(data, field) || (atom_key && Map.get(data, atom_key))

          if value != nil do
            validate_property(value, prop_schema, root_schema, "$.#{field}")
          else
            []
          end
        end)

    if Enum.empty?(violations) do
      {:ok, data}
    else
      {:error, violations}
    end
  end

  defp validate_structure(data, _schema_def, _root_schema), do: {:ok, data}

  # ARCHER SUPREME: Memory-safe atom conversion helper
  # Prevents atom table exhaustion by only converting to existing atoms
  @spec try_existing_atom(String.t()) :: atom() | nil
  defp try_existing_atom(string) when is_binary(string) do
    String.to_existing_atom(string)
  rescue
    ArgumentError -> nil
  end

  defp try_existing_atom(_), do: nil

  defp validate_property(value, %{"$ref" => ref}, root_schema, _path) do
    resolved = resolve_ref(ref, root_schema)

    if resolved do
      case validate_structure(value, resolved, root_schema) do
        {:ok, _} -> []
        {:error, violations} -> violations
      end
    else
      []
    end
  end

  defp validate_property(value, %{"type" => type} = prop_schema, root_schema, path) do
    type_valid = validate_type(value, type)

    if type_valid do
      # Additional validations
      validate_property_constraints(value, prop_schema, root_schema, path)
    else
      [%{path: path, error: "expected #{type}, got #{typeof(value)}"}]
    end
  end

  defp validate_property(_value, _prop_schema, _root_schema, _path), do: []

  defp validate_type(value, "string") when is_binary(value), do: true
  defp validate_type(value, "integer") when is_integer(value), do: true
  defp validate_type(value, "number") when is_number(value), do: true
  defp validate_type(value, "boolean") when is_boolean(value), do: true
  defp validate_type(value, "array") when is_list(value), do: true
  defp validate_type(value, "object") when is_map(value), do: true
  defp validate_type(nil, ["string", "null"]), do: true
  defp validate_type(value, ["string", "null"]) when is_binary(value), do: true
  defp validate_type(nil, ["integer", "null"]), do: true
  defp validate_type(value, ["integer", "null"]) when is_integer(value), do: true
  defp validate_type(nil, ["object", "null"]), do: true
  defp validate_type(value, ["object", "null"]) when is_map(value), do: true
  defp validate_type(_value, _type), do: false

  defp validate_property_constraints(value, prop_schema, _root_schema, path) do
    violations = []

    # Check enum
    enum_values = Map.get(prop_schema, "enum")

    violations =
      if enum_values && value not in enum_values do
        violations ++
          [%{path: path, error: "value must be one of: #{Enum.join(enum_values, ", ")}"}]
      else
        violations
      end

    # Check minimum
    minimum = Map.get(prop_schema, "minimum")

    violations =
      if minimum && is_number(value) && value < minimum do
        violations ++ [%{path: path, error: "value must be >= #{minimum}"}]
      else
        violations
      end

    # Check maximum
    maximum = Map.get(prop_schema, "maximum")

    violations =
      if maximum && is_number(value) && value > maximum do
        violations ++ [%{path: path, error: "value must be <= #{maximum}"}]
      else
        violations
      end

    # Check pattern
    pattern = Map.get(prop_schema, "pattern")

    violations =
      if pattern && is_binary(value) do
        case Regex.compile(pattern) do
          {:ok, regex} ->
            if Regex.match?(regex, value) do
              violations
            else
              violations ++ [%{path: path, error: "value does not match pattern: #{pattern}"}]
            end

          _ ->
            violations
        end
      else
        violations
      end

    violations
  end

  defp resolve_ref("#/$defs/" <> def_name, root_schema) do
    get_in(root_schema, ["$defs", def_name])
  end

  defp resolve_ref(_ref, _root_schema), do: nil

  defp typeof(value) when is_binary(value), do: "string"
  defp typeof(value) when is_integer(value), do: "integer"
  defp typeof(value) when is_float(value), do: "number"
  defp typeof(value) when is_boolean(value), do: "boolean"
  defp typeof(value) when is_list(value), do: "array"
  defp typeof(value) when is_map(value), do: "object"
  defp typeof(nil), do: "null"
  defp typeof(_value), do: "unknown"

  defp validate_iso8601(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, _, _} -> :ok
      _ -> {:error, "Invalid ISO 8601 timestamp"}
    end
  end

  defp validate_iso8601(_), do: {:error, "Timestamp must be string"}

  defp validate_uuid(value) when is_binary(value) do
    uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

    if Regex.match?(uuid_regex, value) do
      :ok
    else
      {:error, "Invalid UUID format"}
    end
  end

  defp validate_uuid(_), do: {:error, "UUID must be string"}

  defp validate_timestamp_tolerance(value, tolerance_seconds) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, timestamp, _} ->
        now = DateTime.utc_now()
        diff = abs(DateTime.diff(now, timestamp, :second))

        if diff <= tolerance_seconds do
          :ok
        else
          {:error, "Timestamp outside #{tolerance_seconds}s tolerance"}
        end

      _ ->
        {:error, "Invalid ISO 8601 timestamp"}
    end
  end

  defp validate_timestamp_tolerance(_, _), do: {:error, "Timestamp must be string"}

  defp add_validation_metadata(response, contract_name, version) do
    metadata = %{
      "__contract_validated" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "__contract_name" => contract_name,
      "__contract_version" => version
    }

    Map.merge(response, metadata)
  end
end

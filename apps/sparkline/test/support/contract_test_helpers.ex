defmodule SparklineWeb.ContractTestHelpers do
  @moduledoc """
  Test helpers for Contract Lock Framework validation.

  Provides assertion macros and utilities for testing API responses
  against frozen JSON Schema contracts.

  ## Usage

      use SparklineWeb.ContractTestHelpers

      test "billing response matches contract" do
        response = get(conn, "/api/v1/billing/subscription")

        assert_billing_contract(response, "GET /api/v1/billing/subscription", 200)
        assert_invariant!(response, "BILL-001")
        assert_invariant!(response, "BILL-002")
      end

  ## Compliance

  NO MERCY/NO DOUBTS Doctrine:
  - All HARD invariant failures are test failures
  - All SOFT invariant failures generate warnings
  - Contract violations block merge/deploy
  """

  import ExUnit.Assertions

  alias Sparkline.Contracts.SchemaValidator

  @doc """
  Macro to import contract test helpers into test module.
  """
  defmacro __using__(_opts) do
    quote do
      import SparklineWeb.ContractTestHelpers
    end
  end

  @doc """
  Asserts that a billing API response matches the frozen contract.

  ## Parameters

  - `conn` - The connection with response
  - `endpoint` - The endpoint identifier (e.g., "GET /api/v1/billing/subscription")
  - `expected_status` - Expected HTTP status code

  ## Examples

      assert_billing_contract(conn, "GET /api/v1/billing/subscription", 200)
  """
  def assert_billing_contract(conn, endpoint, expected_status) do
    assert conn.status == expected_status,
           "Expected status #{expected_status}, got #{conn.status}"

    response = decode_response(conn)

    case SchemaValidator.validate_billing_response(response, endpoint, expected_status) do
      {:ok, _validated} ->
        assert true

      {:error, violations} ->
        flunk("Billing contract violation:\n#{format_violations(violations)}")
    end
  end

  @doc """
  Asserts that a credit system API response matches the frozen contract.
  """
  def assert_credit_contract(conn, endpoint, expected_status) do
    assert conn.status == expected_status,
           "Expected status #{expected_status}, got #{conn.status}"

    response = decode_response(conn)

    case SchemaValidator.validate_credit_response(response, endpoint, expected_status) do
      {:ok, _validated} ->
        assert true

      {:error, violations} ->
        flunk("Credit contract violation:\n#{format_violations(violations)}")
    end
  end

  @doc """
  Asserts that a webhook payload matches the frozen contract.
  """
  def assert_webhook_contract(payload, event_type) when is_map(payload) do
    case SchemaValidator.validate_webhook_payload(payload, event_type) do
      {:ok, _validated} ->
        assert true

      {:error, violations} ->
        flunk("Webhook contract violation:\n#{format_violations(violations)}")
    end
  end

  @doc """
  Asserts that a specific invariant is satisfied.

  ## Parameters

  - `response` - The response map or connection
  - `invariant_id` - The invariant identifier (e.g., "BILL-001")
  - `value_path` - Path to the value to check (optional)

  ## Examples

      # Check that amount is in cents (integer)
      assert_invariant!(response, "BILL-001", ["data", "amount"])

      # Check timestamp format
      assert_invariant!(response, "BILL-002", ["data", "created_at"])
  """
  def assert_invariant!(response, invariant_id, value_path \\ nil) do
    response = normalize_response(response)

    value =
      if value_path do
        get_in(response, value_path)
      else
        response
      end

    case SchemaValidator.check_invariant(value, invariant_id) do
      :ok ->
        assert true

      {:error, message} ->
        path_str = if value_path, do: " at #{Enum.join(value_path, ".")}", else: ""

        flunk(
          "Invariant #{invariant_id} violated#{path_str}: #{message}\nValue: #{inspect(value)}"
        )
    end
  end

  @doc """
  Asserts that the response has the standard data envelope structure.

  Validates CRED-006: All responses MUST use data envelope pattern
  """
  def assert_data_envelope!(conn_or_response) do
    response = normalize_response(conn_or_response)

    assert Map.has_key?(response, "data"),
           "Response must have 'data' envelope. Got keys: #{inspect(Map.keys(response))}"
  end

  @doc """
  Asserts that an error response matches the standard error envelope.

  Validates BILL-004: Error responses have code + message fields
  """
  def assert_error_envelope!(conn_or_response) do
    response = normalize_response(conn_or_response)

    assert Map.has_key?(response, "error"),
           "Error response must have 'error' envelope. Got keys: #{inspect(Map.keys(response))}"

    error = response["error"]

    if is_map(error) do
      assert Map.has_key?(error, "code"),
             "Error must have 'code' field. Got: #{inspect(Map.keys(error))}"

      assert Map.has_key?(error, "message"),
             "Error must have 'message' field. Got: #{inspect(Map.keys(error))}"
    end
  end

  @doc """
  Asserts that all UUIDs in the response are valid RFC 4122 format.

  Validates BILL-005 and CRED-008
  """
  def assert_valid_uuids!(conn_or_response, uuid_fields) when is_list(uuid_fields) do
    response = normalize_response(conn_or_response)

    Enum.each(uuid_fields, fn field_path when is_list(field_path) ->
      value = get_in(response, field_path)

      if value do
        assert_invariant!(value, "BILL-005")
      end
    end)
  end

  @doc """
  Asserts that all timestamps in the response are valid ISO 8601 format.

  Validates BILL-002
  """
  def assert_valid_timestamps!(conn_or_response, timestamp_fields)
      when is_list(timestamp_fields) do
    response = normalize_response(conn_or_response)

    Enum.each(timestamp_fields, fn field_path when is_list(field_path) ->
      value = get_in(response, field_path)

      if value do
        assert_invariant!(value, "BILL-002")
      end
    end)
  end

  @doc """
  Asserts that money amounts are in cents (non-negative integers).

  Validates BILL-001
  """
  def assert_money_in_cents!(conn_or_response, amount_fields) when is_list(amount_fields) do
    response = normalize_response(conn_or_response)

    Enum.each(amount_fields, fn field_path when is_list(field_path) ->
      value = get_in(response, field_path)

      if value do
        assert_invariant!(value, "BILL-001")
      end
    end)
  end

  @doc """
  Asserts that pagination metadata is present and valid.

  Validates BILL-006 (SOFT - generates warning if missing)
  """
  def assert_pagination!(conn_or_response) do
    response = normalize_response(conn_or_response)

    cond do
      Map.has_key?(response, "metadata") ->
        metadata = response["metadata"]

        assert Map.has_key?(metadata, "page") or Map.has_key?(metadata, "total"),
               "Pagination metadata should include page/total information"

      Map.has_key?(response, "pagination") ->
        pagination = response["pagination"]

        assert Map.has_key?(pagination, "has_more") or Map.has_key?(pagination, "total"),
               "Pagination should include has_more or total"

      Map.has_key?(response, "data") and is_map(response["data"]) ->
        data = response["data"]

        if Map.has_key?(data, "pagination") do
          assert true
        else
          # SOFT invariant - warn but don't fail
          IO.warn("BILL-006: Response missing pagination metadata (SOFT violation)")
        end

      true ->
        IO.warn("BILL-006: Response missing pagination metadata (SOFT violation)")
    end
  end

  @doc """
  Asserts that the response contains required fields.
  """
  def assert_required_fields!(conn_or_response, required_fields) when is_list(required_fields) do
    response = normalize_response(conn_or_response)

    Enum.each(required_fields, fn
      field when is_binary(field) ->
        assert Map.has_key?(response, field) or Map.has_key?(response["data"], field),
               "Required field '#{field}' is missing"

      field_path when is_list(field_path) ->
        value = get_in(response, field_path)
        assert value != nil, "Required field at path #{inspect(field_path)} is missing"
    end)
  end

  @doc """
  Asserts that enum fields contain valid values.
  """
  def assert_enum_valid!(conn_or_response, field_path, allowed_values)
      when is_list(allowed_values) do
    response = normalize_response(conn_or_response)
    value = get_in(response, field_path)

    if value do
      assert value in allowed_values,
             "Field at #{inspect(field_path)} has invalid enum value '#{value}'. " <>
               "Allowed: #{inspect(allowed_values)}"
    end
  end

  @doc """
  Returns the contract version for a specific contract.
  """
  def contract_version(contract_name) do
    case contract_name do
      :billing -> "1.0.0"
      :credits -> "1.0.0"
      :webhooks -> "1.0.0"
      :auth -> "1.0.0"
      _ -> "unknown"
    end
  end

  @doc """
  Generates a test tag for contract tests.
  """
  def contract_test_tag(contract_name) do
    {:contract, contract_name}
  end

  # Private Helpers

  defp normalize_response(%Plug.Conn{} = conn), do: decode_response(conn)
  defp normalize_response(response) when is_map(response), do: response

  defp decode_response(%Plug.Conn{resp_body: body}) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> decoded
      {:error, _} -> %{}
    end
  end

  defp decode_response(_), do: %{}

  defp format_violations(violations) when is_list(violations) do
    violations
    |> Enum.map(fn
      %{path: path, field: field, error: error} ->
        "  - #{path}.#{field}: #{error}"

      %{path: path, error: error} ->
        "  - #{path}: #{error}"

      other ->
        "  - #{inspect(other)}"
    end)
    |> Enum.join("\n")
  end

  defp format_violations(violations), do: inspect(violations)
end

defmodule EpRun.ErrorTest do
  @moduledoc """
  Comprehensive test suite for EpRun.Error module.

  Tests the error taxonomy for the Epistemic Run system, covering:
  - Error construction functions
  - Error formatting
  - All error types in the taxonomy
  - Edge cases and invalid inputs
  """
  use ExUnit.Case, async: true
  doctest EpRun.Error

  alias EpRun.Error

  # =============================================================================
  # Tests for invalid/2 - field validation error construction
  # =============================================================================

  describe "invalid/2" do
    test "creates field validation error with atom field and atom reason" do
      error = Error.invalid(:confidence, :range)
      assert error == {:invalid, :confidence, :range}
    end

    test "creates field validation error with atom field and binary reason" do
      error = Error.invalid(:name, "must not be empty")
      assert error == {:invalid, :name, "must not be empty"}
    end

    test "creates field validation error with atom field and tuple reason" do
      error = Error.invalid(:value, {:min, 0, :max, 100})
      assert error == {:invalid, :value, {:min, 0, :max, 100}}
    end

    test "handles various field names" do
      fields = [
        :ts_mono,
        :stage,
        :confidence_drift,
        :coverage_pct,
        :time_to_truth_ms,
        :id,
        :kind,
        :text,
        :meta,
        :from,
        :to,
        :edge,
        :attrs,
        :timeline
      ]

      Enum.each(fields, fn field ->
        error = Error.invalid(field, :test_reason)
        assert {:invalid, ^field, :test_reason} = error
      end)
    end

    test "handles various reason types" do
      reasons = [
        :range,
        :negative,
        :not_integer,
        :not_number,
        :not_map,
        :not_list,
        :not_atom,
        :not_binary,
        :empty,
        :missing,
        :unsupported,
        :self_loop,
        :dangling,
        :duplicate_ids,
        :invalid_node_type,
        :invalid_edge_type,
        :insufficient_events
      ]

      Enum.each(reasons, fn reason ->
        error = Error.invalid(:field, reason)
        assert {:invalid, :field, ^reason} = error
      end)
    end
  end

  # =============================================================================
  # Tests for upstream/2 - upstream error construction
  # =============================================================================

  describe "upstream/2" do
    test "creates upstream error with module and error tuple" do
      error = Error.upstream(MyModule, {:error, :not_found})
      assert error == {:upstream, MyModule, {:error, :not_found}}
    end

    test "creates upstream error with module and atom reason" do
      error = Error.upstream(SomeService, :timeout)
      assert error == {:upstream, SomeService, :timeout}
    end

    test "creates upstream error with module and string reason" do
      error = Error.upstream(ExternalAPI, "connection refused")
      assert error == {:upstream, ExternalAPI, "connection refused"}
    end

    test "handles various module types" do
      modules = [
        EpEvent.V1,
        IRNode.V1,
        IREdge.V1,
        IR.V1,
        Metrics.V1,
        Elixir.Kernel,
        :erlang
      ]

      Enum.each(modules, fn module ->
        error = Error.upstream(module, :some_error)
        assert {:upstream, ^module, :some_error} = error
      end)
    end

    test "preserves complex error structures" do
      complex_reason = %{
        code: 500,
        message: "Internal Server Error",
        details: [field: :query, issue: :malformed]
      }

      error = Error.upstream(HTTPService, complex_reason)
      assert {:upstream, HTTPService, ^complex_reason} = error
    end
  end

  # =============================================================================
  # Tests for format/1 - error formatting
  # =============================================================================

  describe "format/1 for :invalid errors" do
    test "formats invalid field error with atom reason" do
      error = {:invalid, :confidence, :range}
      result = Error.format(error)
      assert result == "Invalid field 'confidence': :range"
    end

    test "formats invalid field error with string reason" do
      error = {:invalid, :name, "cannot be blank"}
      result = Error.format(error)
      assert result == "Invalid field 'name': \"cannot be blank\""
    end

    test "formats invalid field error with complex reason" do
      error = {:invalid, :value, {:expected, :integer, :got, :string}}
      result = Error.format(error)
      assert result == "Invalid field 'value': {:expected, :integer, :got, :string}"
    end
  end

  describe "format/1 for simple error atoms" do
    test "formats :timeout error" do
      assert Error.format(:timeout) == "Operation timed out"
    end

    test "formats :unavailable error" do
      assert Error.format(:unavailable) == "Service unavailable"
    end

    test "formats :invariant_violation error" do
      assert Error.format(:invariant_violation) == "Invariant violation detected"
    end
  end

  describe "format/1 for :upstream errors" do
    test "formats upstream error with simple reason" do
      error = {:upstream, MyModule, :not_found}
      result = Error.format(error)
      # Module names include Elixir. prefix when formatted
      assert result =~ "Upstream error from"
      assert result =~ "MyModule"
      assert result =~ ":not_found"
    end

    test "formats upstream error with tuple reason" do
      error = {:upstream, SomeService, {:error, :connection_failed}}
      result = Error.format(error)
      assert result =~ "Upstream error from"
      assert result =~ "SomeService"
      assert result =~ ":connection_failed"
    end

    test "formats upstream error with string reason" do
      error = {:upstream, ExternalAPI, "request timeout"}
      result = Error.format(error)
      assert result =~ "Upstream error from"
      assert result =~ "ExternalAPI"
      assert result =~ "request timeout"
    end
  end

  # =============================================================================
  # Tests for error type taxonomy
  # =============================================================================

  describe "error type taxonomy" do
    test "all error types can be formatted" do
      errors = [
        {:invalid, :field, :reason},
        :timeout,
        :unavailable,
        :invariant_violation,
        {:upstream, SomeModule, :error}
      ]

      Enum.each(errors, fn error ->
        result = Error.format(error)
        assert is_binary(result), "Expected format/1 to return string for #{inspect(error)}"
        assert String.length(result) > 0, "Expected non-empty format for #{inspect(error)}"
      end)
    end

    test "error types are correctly typed" do
      # Test the type specification alignment
      invalid_error = Error.invalid(:field, :reason)
      assert match?({:invalid, _, _}, invalid_error)

      upstream_error = Error.upstream(Module, :reason)
      assert match?({:upstream, _, _}, upstream_error)
    end
  end

  # =============================================================================
  # Integration tests with actual usage patterns
  # =============================================================================

  describe "integration patterns" do
    test "error creation and formatting round-trip for validation errors" do
      error = Error.invalid(:confidence, :range)
      formatted = Error.format(error)

      assert formatted =~ "confidence"
      assert formatted =~ "range"
    end

    test "error creation and formatting round-trip for upstream errors" do
      error = Error.upstream(DatabaseService, {:error, :connection_pool_exhausted})
      formatted = Error.format(error)

      assert formatted =~ "DatabaseService"
      assert formatted =~ "connection_pool_exhausted"
    end

    test "errors can be used in with statements" do
      result =
        with {:ok, _value} <- {:error, Error.invalid(:input, :missing)},
             {:ok, _processed} <- {:error, :processing_failed} do
          :ok
        else
          # The error is returned wrapped in {:error, _} tuple
          {:error, {:invalid, :input, :missing}} -> :input_error
          _ -> :other_error
        end

      assert result == :input_error
    end

    test "errors can be matched in case statements" do
      error = Error.invalid(:timestamp, :negative)

      result =
        case {:error, error} do
          {:error, {:invalid, :timestamp, :negative}} -> :timestamp_negative
          {:error, {:invalid, :timestamp, _}} -> :timestamp_other
          {:error, _} -> :other_error
        end

      assert result == :timestamp_negative
    end
  end

  # =============================================================================
  # Property tests for robustness
  # =============================================================================

  describe "property tests" do
    test "invalid/2 always returns a tuple with :invalid tag" do
      test_cases = [
        {:field, :reason},
        {:name, "string reason"},
        {:value, {:complex, :reason}},
        {:data, %{map: "reason"}}
      ]

      Enum.each(test_cases, fn {field, reason} ->
        result = Error.invalid(field, reason)
        assert match?({:invalid, ^field, ^reason}, result)
      end)
    end

    test "upstream/2 always returns a tuple with :upstream tag" do
      test_cases = [
        {Module1, :reason},
        {Elixir.Some.Nested.Module, "string reason"},
        {:erlang, {:complex, :reason}}
      ]

      Enum.each(test_cases, fn {module, reason} ->
        result = Error.upstream(module, reason)
        assert match?({:upstream, ^module, ^reason}, result)
      end)
    end

    test "format/1 always returns a non-empty string" do
      errors = [
        {:invalid, :x, :y},
        :timeout,
        :unavailable,
        :invariant_violation,
        {:upstream, M, :e}
      ]

      Enum.each(errors, fn error ->
        result = Error.format(error)
        assert is_binary(result)
        assert byte_size(result) > 0
      end)
    end
  end
end

defmodule PrismaticCompliance.ErrorsTest do
  @moduledoc """
  Tests for the PrismaticCompliance.Errors module.
  """

  use ExUnit.Case, async: true

  alias PrismaticCompliance.Errors
  alias PrismaticCompliance.Errors.{
    ControlEvaluationError,
    IRContextError,
    InvalidTargetError,
    UnknownFrameworkError,
    ValidationError
  }

  describe "InvalidTargetError" do
    test "creates error with target and reason" do
      error = Errors.invalid_target("bad-target", "target format invalid")

      assert %InvalidTargetError{} = error
      assert error.target == "bad-target"
      assert error.reason == "target format invalid"
    end

    test "generates meaningful message" do
      error = Errors.invalid_target(nil, "cannot be nil")
      message = Exception.message(error)

      assert message =~ "Invalid target"
      assert message =~ "nil"
      assert message =~ "cannot be nil"
    end

    test "can be raised" do
      error = Errors.invalid_target("", "cannot be empty")

      assert_raise InvalidTargetError, fn ->
        raise error
      end
    end
  end

  describe "UnknownFrameworkError" do
    test "creates error with framework_id and available list" do
      error = Errors.unknown_framework(:invalid, [:nis2, :zkb])

      assert %UnknownFrameworkError{} = error
      assert error.framework_id == :invalid
      assert error.available_frameworks == [:nis2, :zkb]
    end

    test "generates message with available frameworks" do
      error = Errors.unknown_framework(:bad, [:nis2, :zkb, :gdpr])
      message = Exception.message(error)

      assert message =~ "Unknown framework"
      assert message =~ "bad"
      assert message =~ "nis2"
      assert message =~ "zkb"
      assert message =~ "gdpr"
    end

    test "handles empty available list" do
      error = Errors.unknown_framework(:test, [])
      message = Exception.message(error)

      assert message =~ "Unknown framework"
      assert message =~ "Available frameworks:"
    end
  end

  describe "IRContextError" do
    test "creates error with operation, target, and reason" do
      error = Errors.ir_context_error(:fetch, "inv-123", :not_found)

      assert %IRContextError{} = error
      assert error.operation == :fetch
      assert error.target == "inv-123"
      assert error.reason == :not_found
    end

    test "generates message with all details" do
      error = Errors.ir_context_error(:fetch, "inv-456", :timeout)
      message = Exception.message(error)

      assert message =~ "IR/PVM"
      assert message =~ "fetch"
      assert message =~ "inv-456"
      assert message =~ "timeout"
    end

    test "handles complex reason" do
      complex_reason = %{code: 500, message: "Internal error"}
      error = Errors.ir_context_error(:connect, "target", complex_reason)
      message = Exception.message(error)

      assert message =~ "connect"
      assert message =~ "500"
    end
  end

  describe "ControlEvaluationError" do
    test "creates error with control_id and reason" do
      error = Errors.control_evaluation_error("NIS2-SEC-001", :matcher_failed)

      assert %ControlEvaluationError{} = error
      assert error.control_id == "NIS2-SEC-001"
      assert error.reason == :matcher_failed
    end

    test "generates meaningful message" do
      error = Errors.control_evaluation_error("CTRL-123", :invalid_evidence)
      message = Exception.message(error)

      assert message =~ "Control evaluation failed"
      assert message =~ "CTRL-123"
      assert message =~ "invalid_evidence"
    end
  end

  describe "ValidationError" do
    test "creates error with field and reason" do
      error = Errors.validation_error(:framework_id, "must be an atom")

      assert %ValidationError{} = error
      assert error.field == :framework_id
      assert error.reason == "must be an atom"
    end

    test "optionally includes value" do
      error = Errors.validation_error(:confidence, "must be between 0 and 1", 1.5)

      assert error.value == 1.5
    end

    test "generates meaningful message" do
      error = Errors.validation_error(:target, "cannot be empty")
      message = Exception.message(error)

      assert message =~ "Validation failed"
      assert message =~ "target"
      assert message =~ "cannot be empty"
    end
  end

  describe "wrap_error/1" do
    test "wraps InvalidTargetError in error tuple" do
      error = Errors.invalid_target("bad", "reason")
      assert {:error, ^error} = Errors.wrap_error(error)
    end

    test "wraps UnknownFrameworkError in error tuple" do
      error = Errors.unknown_framework(:bad, [:nis2])
      assert {:error, ^error} = Errors.wrap_error(error)
    end

    test "wraps IRContextError in error tuple" do
      error = Errors.ir_context_error(:fetch, "target", :reason)
      assert {:error, ^error} = Errors.wrap_error(error)
    end

    test "wraps ControlEvaluationError in error tuple" do
      error = Errors.control_evaluation_error("ctrl", :reason)
      assert {:error, ^error} = Errors.wrap_error(error)
    end

    test "wraps ValidationError in error tuple" do
      error = Errors.validation_error(:field, "reason")
      assert {:error, ^error} = Errors.wrap_error(error)
    end

    test "passes through ok tuples" do
      assert {:ok, "value"} = Errors.wrap_error({:ok, "value"})
    end

    test "passes through error tuples" do
      assert {:error, :some_error} = Errors.wrap_error({:error, :some_error})
    end

    test "wraps plain values in ok tuple" do
      assert {:ok, "plain value"} = Errors.wrap_error("plain value")
    end
  end

  describe "to_string/1" do
    test "converts InvalidTargetError to string" do
      error = Errors.invalid_target("target", "reason")
      result = Errors.to_string(error)

      assert is_binary(result)
      assert result =~ "Invalid target"
    end

    test "converts UnknownFrameworkError to string" do
      error = Errors.unknown_framework(:bad, [:nis2])
      result = Errors.to_string(error)

      assert is_binary(result)
      assert result =~ "Unknown framework"
    end

    test "converts IRContextError to string" do
      error = Errors.ir_context_error(:fetch, "target", :reason)
      result = Errors.to_string(error)

      assert is_binary(result)
      assert result =~ "IR/PVM"
    end

    test "converts ControlEvaluationError to string" do
      error = Errors.control_evaluation_error("ctrl", :reason)
      result = Errors.to_string(error)

      assert is_binary(result)
      assert result =~ "Control evaluation"
    end

    test "converts ValidationError to string" do
      error = Errors.validation_error(:field, "reason")
      result = Errors.to_string(error)

      assert is_binary(result)
      assert result =~ "Validation"
    end

    test "converts error tuples to string" do
      result = Errors.to_string({:error, :some_reason})

      assert is_binary(result)
      assert result =~ "some_reason"
    end

    test "converts other values to string" do
      result = Errors.to_string(%{key: "value"})

      assert is_binary(result)
    end
  end

  describe "error pattern matching" do
    test "errors can be pattern matched in case statements" do
      error = Errors.invalid_target("bad", "reason")

      result = case error do
        %InvalidTargetError{target: t} -> {:invalid_target, t}
        %UnknownFrameworkError{} -> :unknown_framework
        _ -> :other
      end

      assert result == {:invalid_target, "bad"}
    end

    test "errors can be used in with clauses" do
      result = with {:ok, _} <- validate_something() do
        :success
      else
        {:error, %InvalidTargetError{}} -> :invalid_target
        {:error, %UnknownFrameworkError{}} -> :unknown_framework
        {:error, _} -> :other_error
      end

      assert result == :invalid_target
    end
  end

  # Helper function for testing
  defp validate_something do
    {:error, Errors.invalid_target("test", "test reason")}
  end
end

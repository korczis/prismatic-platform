defmodule PrismaticCompliance.Errors do
  @moduledoc """
  Error types and handling for PrismaticCompliance.

  Provides structured error types for compliance operations including
  validation errors, framework errors, and integration errors.

  ## Error Types

  - `InvalidTargetError` - Target is invalid or malformed
  - `UnknownFrameworkError` - Requested framework does not exist
  - `IRContextError` - IR/PVM connection or data retrieval failed
  - `ControlEvaluationError` - Control evaluation failed
  - `ValidationError` - Input validation failed

  ## Usage

      case PrismaticCompliance.evaluate_framework(target, :unknown) do
        {:error, %UnknownFrameworkError{framework_id: id}} ->
          Logger.error("Unknown framework: \#{id}")
        {:ok, result} ->
          process_result(result)
      end

  """

  defmodule InvalidTargetError do
    @moduledoc """
    Error raised when a target is invalid or malformed.
    """
    defexception [:message, :target, :reason]

    @impl true
    def message(%{target: target, reason: reason}) do
      "Invalid target '#{inspect(target)}': #{reason}"
    end
  end

  defmodule UnknownFrameworkError do
    @moduledoc """
    Error raised when a requested framework does not exist.
    """
    defexception [:message, :framework_id, :available_frameworks]

    @impl true
    def message(%{framework_id: id, available_frameworks: available}) do
      available_str = Enum.join(available, ", ")
      "Unknown framework '#{id}'. Available frameworks: #{available_str}"
    end
  end

  defmodule IRContextError do
    @moduledoc """
    Error raised when IR/PVM connection or data retrieval fails.
    """
    defexception [:message, :operation, :reason, :target]

    @impl true
    def message(%{operation: op, reason: reason, target: target}) do
      "IR/PVM #{op} failed for target '#{inspect(target)}': #{inspect(reason)}"
    end
  end

  defmodule ControlEvaluationError do
    @moduledoc """
    Error raised when control evaluation fails.
    """
    defexception [:message, :control_id, :reason]

    @impl true
    def message(%{control_id: id, reason: reason}) do
      "Control evaluation failed for '#{id}': #{inspect(reason)}"
    end
  end

  defmodule ValidationError do
    @moduledoc """
    Error raised when input validation fails.
    """
    defexception [:message, :field, :reason, :value]

    @impl true
    def message(%{field: field, reason: reason}) do
      "Validation failed for '#{field}': #{reason}"
    end
  end

  @doc """
  Creates an InvalidTargetError.

  ## Examples

      Errors.invalid_target("", "target cannot be empty")

  """
  @spec invalid_target(term(), String.t()) :: InvalidTargetError.t()
  @doc """
  Executes invalid target.

iex> ValidationError.invalid_target(arg_1, arg_1)
    result

iex> ValidationError.invalid_target(arg_2, arg_2)
    result

iex> ValidationError.invalid_target(arg_3, arg_3)
    result
  """
  def invalid_target(target, reason) do
    %InvalidTargetError{target: target, reason: reason}
  end

  @doc """
  Creates an UnknownFrameworkError.

  ## Examples

      Errors.unknown_framework(:invalid, [:nis2, :zkb])

  """
  @spec unknown_framework(atom(), [atom()]) :: UnknownFrameworkError.t()
  @doc """
  Executes unknown framework.

iex> ValidationError.unknown_framework("id_1", arg_1)
    result

iex> ValidationError.unknown_framework("id_2", arg_2)
    result

iex> ValidationError.unknown_framework("id_3", arg_3)
    result
  """
  def unknown_framework(framework_id, available_frameworks) do
    %UnknownFrameworkError{
      framework_id: framework_id,
      available_frameworks: available_frameworks
    }
  end

  @doc """
  Creates an IRContextError.

  ## Examples

      Errors.ir_context_error(:fetch, "inv-123", :not_found)

  """
  @spec ir_context_error(atom(), term(), term()) :: IRContextError.t()
  @doc """
  Executes ir context error.

iex> ValidationError.ir_context_error(arg_1, arg_1, arg_1)
    result

iex> ValidationError.ir_context_error(arg_2, arg_2, arg_2)
    result

iex> ValidationError.ir_context_error(arg_3, arg_3, arg_3)
    result
  """
  def ir_context_error(operation, target, reason) do
    %IRContextError{operation: operation, target: target, reason: reason}
  end

  @doc """
  Creates a ControlEvaluationError.

  ## Examples

      Errors.control_evaluation_error("NIS2-SEC-001-C1", :timeout)

  """
  @spec control_evaluation_error(String.t(), term()) :: ControlEvaluationError.t()
  @doc """
  Executes control evaluation error.

iex> ValidationError.control_evaluation_error("id_1", arg_1)
    result

iex> ValidationError.control_evaluation_error("id_2", arg_2)
    result

iex> ValidationError.control_evaluation_error("id_3", arg_3)
    result
  """
  def control_evaluation_error(control_id, reason) do
    %ControlEvaluationError{control_id: control_id, reason: reason}
  end

  @doc """
  Creates a ValidationError.

  ## Examples

      Errors.validation_error(:framework_id, "must be an atom", "invalid")

  """
  @spec validation_error(atom(), String.t(), term()) :: ValidationError.t()
  @doc """
  Executes validation error.

iex> ValidationError.validation_error(arg_1, arg_1, arg_1)
    result

iex> ValidationError.validation_error(arg_2, arg_2, arg_2)
    result

iex> ValidationError.validation_error(arg_3, arg_3, arg_3)
    result
  """
  def validation_error(field, reason, value \\ nil) do
    %ValidationError{field: field, reason: reason, value: value}
  end

  @doc """
  Wraps a result in an error tuple if it's an error struct.

  ## Examples

      Errors.wrap_error(%UnknownFrameworkError{...})
      {:error, %UnknownFrameworkError{...}}

      Errors.wrap_error({:ok, result})
      {:ok, result}

  """
  @spec wrap_error(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes wrap error.

iex> ValidationError.wrap_error(match_1)
    result

iex> ValidationError.wrap_error(match_2)
    result

iex> ValidationError.wrap_error(match_3)
    result
  """
  def wrap_error(%InvalidTargetError{} = error), do: {:error, error}
  def wrap_error(%UnknownFrameworkError{} = error), do: {:error, error}
  def wrap_error(%IRContextError{} = error), do: {:error, error}
  def wrap_error(%ControlEvaluationError{} = error), do: {:error, error}
  def wrap_error(%ValidationError{} = error), do: {:error, error}
  def wrap_error({:ok, _} = result), do: result
  def wrap_error({:error, _} = result), do: result
  def wrap_error(result), do: {:ok, result}

  @doc """
  Converts any error to a human-readable string.

  ## Examples

      Errors.to_string(%UnknownFrameworkError{framework_id: :bad})
      "Unknown framework 'bad'. Available frameworks: nis2, zkb"

  """
  @spec to_string(term()) :: String.t()
  @doc """
  Converts to string.

iex> ValidationError.to_string(match_1)
    converted_value

iex> ValidationError.to_string(match_2)
    converted_value

iex> ValidationError.to_string(match_3)
    converted_value
  """
  def to_string(%InvalidTargetError{} = e), do: InvalidTargetError.message(e)
  def to_string(%UnknownFrameworkError{} = e), do: UnknownFrameworkError.message(e)
  def to_string(%IRContextError{} = e), do: IRContextError.message(e)
  def to_string(%ControlEvaluationError{} = e), do: ControlEvaluationError.message(e)
  def to_string(%ValidationError{} = e), do: ValidationError.message(e)
  def to_string({:error, reason}), do: inspect(reason)
  def to_string(other), do: inspect(other)
end

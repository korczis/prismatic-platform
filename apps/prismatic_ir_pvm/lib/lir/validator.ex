defmodule LIR.Validator do
  @moduledoc """
  LIR Case validation.

  Validates LIR.Case structure by delegating to IR.Validator
  and adding LIR-specific checks.
  """

  alias LIR.Case

  @doc """
  Validates LIR Case structure.

  Returns `:ok` if valid, `{:error, reasons}` otherwise.
  """
  @spec validate(Case.t()) :: :ok | {:error, [String.t()]}
  @doc """
  Executes validate.

    iex> LIR.Validator.validate(match_1)
    result

    iex> LIR.Validator.validate(match_2)
    result

    iex> LIR.Validator.validate(match_3)
    result
  """
  def validate(%Case{} = lir_case) do
    # Convert to IR.Case and use existing validator
    ir_case = Case.to_ir_case(lir_case)

    case IR.Validator.validate(ir_case) do
      :ok -> validate_lir_specific(lir_case)
      error -> error
    end
  end

  # LIR-specific validation (for now, just ensures MIR traceability)
  defp validate_lir_specific(%Case{} = lir_case) do
    errors = []

    # Check for MIR metadata if compiled from MIR
    errors =
      if lir_case.mir_id && missing_required_metadata?(lir_case.metadata) do
        ["LIR case compiled from MIR must have complete metadata" | errors]
      else
        errors
      end

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  @spec missing_required_metadata?(Case.metadata()) :: boolean()
  defp missing_required_metadata?(metadata) do
    # Metadata is always present (per type spec), but may have nil fields
    is_nil(metadata.hir_id) && is_nil(metadata.strategy)
  end
end

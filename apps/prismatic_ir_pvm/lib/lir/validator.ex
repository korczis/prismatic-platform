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
      if lir_case.mir_id && is_nil(lir_case.metadata) do
        ["LIR case compiled from MIR must have metadata" | errors]
      else
        errors
      end

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end
end

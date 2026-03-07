defmodule PrismaticIsds.Types.Error do
  @moduledoc "Unified error type for ISDS operations."

  defstruct [:code, :message, :operation, :details]

  @type t :: %__MODULE__{
          code: String.t() | nil,
          message: String.t(),
          operation: String.t() | nil,
          details: term()
        }

  @spec from_status(String.t(), String.t(), String.t()) :: t()
  def from_status(code, message, operation) do
    %__MODULE__{code: code, message: message, operation: operation}
  end

  @spec from_reason(term(), String.t()) :: t()
  def from_reason(reason, operation) do
    %__MODULE__{message: inspect(reason), operation: operation, details: reason}
  end
end

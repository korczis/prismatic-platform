defmodule PrismaticIsds.Soap.Fault do
  @moduledoc "Represents a SOAP fault returned by the ISDS service."

  defstruct [:fault_code, :fault_string, :detail]

  @type t :: %__MODULE__{
          fault_code: String.t() | nil,
          fault_string: String.t() | nil,
          detail: String.t() | nil
        }
end

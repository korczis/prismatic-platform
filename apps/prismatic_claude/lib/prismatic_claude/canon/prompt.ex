defmodule PrismaticClaude.Canon.Prompt do
  @moduledoc false
  @enforce_keys [:system, :user, :vars]
  defstruct [:system, :user, :vars]

  @type t :: %__MODULE__{
          system: String.t(),
          user: String.t(),
          vars: %{
            optional(String.t()) => %{type: String.t(), required: boolean(), default: any()}
          }
        }
end

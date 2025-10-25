defmodule Prismatic.Prompts.Core.Types.Audit do
  @moduledoc """
  Audit trail for prompt operations.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_id: String.t(),
          action: :create | :update | :publish | :archive | :delete,
          author: String.t(),
          timestamp: DateTime.t(),
          details: map()
        }

  defstruct [
    :id,
    :prompt_id,
    :action,
    :author,
    :timestamp,
    details: %{}
  ]
end

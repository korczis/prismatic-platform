defmodule Prismatic.PromptLibrary.ExecutionRequest do
  @moduledoc """
  Canonical provider-neutral execution request (Phase 4 seam).

  Built from a rendered `Prismatic.PromptLibrary.Renderer.render/3` message list
  plus routing/generation parameters. This is the shared contract between the
  execution engine (`Prismatic.PromptLibrary.Execution.Executor`) and every
  provider adapter (`Prismatic.PromptLibrary.Providers.*`) — defined once here
  so both sides can be implemented independently against a stable interface.
  """

  @enforce_keys [:messages, :provider, :model]
  defstruct [
    :messages,
    :provider,
    :model,
    :temperature,
    :top_p,
    :max_output_tokens,
    :response_contract,
    :prompt_definition_id,
    :prompt_version_id,
    stop: [],
    timeout_ms: 30_000,
    metadata: %{}
  ]

  @type message :: %{role: :system | :developer | :user | :assistant, content: String.t()}

  @type t :: %__MODULE__{
          messages: [message()],
          provider: atom(),
          model: String.t(),
          temperature: float() | nil,
          top_p: float() | nil,
          max_output_tokens: pos_integer() | nil,
          stop: [String.t()],
          response_contract: map() | nil,
          timeout_ms: pos_integer(),
          prompt_definition_id: String.t() | nil,
          prompt_version_id: String.t() | nil,
          metadata: map()
        }
end

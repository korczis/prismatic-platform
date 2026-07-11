defmodule Prismatic.PromptLibrary.ProviderResponse do
  @moduledoc """
  Canonical provider-neutral response (Phase 4 seam).

  Every `Prismatic.PromptLibrary.Providers.Behaviour` implementation normalizes
  its raw provider payload into this struct. Defined once here so the execution
  engine and every provider adapter can be implemented independently.
  """

  @enforce_keys [:provider, :model, :raw_text, :finish_reason, :usage, :latency_ms]
  defstruct [
    :provider,
    :model,
    :raw_text,
    :finish_reason,
    :usage,
    :latency_ms,
    metadata: %{}
  ]

  @type finish_reason :: :stop | :length | :content_filter | :tool_use | :error | :unknown

  @type usage :: %{
          input_tokens: non_neg_integer() | nil,
          output_tokens: non_neg_integer() | nil,
          total_tokens: non_neg_integer() | nil
        }

  @type t :: %__MODULE__{
          provider: atom(),
          model: String.t(),
          raw_text: String.t(),
          finish_reason: finish_reason(),
          usage: usage(),
          latency_ms: non_neg_integer(),
          metadata: map()
        }
end

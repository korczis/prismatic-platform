defmodule PrismaticTrinityNexus.OSINTEngine.SourceStatus do
  @moduledoc """
  Status tracking for individual OSINT sources during an investigation.
  """

  @type status :: :pending | :active | :completed | :failed | :rate_limited

  @type t :: %__MODULE__{
    name: String.t(),
    category: String.t(),
    status: status(),
    results_count: non_neg_integer(),
    query_time_ms: non_neg_integer() | nil,
    last_query: DateTime.t() | nil,
    next_allowed: DateTime.t() | nil,
    error_message: String.t() | nil,
    metadata: map()
  }

  defstruct [
    :name,
    :category,
    :status,
    :results_count,
    :query_time_ms,
    :last_query,
    :next_allowed,
    :error_message,
    metadata: %{}
  ]
end

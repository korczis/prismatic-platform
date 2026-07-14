defmodule Prismatic.PromptLibrary.Execution.Result do
  @moduledoc """
  Normalized result of a single synchronous Prompt Library execution (Phase 4).

  Produced by `Prismatic.PromptLibrary.Execution.Executor.execute/3` on the
  success path. It captures enough provenance to reason about *what* was run,
  *which* provider/model answered, *how many* attempts it took, and *whether*
  the output satisfied the version's output contract — without depending on a
  persistence layer (durable storage / provenance tables are a later, non-parallel
  integration phase and are deliberately out of scope here).

  ## Fields

  - `:execution_id` — unique id generated per call (`Ecto.UUID.generate/0`)
  - `:prompt_definition_id` / `:prompt_version_id` — carried through from the request
  - `:prompt_content_hash` — deterministic `"sha256:<hex>"` digest of the rendered
    messages, giving content-level provenance without a persistence layer
  - `:provider` / `:model` — as reported by the winning `ProviderResponse`
  - `:output` — validated output (decoded term for JSON contracts, the raw string
    otherwise); equals `raw_text` when there is no contract
  - `:raw_text` — the raw provider text
  - `:output_valid?` — whether the output satisfied the contract (always `true` on
    the success path; a failed contract is returned as an error, not a Result)
  - `:usage` — `%{input_tokens:, output_tokens:, total_tokens:}` from the provider
  - `:latency_ms` — total provider wall-clock across all attempts (excludes backoff)
  - `:attempts` — ordered list of attempt maps (see `t:attempt/0`), one per provider
    call including retries
  - `:validation` — the raw `{:ok, _}` result from `OutputContract.validate/2`, or
    `nil` when the request carried no contract
  - `:inserted_at` — `DateTime` the result was built
  """

  @type usage :: %{
          input_tokens: non_neg_integer() | nil,
          output_tokens: non_neg_integer() | nil,
          total_tokens: non_neg_integer() | nil
        }

  @type attempt :: %{
          attempt: pos_integer(),
          provider: atom(),
          model: String.t(),
          outcome: :ok | :error,
          error_code: atom() | nil,
          duration_ms: non_neg_integer()
        }

  @type t :: %__MODULE__{
          execution_id: String.t(),
          prompt_definition_id: String.t() | nil,
          prompt_version_id: String.t() | nil,
          prompt_content_hash: String.t() | nil,
          provider: atom(),
          model: String.t(),
          output: term(),
          raw_text: String.t(),
          output_valid?: boolean(),
          usage: usage() | nil,
          latency_ms: non_neg_integer(),
          attempts: [attempt()],
          validation: {:ok, term()} | {:error, term()} | nil,
          inserted_at: DateTime.t()
        }

  @enforce_keys [:execution_id, :provider, :model, :raw_text, :attempts, :inserted_at]
  defstruct [
    :execution_id,
    :prompt_definition_id,
    :prompt_version_id,
    :prompt_content_hash,
    :provider,
    :model,
    :output,
    :raw_text,
    :usage,
    :latency_ms,
    :validation,
    :inserted_at,
    output_valid?: false,
    attempts: []
  ]
end

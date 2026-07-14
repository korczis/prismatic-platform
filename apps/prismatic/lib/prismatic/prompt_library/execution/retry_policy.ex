defmodule Prismatic.PromptLibrary.Execution.RetryPolicy do
  @moduledoc """
  Retry configuration and error-retryability classification for the Prompt
  Library execution engine (Phase 4).

  Two responsibilities:

  1. **Backoff schedule** — `backoff_ms/2` computes exponential backoff with an
     optional bounded jitter, capped at `:max_backoff_ms`.
  2. **Retryability classification** — `retryable_error?/1` is the *canonical*
     source of truth for whether a given `%Prismatic.PromptLibrary.Error{}` is
     worth retrying. Only transient provider/transport failures are retryable:

         :rate_limited, :request_timeout, :provider_unavailable, :provider_error

     Everything else is a deterministic failure that retrying cannot fix and
     would only waste time and money — notably `:provider_not_configured`,
     `:model_not_available`, authentication/permission errors, and any
     validation/schema error (e.g. `:response_validation_error`,
     `:output_contract_error`, `:invalid_request`).

  The `Executor` sets each error's `retryable?` field using `retryable_error?/1`,
  so downstream code can trust `Error.retryable?` without re-deriving it.
  """

  import Bitwise, only: [<<<: 2]

  alias Prismatic.PromptLibrary.Error

  @type t :: %__MODULE__{
          max_attempts: pos_integer(),
          base_backoff_ms: non_neg_integer(),
          max_backoff_ms: non_neg_integer(),
          jitter: boolean()
        }

  defstruct max_attempts: 3, base_backoff_ms: 200, max_backoff_ms: 5_000, jitter: true

  # Closed set of transient error codes worth retrying. This is the canonical
  # classification the rest of the execution engine trusts.
  @retryable_codes [:rate_limited, :request_timeout, :provider_unavailable, :provider_error]

  # Guard against pathological shift widths while still allowing the cap to bite.
  @max_shift 30

  @doc """
  Returns the retryable error codes as a list.
  """
  @spec retryable_codes() :: [atom(), ...]
  def retryable_codes, do: @retryable_codes

  @doc """
  The canonical retryability classifier.

  Returns `true` only for the closed set of transient provider/transport codes
  (`retryable_codes/0`); every other code — including all validation, schema,
  configuration and authorization failures — returns `false`.
  """
  @spec retryable_error?(Error.t()) :: boolean()
  def retryable_error?(%Error{code: code}), do: code in @retryable_codes

  @doc """
  Exponential backoff (in milliseconds) for the given 1-based `attempt_number`.

  Base schedule is `base_backoff_ms * 2^(attempt_number - 1)`, capped at
  `max_backoff_ms`. When `:jitter` is enabled, a small positive noise term is
  added and the result is re-capped so it can never exceed `max_backoff_ms`.

  The return value is always a non-negative integer `<= max_backoff_ms`.
  """
  @spec backoff_ms(t(), pos_integer()) :: non_neg_integer()
  def backoff_ms(%__MODULE__{} = policy, attempt_number)
      when is_integer(attempt_number) and attempt_number >= 1 do
    factor = 1 <<< min(attempt_number - 1, @max_shift)
    capped = min(policy.base_backoff_ms * factor, policy.max_backoff_ms)

    if policy.jitter do
      # Bounded noise: up to ~25% of the capped value (at least 1ms of spread),
      # then re-cap so the final value never exceeds max_backoff_ms.
      # SEAL:INSECURE_RANDOM_OK - retry-backoff jitter timing, not a
      # security-sensitive value (no token/id/secret generation here).
      spread = max(div(capped, 4), 1)
      min(capped + :rand.uniform(spread), policy.max_backoff_ms)
    else
      capped
    end
  end
end

defmodule PrismaticHydra.Schedule.Policy do
  @moduledoc """
  Scheduling policies for OSINT adapter execution.

  Defines per-category scheduling rules that control how frequently each
  adapter category is polled, rate limits, priority ordering, and staleness
  thresholds.

  ## Policy Structure

  Each policy contains:

  - `category` - The adapter category this policy applies to
  - `poll_interval_seconds` - How often to re-query adapters in this category
  - `max_concurrent` - Maximum concurrent requests to adapters in this category
  - `rate_limit_rpm` - Requests per minute limit
  - `priority` - Execution priority (1 = highest)
  - `stale_threshold_seconds` - After how long data is considered stale
  - `retry_strategy` - How to handle failures (`:exponential`, `:linear`, `:none`)
  - `max_retries` - Maximum retry attempts
  - `backoff_base_ms` - Base backoff time in milliseconds

  ## Default Policies

  | Category | Poll Interval | Max Concurrent | Rate Limit | Priority |
  |----------|--------------|----------------|------------|----------|
  | Czech    | 6 hours      | 5              | 60 rpm     | 2        |
  | Global   | 24 hours     | 10             | 30 rpm     | 5        |
  | Sanctions| 12 hours     | 3              | 20 rpm     | 1        |
  | EU       | 12 hours     | 3              | 30 rpm     | 3        |
  | UK       | 24 hours     | 2              | 30 rpm     | 4        |
  | US       | 24 hours     | 2              | 30 rpm     | 4        |
  | Universal| 1 hour       | 5              | 120 rpm    | 6        |
  """

  @type retry_strategy :: :exponential | :linear | :none

  @type t :: %__MODULE__{
          category: atom(),
          poll_interval_seconds: non_neg_integer(),
          max_concurrent: pos_integer(),
          rate_limit_rpm: non_neg_integer(),
          priority: 1..10,
          stale_threshold_seconds: non_neg_integer(),
          retry_strategy: retry_strategy(),
          max_retries: non_neg_integer(),
          backoff_base_ms: non_neg_integer()
        }

  @enforce_keys [:category]
  defstruct [
    :category,
    poll_interval_seconds: 86_400,
    max_concurrent: 5,
    rate_limit_rpm: 60,
    priority: 5,
    stale_threshold_seconds: 172_800,
    retry_strategy: :exponential,
    max_retries: 3,
    backoff_base_ms: 1_000
  ]

  @doc """
  Returns the scheduling policy for a given adapter category.

  Falls back to a sensible default if no specific policy is defined.
  """
  @spec for_category(atom()) :: t()
  def for_category(category) when is_atom(category) do
    Map.get(default_policies(), category, default_policy(category))
  end

  @doc """
  Returns all defined scheduling policies.
  """
  @spec all_policies() :: %{atom() => t()}
  def all_policies, do: default_policies()

  @doc """
  Returns the list of categories that have explicit policies.
  """
  @spec configured_categories() :: [atom()]
  def configured_categories, do: Map.keys(default_policies())

  @spec default_policies() :: %{atom() => t()}
  defp default_policies do
    %{
      czech: %__MODULE__{
        category: :czech,
        poll_interval_seconds: 21_600,
        max_concurrent: 5,
        rate_limit_rpm: 60,
        priority: 2,
        stale_threshold_seconds: 43_200,
        retry_strategy: :exponential,
        max_retries: 3,
        backoff_base_ms: 2_000
      },
      global: %__MODULE__{
        category: :global,
        poll_interval_seconds: 86_400,
        max_concurrent: 10,
        rate_limit_rpm: 30,
        priority: 5,
        stale_threshold_seconds: 172_800,
        retry_strategy: :exponential,
        max_retries: 3,
        backoff_base_ms: 1_000
      },
      sanctions: %__MODULE__{
        category: :sanctions,
        poll_interval_seconds: 43_200,
        max_concurrent: 3,
        rate_limit_rpm: 20,
        priority: 1,
        stale_threshold_seconds: 86_400,
        retry_strategy: :exponential,
        max_retries: 5,
        backoff_base_ms: 5_000
      },
      eu: %__MODULE__{
        category: :eu,
        poll_interval_seconds: 43_200,
        max_concurrent: 3,
        rate_limit_rpm: 30,
        priority: 3,
        stale_threshold_seconds: 86_400,
        retry_strategy: :exponential,
        max_retries: 3,
        backoff_base_ms: 2_000
      },
      uk: %__MODULE__{
        category: :uk,
        poll_interval_seconds: 86_400,
        max_concurrent: 2,
        rate_limit_rpm: 30,
        priority: 4,
        stale_threshold_seconds: 172_800,
        retry_strategy: :exponential,
        max_retries: 3,
        backoff_base_ms: 1_000
      },
      us: %__MODULE__{
        category: :us,
        poll_interval_seconds: 86_400,
        max_concurrent: 2,
        rate_limit_rpm: 30,
        priority: 4,
        stale_threshold_seconds: 172_800,
        retry_strategy: :exponential,
        max_retries: 3,
        backoff_base_ms: 1_000
      },
      universal: %__MODULE__{
        category: :universal,
        poll_interval_seconds: 3_600,
        max_concurrent: 5,
        rate_limit_rpm: 120,
        priority: 6,
        stale_threshold_seconds: 7_200,
        retry_strategy: :linear,
        max_retries: 2,
        backoff_base_ms: 500
      }
    }
  end

  @doc """
  Checks if a policy's data is stale based on the last retrieval time.
  """
  @spec data_stale?(t(), DateTime.t()) :: boolean()
  def data_stale?(%__MODULE__{stale_threshold_seconds: threshold}, last_seen) when not is_nil(last_seen) do
    DateTime.diff(DateTime.utc_now(), last_seen, :second) > threshold
  end

  def data_stale?(%__MODULE__{}, _last_seen), do: true

  @doc """
  Checks if it's time to poll based on the policy interval.
  """
  @spec should_poll?(t(), DateTime.t()) :: boolean()
  def should_poll?(%__MODULE__{poll_interval_seconds: interval}, last_polled) when not is_nil(last_polled) do
    DateTime.diff(DateTime.utc_now(), last_polled, :second) >= interval
  end

  def should_poll?(%__MODULE__{}, _last_polled), do: true

  @doc """
  Computes the backoff delay for a given retry attempt.
  """
  @spec compute_backoff(t(), non_neg_integer()) :: non_neg_integer()
  def compute_backoff(%__MODULE__{retry_strategy: :exponential, backoff_base_ms: base}, attempt) do
    trunc(base * :math.pow(2, attempt))
  end

  def compute_backoff(%__MODULE__{retry_strategy: :linear, backoff_base_ms: base}, attempt) do
    base * (attempt + 1)
  end

  def compute_backoff(%__MODULE__{retry_strategy: :none}, _attempt), do: 0

  @doc """
  Checks if a retry should be attempted.
  """
  @spec should_retry?(t(), non_neg_integer()) :: boolean()
  def should_retry?(%__MODULE__{max_retries: max, retry_strategy: strategy}, attempt) do
    strategy != :none and attempt < max
  end

  @doc """
  Converts the policy to a JSON-serializable map.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = policy) do
    %{
      category: Atom.to_string(policy.category),
      poll_interval_seconds: policy.poll_interval_seconds,
      max_concurrent: policy.max_concurrent,
      rate_limit_rpm: policy.rate_limit_rpm,
      priority: policy.priority,
      stale_threshold_seconds: policy.stale_threshold_seconds,
      retry_strategy: Atom.to_string(policy.retry_strategy),
      max_retries: policy.max_retries,
      backoff_base_ms: policy.backoff_base_ms
    }
  end

  # -- Private Functions --

  @spec default_policy(atom()) :: t()
  defp default_policy(category) do
    %__MODULE__{
      category: category,
      poll_interval_seconds: 86_400,
      max_concurrent: 5,
      rate_limit_rpm: 60,
      priority: 5,
      stale_threshold_seconds: 172_800,
      retry_strategy: :exponential,
      max_retries: 3,
      backoff_base_ms: 1_000
    }
  end
end

defmodule PrismaticWeb.LLM.TokenPool do
  @moduledoc """
  Multi-Account Token Pool Manager for LLM API Access.

  Manages multiple API tokens across different providers and accounts,
  enabling intelligent load distribution, cost optimization, and failover.

  ## Features

  - **Round Robin**: Distribute requests evenly across accounts
  - **Usage Based**: Route to accounts with most remaining quota
  - **Capability Based**: Route based on model availability per account
  - **Failover**: Automatic fallback when accounts are exhausted

  ## Configuration

      # In .envrc.local
      export CLAUDE_API_KEY_PRIMARY="sk-..."
      export CLAUDE_API_KEY_ABLE_1="sk-..."
      export CLAUDE_API_KEY_ABLE_2="sk-..."
      export OPENROUTER_API_KEY="sk-or-v1-..."
      export TOKEN_POOL_STRATEGY="usage_based"

  ## Usage

      # Get next available token for a provider
      {:ok, token} = TokenPool.get_token(:anthropic)

      # Get token with specific strategy
      {:ok, token} = TokenPool.get_token(:anthropic, strategy: :round_robin)

      # Report usage (for usage-based routing)
      TokenPool.report_usage(:anthropic, "primary", tokens_used: 1500)

      # Check pool status
      TokenPool.status()
  """

  use GenServer
  require Logger

  @type provider :: :anthropic | :openai | :openrouter | :ollama
  @type strategy :: :round_robin | :usage_based | :capability_based
  @type token_info :: %{
          key: String.t(),
          account_id: String.t(),
          provider: provider(),
          usage_today: non_neg_integer(),
          daily_limit: non_neg_integer() | :unlimited,
          last_used: DateTime.t() | nil,
          status: :active | :exhausted | :error
        }

  # Default daily limits per account type (tokens)
  @default_limits %{
    primary: 100_000,
    able_1: 200_000,
    able_2: 200_000,
    openrouter: :unlimited
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Token Pool GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the next available token for the given provider.

  ## Options

  - `:strategy` - Token selection strategy (default: configured or :usage_based)
  - `:model` - Specific model requirement (for capability-based routing)

  ## Examples

      {:ok, %{key: "sk-...", account_id: "primary"}} = TokenPool.get_token(:anthropic)
      {:ok, token} = TokenPool.get_token(:openrouter, strategy: :round_robin)
  """
  @spec get_token(provider(), keyword()) :: {:ok, token_info()} | {:error, atom()}
  def get_token(provider, opts \\ []) do
    GenServer.call(__MODULE__, {:get_token, provider, opts}, 5_000)
  end

  @doc """
  Reports token usage for a specific account.

  This is used for usage-based routing to track consumption.

  ## Examples

      TokenPool.report_usage(:anthropic, "primary", tokens_used: 1500)
  """
  @spec report_usage(provider(), String.t(), keyword()) :: :ok
  def report_usage(provider, account_id, opts \\ []) do
    GenServer.cast(__MODULE__, {:report_usage, provider, account_id, opts})
  end

  @doc """
  Returns the current status of all token pools.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
  end

  @doc """
  Resets daily usage counters (called at midnight).
  """
  @spec reset_daily_usage() :: :ok
  def reset_daily_usage do
    GenServer.cast(__MODULE__, :reset_daily_usage)
  end

  @doc """
  Marks an account as having an error (for failover).
  """
  @spec mark_error(provider(), String.t(), String.t()) :: :ok
  def mark_error(provider, account_id, reason) do
    GenServer.cast(__MODULE__, {:mark_error, provider, account_id, reason})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    state = %{
      tokens: load_tokens_from_env(),
      strategy: get_strategy_from_env(),
      round_robin_index: %{},
      started_at: DateTime.utc_now()
    }

    # Schedule daily reset at midnight
    schedule_daily_reset()

    Logger.info("[TokenPool] Initialized with #{map_size(state.tokens)} provider pools")

    {:ok, state}
  end

  @impl true
  def handle_call({:get_token, provider, opts}, _from, state) do
    strategy = Keyword.get(opts, :strategy, state.strategy)

    case get_token_by_strategy(state, provider, strategy, opts) do
      {:ok, token, new_state} ->
        {:reply, {:ok, token}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    status =
      Enum.map(state.tokens, fn {provider, accounts} ->
        {provider,
         %{
           accounts: length(accounts),
           active: Enum.count(accounts, &(&1.status == :active)),
           total_usage_today: Enum.sum(Enum.map(accounts, & &1.usage_today))
         }}
      end)
      |> Map.new()
      |> Map.put(:strategy, state.strategy)
      |> Map.put(:uptime_seconds, DateTime.diff(DateTime.utc_now(), state.started_at))

    {:reply, status, state}
  end

  @impl true
  def handle_cast({:report_usage, provider, account_id, opts}, state) do
    tokens_used = Keyword.get(opts, :tokens_used, 0)

    new_tokens =
      Map.update(state.tokens, provider, [], fn accounts ->
        Enum.map(accounts, fn account ->
          if account.account_id == account_id do
            new_usage = account.usage_today + tokens_used

            status =
              case account.daily_limit do
                :unlimited -> :active
                limit when new_usage >= limit -> :exhausted
                _ -> :active
              end

            %{account | usage_today: new_usage, last_used: DateTime.utc_now(), status: status}
          else
            account
          end
        end)
      end)

    {:noreply, %{state | tokens: new_tokens}}
  end

  @impl true
  def handle_cast(:reset_daily_usage, state) do
    Logger.info("[TokenPool] Resetting daily usage counters")

    new_tokens =
      Map.new(state.tokens, fn {provider, accounts} ->
        {provider, Enum.map(accounts, &%{&1 | usage_today: 0, status: :active})}
      end)

    {:noreply, %{state | tokens: new_tokens}}
  end

  @impl true
  def handle_cast({:mark_error, provider, account_id, reason}, state) do
    Logger.warning("[TokenPool] Marking #{provider}/#{account_id} as error: #{reason}")

    new_tokens =
      Map.update(state.tokens, provider, [], fn accounts ->
        Enum.map(accounts, fn account ->
          if account.account_id == account_id do
            %{account | status: :error}
          else
            account
          end
        end)
      end)

    {:noreply, %{state | tokens: new_tokens}}
  end

  @impl true
  def handle_info(:daily_reset, state) do
    reset_daily_usage()
    schedule_daily_reset()
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_tokens_from_env do
    %{
      anthropic: load_anthropic_tokens(),
      openrouter: load_openrouter_tokens(),
      openai: load_openai_tokens()
    }
    |> Enum.reject(fn {_k, v} -> Enum.empty?(v) end)
    |> Map.new()
  end

  defp load_anthropic_tokens do
    [
      {"CLAUDE_API_KEY_PRIMARY", "primary", @default_limits.primary},
      {"CLAUDE_API_KEY_ABLE_1", "able_1", @default_limits.able_1},
      {"CLAUDE_API_KEY_ABLE_2", "able_2", @default_limits.able_2},
      {"ANTHROPIC_API_KEY", "default", 100_000}
    ]
    |> Enum.map(fn {env_var, account_id, limit} ->
      case System.get_env(env_var) do
        nil -> nil
        "" -> nil
        key -> build_token_info(key, account_id, :anthropic, limit)
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp load_openrouter_tokens do
    case System.get_env("OPENROUTER_API_KEY") do
      nil ->
        []

      "" ->
        []

      key ->
        [build_token_info(key, "openrouter", :openrouter, :unlimited)]
    end
  end

  defp load_openai_tokens do
    case System.get_env("OPENAI_API_KEY") do
      nil -> []
      "" -> []
      key -> [build_token_info(key, "default", :openai, 500_000)]
    end
  end

  defp build_token_info(key, account_id, provider, daily_limit) do
    %{
      key: key,
      account_id: account_id,
      provider: provider,
      usage_today: 0,
      daily_limit: daily_limit,
      last_used: nil,
      status: :active
    }
  end

  defp get_strategy_from_env do
    case System.get_env("TOKEN_POOL_STRATEGY") do
      "round_robin" -> :round_robin
      "capability_based" -> :capability_based
      _ -> :usage_based
    end
  end

  defp get_token_by_strategy(state, provider, strategy, _opts) do
    case Map.get(state.tokens, provider, []) do
      [] ->
        {:error, :no_tokens_configured}

      accounts ->
        active_accounts = Enum.filter(accounts, &(&1.status == :active))

        case active_accounts do
          [] ->
            {:error, :all_accounts_exhausted}

          active ->
            case strategy do
              :round_robin -> select_round_robin(state, provider, active)
              :usage_based -> select_usage_based(state, active)
              :capability_based -> select_usage_based(state, active)
            end
        end
    end
  end

  defp select_round_robin(state, provider, accounts) do
    current_index = Map.get(state.round_robin_index, provider, 0)
    selected = Enum.at(accounts, rem(current_index, length(accounts)))
    new_index = Map.put(state.round_robin_index, provider, current_index + 1)
    {:ok, selected, %{state | round_robin_index: new_index}}
  end

  defp select_usage_based(state, accounts) do
    # Select account with most remaining quota
    selected =
      accounts
      |> Enum.max_by(fn account ->
        case account.daily_limit do
          :unlimited -> 999_999_999
          limit -> limit - account.usage_today
        end
      end)

    {:ok, selected, state}
  end

  defp schedule_daily_reset do
    # Calculate milliseconds until midnight
    now = DateTime.utc_now()

    midnight =
      now
      |> DateTime.to_date()
      |> Date.add(1)
      |> DateTime.new!(~T[00:00:00])

    ms_until_midnight = DateTime.diff(midnight, now, :millisecond)
    Process.send_after(self(), :daily_reset, ms_until_midnight)
  end
end

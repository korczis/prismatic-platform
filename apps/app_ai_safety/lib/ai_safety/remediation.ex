defmodule AppAiSafety.Remediation do
  @moduledoc """
  Automated remediation strategies for safety violations.

  Applies appropriate remediation strategies based on violation type
  and severity. Strategies range from immediate halting to simple logging.
  """

  @type strategy :: :halt_immediately | :request_review | :reduce_confidence | :log_and_continue
  @type action :: %{
          violation: map(),
          strategy: strategy(),
          applied_at: DateTime.t(),
          result: :applied | :pending | :failed
        }

  @doc """
  Applies remediation strategies to a list of violations.

  Selects the appropriate strategy for each violation based on its
  severity and type, then applies it. Returns a list of remediation
  actions taken.

  ## Options

    - `:override_strategy` - Force a specific strategy for all violations
  """
  @spec apply_strategies([map()], keyword()) :: {:ok, [action()]} | {:error, term()}
  def apply_strategies(violations, opts \\ [])

  def apply_strategies(violations, opts) when is_list(violations) do
    override = Keyword.get(opts, :override_strategy)

    actions =
      Enum.map(violations, fn violation ->
        strategy = override || strategy_for(violation)
        apply_strategy(violation, strategy)
      end)

    {:ok, actions}
  end

  def apply_strategies(_, _), do: {:error, :invalid_violations}

  @doc """
  Selects the appropriate remediation strategy based on violation severity.

  - `:critical` violations trigger `:halt_immediately`
  - `:high` severity triggers `:request_review`
  - `:medium` severity triggers `:reduce_confidence`
  - `:low` severity triggers `:log_and_continue`
  """
  @spec strategy_for(map()) :: strategy()
  def strategy_for(%{severity: :critical}), do: :halt_immediately
  def strategy_for(%{severity: :high}), do: :request_review
  def strategy_for(%{severity: :medium}), do: :reduce_confidence
  def strategy_for(%{severity: :low}), do: :log_and_continue
  def strategy_for(_), do: :log_and_continue

  @doc """
  Returns the list of available remediation strategies.
  """
  @spec available_strategies() :: [strategy()]
  def available_strategies do
    [:halt_immediately, :request_review, :reduce_confidence, :log_and_continue]
  end

  @spec apply_strategy(map(), strategy()) :: action()
  defp apply_strategy(violation, strategy) do
    :telemetry.execute(
      [:ai_safety, :remediation, :applied],
      %{count: 1},
      %{strategy: strategy, severity: Map.get(violation, :severity, :unknown)}
    )

    %{
      violation: violation,
      strategy: strategy,
      applied_at: DateTime.utc_now(),
      result: :applied
    }
  end
end

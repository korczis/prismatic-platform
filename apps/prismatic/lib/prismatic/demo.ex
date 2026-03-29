defmodule Prismatic.Demo do
  @moduledoc """
  Demo mode runtime guard for public exposure safety.

  When demo mode is enabled via `PRISMATIC_DEMO_MODE=true`, all dangerous
  operations are replaced with safe simulations. This is the master switch
  for public exposure of the Prismatic platform.

  ## Architecture

  - `enabled?/0` - Check if demo mode is active
  - `guard/2` - Execute real or demo function based on mode
  - `block_in_demo!/1` - Raise if operation attempted in demo mode

  ## Configuration

      config :prismatic, :demo_mode,
        enabled: true

  Or via environment variable:

      PRISMATIC_DEMO_MODE=true
  """

  require Logger

  defmodule BlockedOperationError do
    @moduledoc """
    Raised when a dangerous operation is attempted in demo mode.
    """
    defexception [:message]
  end

  @doc """
  Check if demo mode is currently active.

  ## Examples

      iex> Prismatic.Demo.enabled?()
      false
  """
  @spec enabled?() :: boolean()
  def enabled? do
    config = Application.get_env(:prismatic, :demo_mode, %{})

    case config do
      %{enabled: true} -> true
      [enabled: true] -> true
      _ -> false
    end
  end

  @doc """
  Execute `real_fn` in production or `demo_fn` in demo mode.

  ## Examples

      Prismatic.Demo.guard(
        fn -> RealOsintAdapter.search(query) end,
        fn -> Prismatic.Demo.SimulationEngine.simulate(:osint_email, query) end
      )
  """
  @spec guard((-> any()), (-> any())) :: any()
  def guard(real_fn, demo_fn) do
    if enabled?() do
      Logger.debug("Demo mode: executing simulation instead of real operation")

      :telemetry.execute(
        [:prismatic, :demo, :guard],
        %{count: 1},
        %{mode: :demo}
      )

      demo_fn.()
    else
      real_fn.()
    end
  end

  @doc """
  Raise `BlockedOperationError` if called in demo mode.

  Use this for operations that have no safe simulation alternative
  and must be completely blocked.

  ## Examples

      Prismatic.Demo.block_in_demo!("database_write")
      # In demo mode: raises BlockedOperationError
      # In production: returns :ok
  """
  @spec block_in_demo!(String.t()) :: :ok
  def block_in_demo!(operation) do
    if enabled?() do
      Logger.warning("Demo mode: blocked operation",
        operation: operation
      )

      :telemetry.execute(
        [:prismatic, :demo, :blocked],
        %{count: 1},
        %{operation: operation}
      )

      raise BlockedOperationError,
        message: "Operation '#{operation}' is blocked in demo mode"
    end

    :ok
  end

  @doc """
  Returns the demo mode configuration.

  ## Examples

      iex> Prismatic.Demo.config()
      %{enabled: false}
  """
  @spec config() :: map()
  def config do
    raw = Application.get_env(:prismatic, :demo_mode, %{})

    result =
      case raw do
        map when is_map(map) -> map
        list when is_list(list) -> Map.new(list)
        _ -> %{}
      end

    Map.put_new(result, :enabled, false)
  end
end

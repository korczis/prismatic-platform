defmodule Prismatic.OSINT.RateLimiter do
  @moduledoc """
  Token-bucket rate limiting for OSINT source calls made from the `prismatic` app.

  This module is a facade. The limiter itself is
  `PrismaticOsintCore.Infrastructure.RateLimiter`: one GenServer that owns the
  named ETS table `:osint_rate_limits` and refills it. That process runs under
  `Prismatic.Supervisors.OSINTSupervisor`, because `prismatic_osint_core` does
  not start its own children in dev and test (`:auto_start` is false there).

  Until GitLab #2102 this module was a copy of the core limiter with its own
  GenServer and its own `init/1`, and both created `:osint_rate_limits`. Whichever
  started second either crashed (this module, bare `:ets.new/2`) or silently
  adopted the other's table and reset every bucket (the core module). The
  dependency direction (`prismatic` depends on `prismatic_osint_core`) means only
  `prismatic` can delegate, so it does; there is exactly one process and one table.

  ## Usage

      case Prismatic.OSINT.RateLimiter.check_rate_limit("czech_ares") do
        :ok -> make_api_call()
        {:error, :rate_limited} -> {:error, :rate_limited}
      end

      Prismatic.OSINT.RateLimiter.wait_for_rate_limit("czech_ares", timeout: 5_000)

  Every function raises `ArgumentError` from `:ets.lookup/2` when the core
  limiter is not running, exactly as the core module does.
  """

  alias PrismaticOsintCore.Infrastructure.RateLimiter, as: CoreRateLimiter

  @doc """
  Spends one token for `source_name`, or returns `{:error, :rate_limited}`.

  See `PrismaticOsintCore.Infrastructure.RateLimiter.check_rate_limit/1`.
  """
  @spec check_rate_limit(String.t()) :: :ok | {:error, :rate_limited}
  defdelegate check_rate_limit(source_name), to: CoreRateLimiter

  @doc """
  Polls until a token for `source_name` is available or `:timeout` ms pass.

  See `PrismaticOsintCore.Infrastructure.RateLimiter.wait_for_rate_limit/2`.
  """
  @spec wait_for_rate_limit(String.t(), keyword()) :: :ok | {:error, :timeout}
  defdelegate wait_for_rate_limit(source_name, opts \\ []), to: CoreRateLimiter

  @doc """
  Returns the bucket of `source_name`, or `nil` when it has none yet.

  See `PrismaticOsintCore.Infrastructure.RateLimiter.get_status/1`.
  """
  @spec get_status(String.t()) :: map() | nil
  defdelegate get_status(source_name), to: CoreRateLimiter

  @doc """
  Refills the bucket of `source_name` to its maximum.

  See `PrismaticOsintCore.Infrastructure.RateLimiter.reset/1`.
  """
  @spec reset(String.t()) :: :ok
  defdelegate reset(source_name), to: CoreRateLimiter

  @doc """
  Lists every bucket in the table.

  See `PrismaticOsintCore.Infrastructure.RateLimiter.list_all/0`.
  """
  @spec list_all() :: [map()]
  defdelegate list_all(), to: CoreRateLimiter
end

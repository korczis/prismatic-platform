defmodule PrismaticPerimeterWeb.PhaseGuard do
  @moduledoc """
  Phase Guard system for canonical PERIMETER architecture.

  Controls which phases are enabled and provides runtime checks to ensure
  proper phase isolation and progression.

  ## Phase Structure

  - Phase 1: Health monitoring only
  - Phase 2: Network discovery (no database)
  - Phase 3: Security rating computation (memory-based)
  - Phase 4: Query interface (in-memory store)
  - Phase 5: Database persistence layer

  ## Configuration

  Set enabled phases in config:

      config :prismatic_perimeter_web, :enabled_phases, [1, 2, 3]
  """

  @doc """
  Check if a specific phase is enabled.
  """
  @spec phase_enabled?(integer()) :: boolean()
  def phase_enabled?(phase) when phase in 1..5 do
    enabled_phases = Application.get_env(:prismatic_perimeter_web, :enabled_phases, [1])
    phase in enabled_phases
  end
  def phase_enabled?(_), do: false

  @doc """
  Get all enabled phases.
  """
  @spec enabled_phases() :: [integer()]
  def enabled_phases do
    Application.get_env(:prismatic_perimeter_web, :enabled_phases, [1])
  end

  @doc """
  Check if system can proceed to a phase (all prior phases enabled).
  """
  @spec can_proceed_to?(integer()) :: boolean()
  def can_proceed_to?(phase) when phase in 1..5 do
    enabled = enabled_phases()

    # Check all prior phases are enabled
    required_phases = Enum.to_list(1..(phase - 1))
    Enum.all?(required_phases, &(&1 in enabled)) and phase in enabled
  end
  def can_proceed_to?(_), do: false

  @doc """
  Guard a function execution based on phase availability.
  Returns {:error, :phase_disabled} if phase not enabled.
  """
  @spec guard(integer(), (() -> any())) :: any() | {:error, :phase_disabled}
  def guard(phase, fun) when is_function(fun, 0) do
    if phase_enabled?(phase) do
      fun.()
    else
      {:error, :phase_disabled}
    end
  end

  @doc """
  Guard with fallback for degraded operation.
  """
  @spec guard_with_fallback(integer(), (() -> any()), (() -> any())) :: any()
  def guard_with_fallback(phase, primary_fun, fallback_fun)
      when is_function(primary_fun, 0) and is_function(fallback_fun, 0) do
    if phase_enabled?(phase) do
      primary_fun.()
    else
      fallback_fun.()
    end
  end

  @doc """
  Get phase status report.
  """
  @spec status() :: map()
  def status do
    enabled = enabled_phases()

    %{
      enabled_phases: enabled,
      phase_status: %{
        health: phase_enabled?(1),
        discovery: phase_enabled?(2),
        rating: phase_enabled?(3),
        query: phase_enabled?(4),
        database: phase_enabled?(5)
      },
      configuration: %{
        canonical: enabled == [1],
        progressive: enabled == Enum.to_list(1..Enum.max(enabled))
      }
    }
  end

  @doc """
  Validate phase configuration for consistency.
  """
  @spec validate_configuration() :: :ok | {:error, String.t()}
  def validate_configuration do
    enabled = enabled_phases()

    cond do
      enabled == [] ->
        {:error, "No phases enabled"}

      not Enum.all?(enabled, &(&1 in 1..5)) ->
        {:error, "Invalid phase numbers"}

      # Check for gaps in phase progression
      enabled != [] and Enum.max(enabled) > length(enabled) ->
        missing = Enum.to_list(1..Enum.max(enabled)) -- enabled
        {:error, "Missing intermediate phases: #{inspect(missing)}"}

      true ->
        :ok
    end
  end
end

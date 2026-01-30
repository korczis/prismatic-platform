defmodule Prismatic.SandboxCoordinator do
  @moduledoc """
  Coordinates sandbox operations across Prismatic applications.

  Provides unified interface for:
  - Platform-wide lockdown
  - Cross-app isolation status
  - Unified audit trail

  ## Supported Apps

  This coordinator manages sandbox modules from:
  - `PrismaticDark.Sandbox` - Educational simulation isolation
  - `PrismaticPerimeter.Sandbox` - EASM operation isolation

  ## Usage

      # Get platform-wide isolation status
      status = Prismatic.SandboxCoordinator.platform_status()

      # Trigger emergency lockdown across all apps
      :ok = Prismatic.SandboxCoordinator.emergency_lockdown("Security breach detected")

      # Get status for specific app
      {:ok, status} = Prismatic.SandboxCoordinator.app_status(:prismatic_dark)
  """

  require Logger

  @typedoc "Application identifier for sandbox-enabled apps"
  @type app_id :: :prismatic_dark | :prismatic_perimeter

  @typedoc "Result of a safe call to a sandbox module"
  @type safe_call_result :: {:ok, term()} | {:error, :not_available | :not_loaded | term()}

  @typedoc "Platform status containing isolation status for all apps"
  @type platform_status :: %{
          required(:timestamp) => DateTime.t(),
          optional(app_id()) => safe_call_result()
        }

  # Sandbox-enabled applications with their module and app name
  @apps [
    {PrismaticDark.Sandbox, :prismatic_dark},
    {PrismaticPerimeter.Sandbox, :prismatic_perimeter}
  ]

  @doc """
  Gets isolation status across all sandbox-enabled apps.

  Returns a map containing:
  - `:timestamp` - When the status was collected
  - App-specific keys with their isolation status or error

  ## Examples

      iex> Prismatic.SandboxCoordinator.platform_status()
      %{
        timestamp: ~U[2026-01-30 10:00:00Z],
        prismatic_dark: {:ok, %{status: :active, ...}},
        prismatic_perimeter: {:ok, %PrismaticPerimeter.Sandbox.IsolationStatus{...}}
      }
  """
  @spec platform_status() :: platform_status()
  def platform_status do
    @apps
    |> Enum.filter(fn {mod, app} -> module_available?(mod) and app_running?(app) end)
    |> Enum.map(fn {mod, app} -> {app, get_app_isolation_status(mod, app)} end)
    |> Map.new()
    |> Map.put(:timestamp, DateTime.utc_now())
  end

  @doc """
  Triggers platform-wide emergency lockdown across all sandbox-enabled apps.

  This immediately locks down all sandbox environments to prevent any further
  operations. Use in case of security incidents or critical violations.

  ## Parameters

  - `reason` - Human-readable reason for the lockdown (logged for audit)

  ## Returns

  Always returns `:ok`. Individual app failures are logged but do not prevent
  lockdown of other apps.

  ## Examples

      iex> Prismatic.SandboxCoordinator.emergency_lockdown("Security breach detected")
      :ok

      iex> Prismatic.SandboxCoordinator.emergency_lockdown("Manual operator intervention")
      :ok
  """
  @spec emergency_lockdown(String.t()) :: :ok
  def emergency_lockdown(reason) when is_binary(reason) do
    Logger.emergency("[SandboxCoordinator] PLATFORM LOCKDOWN INITIATED: #{reason}")

    lockdown_results =
      Enum.map(@apps, fn {mod, app} ->
        result = execute_lockdown(mod, app)
        {app, result}
      end)

    successful_count = Enum.count(lockdown_results, fn {_app, result} -> result == :ok end)
    total_count = length(lockdown_results)

    Logger.emergency(
      "[SandboxCoordinator] PLATFORM LOCKDOWN COMPLETE: #{successful_count}/#{total_count} apps locked"
    )

    :ok
  end

  @doc """
  Gets isolation status for a specific application.

  ## Parameters

  - `app` - The application identifier (`:prismatic_dark` or `:prismatic_perimeter`)

  ## Returns

  - `{:ok, status}` - Status map or struct from the app's sandbox
  - `{:error, :unknown_app}` - If the app is not a sandbox-enabled app
  - `{:error, :not_running}` - If the app is not currently running
  - `{:error, :not_available}` - If the sandbox module call failed

  ## Examples

      iex> Prismatic.SandboxCoordinator.app_status(:prismatic_dark)
      {:ok, %{status: :active, network: %{...}, ...}}

      iex> Prismatic.SandboxCoordinator.app_status(:prismatic_perimeter)
      {:ok, %PrismaticPerimeter.Sandbox.IsolationStatus{...}}

      iex> Prismatic.SandboxCoordinator.app_status(:unknown_app)
      {:error, :unknown_app}
  """
  @spec app_status(app_id()) :: {:ok, term()} | {:error, atom()}
  def app_status(app) when is_atom(app) do
    case find_app_module(app) do
      nil ->
        {:error, :unknown_app}

      mod ->
        if app_running?(app) do
          get_app_isolation_status(mod, app)
        else
          {:error, :not_running}
        end
    end
  end

  @doc """
  Returns the list of sandbox-enabled applications.

  ## Examples

      iex> Prismatic.SandboxCoordinator.sandbox_apps()
      [:prismatic_dark, :prismatic_perimeter]
  """
  @spec sandbox_apps() :: [app_id()]
  def sandbox_apps do
    Enum.map(@apps, fn {_mod, app} -> app end)
  end

  @doc """
  Checks if a specific application's sandbox is active and healthy.

  ## Parameters

  - `app` - The application identifier

  ## Returns

  - `true` if the app is running and its sandbox reports active status
  - `false` otherwise

  ## Examples

      iex> Prismatic.SandboxCoordinator.sandbox_active?(:prismatic_dark)
      true

      iex> Prismatic.SandboxCoordinator.sandbox_active?(:unknown_app)
      false
  """
  @spec sandbox_active?(app_id()) :: boolean()
  def sandbox_active?(app) when is_atom(app) do
    case app_status(app) do
      {:ok, status} when is_map(status) ->
        Map.get(status, :active, false) == true

      {:ok, %{active: active}} ->
        active == true

      _ ->
        false
    end
  end

  # Private Functions

  @spec find_app_module(atom()) :: module() | nil
  defp find_app_module(app) do
    case Enum.find(@apps, fn {_mod, a} -> a == app end) do
      {mod, _app} -> mod
      nil -> nil
    end
  end

  @spec module_available?(module()) :: boolean()
  defp module_available?(mod) do
    case Code.ensure_loaded(mod) do
      {:module, ^mod} -> true
      {:error, _} -> false
    end
  end

  @spec app_running?(atom()) :: boolean()
  defp app_running?(app) do
    Application.started_applications()
    |> Enum.any?(fn {a, _desc, _vsn} -> a == app end)
  end

  @spec get_app_isolation_status(module(), atom()) :: safe_call_result()
  defp get_app_isolation_status(mod, app) do
    # Different sandbox modules use different function names
    status_function = determine_status_function(mod)

    case safe_call(mod, status_function, []) do
      {:ok, status} ->
        {:ok, status}

      {:error, reason} ->
        Logger.warning(
          "[SandboxCoordinator] Failed to get status from #{app}: #{inspect(reason)}"
        )

        {:error, reason}
    end
  end

  @spec determine_status_function(module()) :: atom()
  defp determine_status_function(PrismaticDark.Sandbox), do: :get_isolation_status
  defp determine_status_function(PrismaticPerimeter.Sandbox), do: :report_isolation_status
  defp determine_status_function(_), do: :get_isolation_status

  @spec execute_lockdown(module(), atom()) :: :ok | {:error, term()}
  defp execute_lockdown(mod, app) do
    if module_available?(mod) do
      case safe_call(mod, :emergency_lockdown, []) do
        {:ok, :ok} ->
          Logger.info("[SandboxCoordinator] Lockdown successful for #{app}")
          :ok

        {:ok, other} ->
          Logger.info("[SandboxCoordinator] Lockdown returned #{inspect(other)} for #{app}")
          :ok

        {:error, reason} ->
          Logger.error("[SandboxCoordinator] Lockdown failed for #{app}: #{inspect(reason)}")
          {:error, reason}
      end
    else
      Logger.warning("[SandboxCoordinator] Module not loaded for #{app}, skipping lockdown")
      {:error, :not_loaded}
    end
  end

  @spec safe_call(module(), atom(), [term()]) :: {:ok, term()} | {:error, term()}
  defp safe_call(mod, fun, args) do
    if function_exported?(mod, fun, length(args)) do
      result = apply(mod, fun, args)
      {:ok, result}
    else
      {:error, :function_not_exported}
    end
  rescue
    error ->
      Logger.error(
        "[SandboxCoordinator] Error calling #{mod}.#{fun}: #{Exception.format(:error, error)}"
      )

      {:error, {:exception, error}}
  catch
    kind, reason ->
      Logger.error("[SandboxCoordinator] Caught #{kind} in #{mod}.#{fun}: #{inspect(reason)}")
      {:error, {kind, reason}}
  end
end

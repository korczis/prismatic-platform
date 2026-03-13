defmodule PrismaticStats.Provider do
  @moduledoc """
  Behaviour and macro for self-registering statistics providers.

  Follows the Academy topic pattern for automatic discovery and registration.
  Providers automatically register themselves during compilation.

  ## NMND/NWB Compliance
  - Zero manual registration required
  - Automatic discovery and integration
  - Permanent provider architecture

  ## Usage

      defmodule MyStats.AgentProvider do
        use PrismaticStats.Provider

        def get_statistics do
          %{
            "aiad_agents_total" => count_aiad_agents(),
            "color_team_agents" => count_color_team_agents()
          }
        end

        def get_refresh_interval, do: 30_000

        defp count_aiad_agents do
          Path.wildcard("\#{project_root()}/.aiad/agents/*.agent.md")
          |> length()
        end
      end

  The provider will automatically register itself with the PrismaticStats.Registry
  during compilation.
  """

  @doc """
  Get current statistics from this provider.

  Returns a map with string keys and any values.
  """
  @callback get_statistics() :: %{String.t() => any()}

  @doc """
  Get refresh interval for this provider in milliseconds.

  Default: 30_000 (30 seconds)
  """
  @callback get_refresh_interval() :: pos_integer()

  @optional_callbacks get_refresh_interval: 0

  @doc """
  Macro for automatic provider registration.

  Adds the Provider behaviour and registers the module after compilation.
  """
  defmacro __using__(_opts \\ []) do
    quote do
      @behaviour PrismaticStats.Provider
      @after_compile PrismaticStats.Provider

      def get_refresh_interval, do: 30_000

      defoverridable get_refresh_interval: 0

      # Helper functions available to all providers
      defp project_root do
        Application.get_env(:prismatic_stats, :project_root, File.cwd!())
      end

      defp safe_file_count(pattern) do
        try do
          Path.wildcard(pattern) |> length()
        rescue
          _ -> 0
        end
      end

      defp safe_line_count(file_path) when is_binary(file_path) do
        try do
          File.stream!(file_path)
          |> Enum.count()
        rescue
          _ -> 0
        end
      end

      defp safe_line_count(file_paths) when is_list(file_paths) do
        Enum.map(file_paths, &safe_line_count/1)
        |> Enum.sum()
      end

      defp format_loc(count) when is_integer(count) do
        cond do
          count >= 1_000_000 -> "#{Float.round(count / 1_000_000, 1)}M"
          count >= 1_000 -> "#{Float.round(count / 1_000, 0)}K"
          true -> to_string(count)
        end
      end

      defp timestamp_now, do: System.monotonic_time(:millisecond)
    end
  end

  @doc """
  After compilation hook to register the provider.

  Called automatically by the @after_compile attribute.
  """
  def __after_compile__(env, _) do
    module = env.module

    # Verify the module implements required callbacks
    if function_exported?(module, :get_statistics, 0) do
      # Register with the registry
      case Process.whereis(PrismaticStats.Registry) do
        pid when is_pid(pid) ->
          PrismaticStats.Registry.register_provider(module)
        nil ->
          # Registry not started yet, store for later registration
          :persistent_term.put({__MODULE__, :pending_providers}, [
            module | :persistent_term.get({__MODULE__, :pending_providers}, [])
          ])
      end
    end

    :ok
  end

  @doc """
  Register all pending providers.

  Called by the Registry after it starts.
  """
  def register_pending_providers do
    pending = :persistent_term.get({__MODULE__, :pending_providers}, [])

    Enum.each(pending, &PrismaticStats.Registry.register_provider/1)

    :persistent_term.put({__MODULE__, :pending_providers}, [])

    length(pending)
  end
end
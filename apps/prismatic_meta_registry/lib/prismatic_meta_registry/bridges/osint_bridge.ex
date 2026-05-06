defmodule PrismaticMetaRegistry.Bridges.OsintBridge do
  @moduledoc """
  Bridge that pulls OSINT tools from PrismaticOsintCore.ToolRegistry
  and inserts them into the MetaRegistry as :osint_tool entities.

  Non-destructive: ToolRegistry continues operating independently.
  """

  alias PrismaticMetaRegistry.Entity
  alias PrismaticMetaRegistry.MetaRegistry

  require Logger

  @doc """
  Loads OSINT tools from `PrismaticOsintCore.ToolRegistry` into the
  MetaRegistry as `:osint_tool` entities. No-ops with a warning when the
  source registry isn't running.
  """
  @spec load_entities() :: :ok
  def load_entities do
    case safe_list_tools() do
      {:ok, tools} ->
        Enum.each(tools, fn {module, config} ->
          entity = Entity.new(:osint_tool, config.slug, module, config)
          MetaRegistry.insert_entity(entity)
        end)

        Logger.debug("[OsintBridge] Loaded #{length(tools)} OSINT tools into MetaRegistry")
        :ok

      {:error, reason} ->
        Logger.warning("[OsintBridge] Failed to load OSINT tools: #{inspect(reason)}")
        :ok
    end
  end

  @spec safe_list_tools() :: {:ok, list()} | {:error, term()}
  defp safe_list_tools do
    if GenServer.whereis(PrismaticOsintCore.ToolRegistry) do
      PrismaticOsintCore.ToolRegistry.list_tools()
    else
      {:error, :registry_unavailable}
    end
  rescue
    e -> {:error, e}
  end
end

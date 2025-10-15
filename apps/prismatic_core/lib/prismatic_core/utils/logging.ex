defmodule PrismaticCore.Utils.Logging do
  @moduledoc """
  Minimal logger wrapper for compatibility with PrismaticAgents and other components.
  Delegates to Elixir's built-in Logger.
  """

  require Logger

  @spec warn(String.t(), map()) :: :ok
  def warn(msg, meta \\ %{}) do
    Logger.warning(msg, Map.to_list(meta))
  end

  @spec error(String.t(), map()) :: :ok
  def error(msg, _meta \\ %{}) do
    Logger.error(msg)
  end

  @spec info(String.t(), map()) :: :ok
  def info(msg, _meta \\ %{}) do
    Logger.info(msg)
  end

  @spec debug(String.t(), map()) :: :ok
  def debug(msg, _meta \\ %{}) do
    Logger.debug(msg)
  end
end

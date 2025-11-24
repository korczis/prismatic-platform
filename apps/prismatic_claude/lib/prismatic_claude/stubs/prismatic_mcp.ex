# Stub modules for PrismaticMCP.* to resolve compilation warnings

defmodule PrismaticMCP.Blackboard do
  @moduledoc """
  Stub implementation for PrismaticMCP.Blackboard.

  Note: The real MCP Blackboard functionality should be accessed
  via the actual PrismaticMCP app when available.
  """

  @compile {:autoload, false}

  def put(_key, _value) do
    {:ok, :stored}
  end

  def get(_key) do
    {:error, :not_found}
  end

  def delete(_key) do
    :ok
  end

  def ping() do
    :pong
  end
end

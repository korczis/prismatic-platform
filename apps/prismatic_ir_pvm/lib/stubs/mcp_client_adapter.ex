defmodule PrismaticIRPVM.MCPClientAdapter do
  @moduledoc """
  Adapter for MCP Blackboard to provide backwards-compatible API.

  This module bridges the old `store/retrieve` API used in prismatic_ir_pvm
  with the new `put/get` API from Prismatic.MCP.Blackboard.

  When prismatic_ir_pvm is used standalone, this adapter provides the necessary
  interface for accessing the MCP blackboard.

  Exported as Prismatic.MCP.Client for backwards compatibility in standalone mode.
  """

  alias Prismatic.MCP.Blackboard

  @doc """
  Store a value in the blackboard.

  Maps to Blackboard.put/4 with backwards-compatible API.

  ## Examples

      {:ok, _} = Client.store("key", %{data: "value"}, frame: "my_frame")
      {:ok, _} = Client.store("key", "value", frame: "my_frame", metadata: %{})
  """
  @spec store(String.t(), term(), keyword()) :: {:ok, map()} | {:error, term()}
  def store(key, value, opts \\ []) do
    frame = Keyword.get(opts, :frame, "default")
    metadata = Keyword.get(opts, :metadata, %{})
    ttl = Keyword.get(opts, :ttl, 0)

    blackboard_opts = [
      metadata: metadata,
      ttl: ttl
    ]

    Blackboard.put(frame, key, value, blackboard_opts)
  end

  @doc """
  Retrieve a value from the blackboard.

  Maps to Blackboard.get/2 with backwards-compatible API.

  ## Examples

      {:ok, %{value: data}} = Client.retrieve("key", frame: "my_frame")
      {:error, :not_found} = Client.retrieve("nonexistent", frame: "my_frame")
  """
  @spec retrieve(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def retrieve(key, opts \\ []) do
    frame = Keyword.get(opts, :frame, "default")
    Blackboard.get(frame, key)
  end

  @doc """
  Query entries in a frame.

  Maps to Blackboard.query/2 with backwards-compatible API.

  ## Examples

      {:ok, entries} = Client.query("my_frame", limit: 100)
      {:ok, entries} = Client.query("my_frame", filter: fn e -> e.value.status == :active end)
  """
  @spec query(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def query(frame, opts \\ []) do
    Blackboard.query(frame, opts)
  end

  @doc """
  Delete a value from the blackboard.

  Maps to Blackboard.delete/2 with backwards-compatible API.
  """
  @spec delete(String.t(), keyword()) :: :ok | {:error, term()}
  def delete(key, opts \\ []) do
    frame = Keyword.get(opts, :frame, "default")
    Blackboard.delete(frame, key)
  end

  @doc """
  Call a tool via MCP.

  This is a compatibility stub - actual tool execution would go through
  the real MCP Client in the prismatic app.

  For testing purposes, returns error for authentication-related tools
  to match production behavior when credentials are not configured.
  """
  @spec call_tool(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def call_tool(tool_name, _params) do
    # Stub implementation - in production this would route to actual MCP tool execution
    # Return error for authentication tools to match realistic behavior
    case tool_name do
      "mcp__github__authenticate" ->
        {:error, :stub_not_configured}

      "mcp__slack__authenticate" ->
        {:error, :stub_not_configured}

      _ ->
        {:ok, %{tool: tool_name, result: "stub"}}
    end
  end
end

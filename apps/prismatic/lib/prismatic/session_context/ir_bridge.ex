defmodule Prismatic.SessionContext.IRBridge do
  @moduledoc """
  Stub implementation for Session Context IR Bridge.

  This module provides mock implementations for bridging between session context
  and intermediate representation (IR) for reasoning state management.
  """

  @type reasoning_state :: map()

  @doc """
  Restores reasoning state from IR (mock implementation).
  """
  @spec restore_reasoning_state(binary()) :: {:ok, reasoning_state()} | {:error, term()}
  def restore_reasoning_state(_session_id) do
    {:ok,
     %{
       session_id: "mock-session",
       reasoning_depth: 0,
       decisions: [],
       context: %{}
     }}
  end

  @doc """
  Updates reasoning progress in session context (mock implementation).
  """
  @spec update_reasoning_progress(binary(), map()) :: :ok | {:error, term()}
  def update_reasoning_progress(_session_id, _progress) do
    :ok
  end
end

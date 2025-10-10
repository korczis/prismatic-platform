defmodule PrismaticWeb.Fixtures do
  @moduledoc """
  STEP 4 - Test fixtures for parametrized routes

  Provides realistic test data for routes requiring parameters like :id, :adapter_name, etc.
  """

  @doc """
  Get a valid adapter ID for testing
  """
  def adapter_id, do: "ets_cache"

  @doc """
  Get a valid adapter name
  """
  def adapter_name, do: "ets"

  @doc """
  Get a valid investigation ID
  """
  def investigation_id, do: "test_investigation_123"

  @doc """
  Get a valid deployment ID
  """
  def deployment_id, do: "deployment_456"

  @doc """
  Get a valid prompt ID
  """
  def prompt_id, do: "prompt_789"

  @doc """
  Get a valid version string
  """
  def version, do: "1.0.0"

  @doc """
  Get a valid user ID
  """
  def user_id, do: "user_001"

  @doc """
  Get a valid session ID
  """
  def session_id, do: "session_abc123"

  @doc """
  Get a valid agent ID
  """
  def agent_id, do: "agent_001"

  @doc """
  Get test parameters for a specific route pattern
  """
  def params_for_route(path) do
    cond do
      String.contains?(path, ":adapter") -> %{adapter: adapter_name(), id: adapter_id()}
      String.contains?(path, ":investigation") -> %{investigation_id: investigation_id()}
      String.contains?(path, ":deployment") -> %{deployment_id: deployment_id()}
      String.contains?(path, ":prompt") -> %{id: prompt_id(), version: version()}
      String.contains?(path, ":user") -> %{user_id: user_id()}
      String.contains?(path, ":session") -> %{session_id: session_id()}
      String.contains?(path, ":agent") -> %{agent_id: agent_id()}
      String.contains?(path, ":id") -> %{id: adapter_id()}
      true -> %{}
    end
  end

  @doc """
  Replace path parameters with actual values for testing
  """
  def fill_path_params(path) do
    path
    |> String.replace(":id", adapter_id())
    |> String.replace(":adapter_name", adapter_name())
    |> String.replace(":adapter", adapter_name())
    |> String.replace(":investigation_id", investigation_id())
    |> String.replace(":deployment_id", deployment_id())
    |> String.replace(":prompt_id", prompt_id())
    |> String.replace(":version", version())
    |> String.replace(":user_id", user_id())
    |> String.replace(":session_id", session_id())
    |> String.replace(":agent_id", agent_id())
  end
end

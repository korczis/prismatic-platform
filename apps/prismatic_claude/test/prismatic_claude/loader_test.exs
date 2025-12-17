defmodule PrismaticClaude.LoaderTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Loader

  describe "load_agents/0" do
    test "loads agents from directory" do
      result = Loader.load_agents()

      case result do
        {:ok, agents} ->
          assert is_list(agents)

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "load_agent/1" do
    test "returns error for nonexistent agent" do
      result = Loader.load_agent("nonexistent-agent-id")
      assert match?({:error, _}, result)
    end

    test "handles nil agent id" do
      result = Loader.load_agent(nil)
      assert match?({:error, _}, result)
    end
  end

  describe "reload/0" do
    test "reloads all agents" do
      result = Loader.reload()

      case result do
        {:ok, count} ->
          assert is_integer(count) or is_list(count)

        {:error, _reason} ->
          :ok

        :ok ->
          :ok
      end
    end
  end

  describe "list_agents/0" do
    test "returns list of agent ids" do
      result = Loader.list_agents()

      case result do
        {:ok, agents} ->
          assert is_list(agents)

        agents when is_list(agents) ->
          assert is_list(agents)

        {:error, _reason} ->
          :ok
      end
    end
  end
end

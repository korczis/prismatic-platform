defmodule PrismaticOsintCore.ToolRegistry.GuardTest do
  @moduledoc """
  Regression tests for GitLab #2114: reads from a dormant or exiting
  `PrismaticOsintCore.ToolRegistry` must come back as `{:error, reason}`, never
  as an exit and never as an empty catalogue.
  """

  # The tests register stand-in processes under the global ToolRegistry name.
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.ToolRegistry
  alias PrismaticOsintCore.ToolRegistry.Guard

  doctest Guard

  @sample_tool {__MODULE__, %{slug: "guard-test-tool", name: "Guard test tool", category: :czech}}

  # Runs `fun` with `replacement` (or nothing) registered as the ToolRegistry, then
  # restores the real registry if one was running.
  defp with_tool_registry(replacement, fun) do
    original = Process.whereis(ToolRegistry)
    if original, do: Process.unregister(ToolRegistry)
    if replacement, do: Process.register(replacement, ToolRegistry)

    try do
      fun.()
    after
      current = Process.whereis(ToolRegistry)

      if current && current != original do
        Process.unregister(ToolRegistry)
        Process.exit(current, :kill)
      end

      if replacement, do: Process.exit(replacement, :kill)

      if original && Process.alive?(original) && Process.whereis(ToolRegistry) == nil do
        Process.register(original, ToolRegistry)
      end
    end
  end

  # Registered when Guard checks whereis/1, but exits while answering the call.
  defp registry_that_stops_mid_call do
    spawn(fn ->
      receive do
        {:"$gen_call", _from, _request} -> exit(:registry_stopped)
      end
    end)
  end

  # Answers every call with `reply`.
  defp registry_replying(reply) do
    spawn(fn -> reply_forever(reply) end)
  end

  defp reply_forever(reply) do
    receive do
      {:"$gen_call", from, _request} -> GenServer.reply(from, reply)
    end

    reply_forever(reply)
  end

  describe "with no registry running" do
    test "every read returns :tool_registry_not_running instead of exiting" do
      with_tool_registry(nil, fn ->
        refute Guard.running?()
        assert Guard.list_tools() == {:error, :tool_registry_not_running}
        assert Guard.list_tools(%{category: :czech}) == {:error, :tool_registry_not_running}
        assert Guard.get_categories() == {:error, :tool_registry_not_running}
        assert Guard.get_statistics() == {:error, :tool_registry_not_running}
      end)
    end

    test "call/1 does not run the read at all" do
      with_tool_registry(nil, fn ->
        assert Guard.call(fn -> flunk("the read must not run") end) ==
                 {:error, :tool_registry_not_running}
      end)
    end
  end

  describe "with a registry that stops while answering" do
    test "the exit becomes {:tool_registry_exited, reason}" do
      with_tool_registry(registry_that_stops_mid_call(), fn ->
        assert Guard.running?()
        assert {:error, {:tool_registry_exited, reason}} = Guard.list_tools()
        assert {:registry_stopped, {GenServer, :call, _args}} = reason
      end)
    end
  end

  describe "with a running registry" do
    test "returns the registry's own answer unchanged" do
      with_tool_registry(registry_replying({:ok, [@sample_tool]}), fn ->
        assert Guard.list_tools() == {:ok, [@sample_tool]}
      end)

      with_tool_registry(registry_replying({:ok, []}), fn ->
        # An empty catalogue from a running registry is a real answer, not an error.
        assert Guard.list_tools() == {:ok, []}
      end)

      with_tool_registry(registry_replying({:ok, %{total_tools: 3}}), fn ->
        assert Guard.get_statistics() == {:ok, %{total_tools: 3}}
      end)
    end

    test "an answer that is not {:ok, value} is reported, not passed through" do
      with_tool_registry(registry_replying([@sample_tool]), fn ->
        assert Guard.list_tools() == {:error, {:unexpected_reply, [@sample_tool]}}
      end)
    end
  end

  describe "describe/1" do
    test "names each reason in a sentence" do
      assert Guard.describe(:tool_registry_not_running) =~ "not running"
      assert Guard.describe({:tool_registry_exited, :noproc}) =~ "stopped while answering"

      # A call timeout is not a stopped registry.
      timeout = {:timeout, {GenServer, :call, [ToolRegistry, :get_statistics, 15_000]}}
      assert Guard.describe({:tool_registry_exited, timeout}) =~ "did not answer in time"
      refute Guard.describe({:tool_registry_exited, timeout}) =~ "stopped"
      assert Guard.describe({:unexpected_reply, :boom}) =~ "could not be read"
    end
  end
end

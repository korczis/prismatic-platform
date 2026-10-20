defmodule PrismaticCrisisIntelligence.IntelligenceStreamDormantRegistryTest do
  @moduledoc """
  Regression tests for GitLab #2114: `IntelligenceStream.init/1` matched
  `{:ok, sources} = ToolRegistry.list_tools()`, so a dormant registry (the default
  in dev and test) crashed the stream on start. It now starts degraded, says why,
  and picks the sources up once the registry answers.

  GitLab #2133: a registry that answers `{:ok, []}` (it has not discovered its tools
  yet) was taken as an available catalogue and never read again, so `trigger_scan/2`
  answered `{:ok, scan_id}` for a scan with no sources. It is now `:empty`, refused,
  and read again on every refresh tick.
  """

  # The stream is a named singleton and the tests register stand-ins under the
  # global ToolRegistry name.
  use ExUnit.Case, async: false

  alias PrismaticCrisisIntelligence.IntelligenceStream
  alias PrismaticOsintCore.ToolRegistry

  @czech_tool {__MODULE__, %{slug: "czech-ares", name: "ARES", category: :czech}}
  @other_tool {__MODULE__, %{slug: "stream-test-tool", name: "Stream test", category: :global}}

  setup do
    assert Process.whereis(Prismatic.PubSub), "Prismatic.PubSub must run for the stream"
    refute Process.whereis(IntelligenceStream), "no IntelligenceStream may already run"

    original = Process.whereis(ToolRegistry)
    if original, do: Process.unregister(ToolRegistry)

    on_exit(fn ->
      current = Process.whereis(ToolRegistry)

      if current && current != original do
        Process.unregister(ToolRegistry)
        Process.exit(current, :kill)
      end

      if original && Process.alive?(original) && Process.whereis(ToolRegistry) == nil do
        Process.register(original, ToolRegistry)
      end
    end)

    :ok
  end

  defp register_registry(pid), do: Process.register(pid, ToolRegistry)

  # Registered when the guard checks whereis/1, but exits while answering.
  defp registry_that_stops_mid_call do
    spawn(fn ->
      receive do
        {:"$gen_call", _from, _request} -> exit(:registry_stopped)
      end
    end)
  end

  defp registry_listing(tools), do: spawn(fn -> answer_list_tools(tools) end)

  defp answer_list_tools(tools) do
    receive do
      {:"$gen_call", from, {:list_tools, _opts}} -> GenServer.reply(from, {:ok, tools})
    end

    answer_list_tools(tools)
  end

  defp start_stream do
    start_supervised!({IntelligenceStream, [stream_id: "dormant-registry-test"]})
  end

  test "starts degraded when no ToolRegistry is running" do
    pid = start_stream()
    assert Process.alive?(pid)

    assert {:ok, status} = IntelligenceStream.get_status()
    assert status.source_catalogue == {:unavailable, :tool_registry_not_running}
    assert status.active_sources == 0
  end

  test "refuses a scan with a named reason while degraded" do
    start_stream()

    assert IntelligenceStream.trigger_scan("example.cz", scope: :czech_focused) ==
             {:error, {:source_catalogue_unavailable, :tool_registry_not_running}}
  end

  test "starts degraded when the ToolRegistry stops while answering" do
    register_registry(registry_that_stops_mid_call())
    start_stream()

    assert {:ok, %{source_catalogue: {:unavailable, {:tool_registry_exited, reason}}}} =
             IntelligenceStream.get_status()

    assert {:registry_stopped, {GenServer, :call, _args}} = reason
  end

  test "a refresh tick picks up the sources once the ToolRegistry answers" do
    pid = start_stream()
    assert {:ok, %{source_catalogue: {:unavailable, _}}} = IntelligenceStream.get_status()

    register_registry(registry_listing([@other_tool, @czech_tool]))
    send(pid, :refresh_sources)

    assert {:ok, status} = IntelligenceStream.get_status()
    assert status.source_catalogue == :available
    assert status.active_sources == 2
    # Czech priority sources come first.
    assert %IntelligenceStream{active_sources: ["czech-ares", "stream-test-tool"]} =
             :sys.get_state(pid)
  end

  test "a registry that lists no tools gives an empty catalogue and refused scans" do
    register_registry(registry_listing([]))
    start_stream()

    assert {:ok, status} = IntelligenceStream.get_status()
    assert status.source_catalogue == :empty
    assert status.active_sources == 0

    for scope <- [:standard, :comprehensive, :czech_focused, :threat_focused] do
      assert IntelligenceStream.trigger_scan("example.cz", scope: scope) ==
               {:error, :source_catalogue_empty},
             inspect(scope)
    end
  end

  test "a refresh tick reads an empty catalogue again and picks up discovered tools" do
    empty_registry = registry_listing([])
    register_registry(empty_registry)
    pid = start_stream()
    assert {:ok, %{source_catalogue: :empty}} = IntelligenceStream.get_status()

    # Discovery finished: the registry now lists tools.
    Process.unregister(ToolRegistry)
    Process.exit(empty_registry, :kill)
    register_registry(registry_listing([@czech_tool]))
    send(pid, :refresh_sources)

    assert {:ok, status} = IntelligenceStream.get_status()
    assert status.source_catalogue == :available
    assert status.active_sources == 1
  end

  test "a running ToolRegistry gives an available catalogue from the start" do
    register_registry(registry_listing([@czech_tool]))
    start_stream()

    assert {:ok, status} = IntelligenceStream.get_status()
    assert status.source_catalogue == :available
    assert status.active_sources == 1
  end
end

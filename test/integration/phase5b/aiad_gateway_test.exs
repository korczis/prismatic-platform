Code.require_file("test_helper.exs", __DIR__)

defmodule Phase5B.AiadGatewayTest do
  @moduledoc """
  Integration test for `apps/prismatic_web/lib/prism/aiad_gateway.ex`
  (Phase 5B WIP).

  Scenario 4/5: Gateway adapter payload correctness. The gateway is the
  web-facing adapter that exposes registry entries to UI/MCP clients.
  Its payload contract:

    * `:id` (string, e.g. "sample-alpha.v1")
    * `:name` (string)
    * `:source` (string, ends with ".cmd.md")
    * `:primary_agent` (string, agent id) when command declares one
    * `:integration` (map with at least :elixir_module)
    * `:tags` (list of strings)

  Marked `:phase5b_pending` until the gateway ships.
  """
  use ExUnit.Case, async: false

  alias Phase5B.TestHelper

  @gateway_module Prism.AIADGateway

  setup do
    tmp = Path.join(System.tmp_dir!(), "phase5b-gateway-#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join([tmp, ".aiad", "commands"]))
    File.mkdir_p!(Path.join([tmp, ".aiad", "agents"]))

    for f <- TestHelper.list_cmd_md(TestHelper.fixture_commands()),
        do: File.cp!(f, Path.join([tmp, ".aiad", "commands", Path.basename(f)]))
    for f <- Path.wildcard(Path.join(TestHelper.fixture_agents(), "*.agent.md")),
        do: File.cp!(f, Path.join([tmp, ".aiad", "agents", Path.basename(f)]))

    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, tmp: tmp}
  end

  @tag :phase5b_pending
  test "list/1 returns payloads with all required keys", %{tmp: tmp} do
    unless Code.ensure_loaded?(@gateway_module) do
      flunk("#{inspect(@gateway_module)} not yet implemented (Phase 5B WIP).")
    end

    {:ok, payloads} = @gateway_module.list(root: tmp)
    refute Enum.empty?(payloads)

    required = [:id, :name, :source, :integration, :tags]
    for payload <- payloads do
      for key <- required, do: assert(Map.has_key?(payload, key), "missing #{key}: #{inspect(payload)}")
      assert is_binary(payload.id)
      assert String.ends_with?(payload.source, ".cmd.md")
      assert is_map(payload.integration)
      assert is_list(payload.tags)
    end
  end

  @tag :phase5b_pending
  test "fetch/2 by id returns canonical payload + resolved primary agent", %{tmp: tmp} do
    unless Code.ensure_loaded?(@gateway_module), do: flunk("Gateway pending.")

    {:ok, payload} = @gateway_module.fetch("sample-alpha.v1", root: tmp)

    assert payload.id == "sample-alpha.v1"
    assert payload.name == "Sample Alpha Command"
    assert payload.primary_agent == "sample-alpha-coordinator.v1"
    assert payload.integration.elixir_module == "Prismatic.Sample.Alpha"
    assert "fixture" in payload.tags
    assert "phase5b" in payload.tags
  end

  @tag :phase5b_pending
  test "fetch/2 of unknown id returns {:error, :not_found}", %{tmp: tmp} do
    unless Code.ensure_loaded?(@gateway_module), do: flunk("Gateway pending.")
    assert {:error, :not_found} = @gateway_module.fetch("does-not-exist.v1", root: tmp)
  end

  @tag :phase5b_pending
  test "payload is JSON-encodable (Jason compatibility)", %{tmp: tmp} do
    unless Code.ensure_loaded?(@gateway_module), do: flunk("Gateway pending.")

    {:ok, payloads} = @gateway_module.list(root: tmp)
    for payload <- payloads do
      assert {:ok, json} = Jason.encode(payload)
      assert is_binary(json) and byte_size(json) > 0
    end
  end
end

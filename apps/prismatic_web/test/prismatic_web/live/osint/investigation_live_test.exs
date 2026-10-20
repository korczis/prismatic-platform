defmodule PrismaticWeb.Osint.InvestigationLiveTest do
  @moduledoc """
  Smoke test for `PrismaticWeb.Osint.InvestigationLive`, the LiveView behind
  `/hub/osint/investigations`.

  It checked `PrismaticWeb.Live.Osint.InvestigationLive`, a module that does not exist,
  so `Code.ensure_loaded?/1` was false and the test could never pass (GitLab #2133).
  Mount, catalogue and analyze_text behaviour against a dormant, exiting or answering
  ToolRegistry is covered by `PrismaticWeb.DormantToolRegistryLiveTest`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Osint.InvestigationLive

  test "the LiveView module loads and exports the LiveView callbacks" do
    assert Code.ensure_loaded?(InvestigationLive)

    for {callback, arity} <- [mount: 3, handle_params: 3, handle_event: 3, handle_info: 2, render: 1] do
      assert function_exported?(InvestigationLive, callback, arity), "#{callback}/#{arity}"
    end
  end

  test "the router serves it at /hub/osint/investigations" do
    assert %{phoenix_live_view: {InvestigationLive, :index, _opts, _live_session}} =
             Phoenix.Router.route_info(PrismaticWeb.Router, "GET", "/hub/osint/investigations", "")
  end
end

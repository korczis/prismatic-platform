defmodule PrismaticWeb.RouterNoDeadRoutesTest do
  @moduledoc """
  Regression test enforcing ZERO doctrine pillar:
  every `live` route in `PrismaticWeb.Router` must point to a defined module
  exporting `__live__/0`.

  Bug history (2026-05-05): `InvestigationCaseDetailLive` (5 routes at
  `router.ex:843-847`) referenced an undefined module, producing 5 compile
  warnings. The doctrinally-correct fix per NMND/NWB/HYGIENE was deletion.
  This test prevents re-introduction of that pattern by:

    1. Asserting every registered route's LiveView module is loadable.
    2. Source-grepping `router.ex` to refuse `InvestigationCaseDetailLive` symbol.
  """

  use ExUnit.Case, async: true

  @router_path Path.expand("../../lib/prismatic_web/router.ex", __DIR__)

  test "every live route in PrismaticWeb.Router resolves to a defined LiveView module" do
    routes = Phoenix.Router.routes(PrismaticWeb.Router)

    bad =
      routes
      |> Enum.filter(&(live_module(&1) != nil))
      |> Enum.reject(fn route ->
        mod = live_module(route)
        Code.ensure_loaded?(mod) and function_exported?(mod, :__live__, 0)
      end)
      |> Enum.map(fn route ->
        "#{route.verb |> to_string() |> String.upcase()} #{route.path} → #{inspect(live_module(route))}"
      end)

    assert bad == [], """
    The router declares live routes pointing to undefined modules:

    #{Enum.join(bad, "\n")}

    Either define the missing modules or delete the routes.
    """
  end

  test "router.ex source contains no reference to historically-broken InvestigationCaseDetailLive" do
    source = File.read!(@router_path)

    refute String.contains?(source, "InvestigationCaseDetailLive"),
           """
           router.ex still contains a reference to InvestigationCaseDetailLive.
           That module was deleted on 2026-05-05; its 5 routes (workflow/sources/graph/evidence/legal)
           are dead references producing compile warnings. Delete them.
           """
  end

  defp live_module(%{metadata: %{phoenix_live_view: {mod, _action, _opts, _meta}}}), do: mod
  defp live_module(%{metadata: %{phoenix_live_view: {mod, _action, _opts}}}), do: mod
  defp live_module(_), do: nil
end

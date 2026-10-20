defmodule PrismaticWeb.CzechRegistriesLiveAresResultsTest do
  @moduledoc """
  `CzechRegistriesLive.ares_results/1` rendered on its own (GitLab #2122).

  ARES answers a name search with one page of at most 100 subjects and states
  in `pocetCelkem` how many matched. The tab showed "ARES Results (100 found)"
  for the first page of a longer list. `AresClient.search_by_name/1` now
  answers `{:partial, page, total}` and the tab passes `total` on as
  `stated_total`.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.CzechRegistriesLive

  @page [
    %{ico: "00177041", name: "Škoda Auto a.s.", dic: "CZ00177041"},
    %{ico: "00213101", name: "ŠKODA a.s.", dic: "CZ00213101"}
  ]

  test "a page cut off by ARES shows how many subjects ARES stated and says it is incomplete" do
    html = render_component(&CzechRegistriesLive.ares_results/1, results: @page, stated_total: 12)

    assert html =~ "ARES Results (2 shown of 12 found)"
    assert html =~ ~s(data-role="ares-list-incomplete")
    assert html =~ "ARES returned only the first 2 of 12 matching subjects"
    assert html =~ "Škoda Auto a.s."
  end

  test "positive control: a complete list is shown as found, with no incompleteness note" do
    html = render_component(&CzechRegistriesLive.ares_results/1, results: @page)

    assert html =~ "ARES Results (2 found)"
    refute html =~ "ares-list-incomplete"
  end

  describe "apply_ares_result/2 (the ARES tab's search answer)" do
    defp socket(assigns) do
      %Phoenix.LiveView.Socket{assigns: Map.merge(%{__changed__: %{}}, assigns)}
    end

    test "a cut-off page keeps the total ARES stated for the template" do
      socket = CzechRegistriesLive.apply_ares_result(socket(%{}), {:partial, @page, 12})

      assert socket.assigns.results == @page
      assert socket.assigns.results_total == 12
      assert socket.assigns.loading == false
    end

    test "a complete list has no stated total" do
      socket =
        CzechRegistriesLive.apply_ares_result(socket(%{results_total: 12}), {:ok, @page})

      assert socket.assigns.results == @page
      assert socket.assigns.results_total == nil
    end

    test "an error clears the previous page, so it is not shown under the new query" do
      previous = socket(%{results: @page, results_total: 12, loading: true})

      socket = CzechRegistriesLive.apply_ares_result(previous, {:error, :timeout})

      assert socket.assigns.results == nil
      assert socket.assigns.results_total == nil
      assert is_binary(socket.assigns.error)
      assert socket.assigns.loading == false
    end
  end
end

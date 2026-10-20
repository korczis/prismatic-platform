defmodule PrismaticWeb.CzechRegistriesLiveUnifiedResultsTest do
  @moduledoc """
  `CzechRegistriesLive.unified_results/1` rendered on its own (GitLab #2094).

  `CzechRegistryClient.comprehensive_search/2` reports a registry that
  crashed, timed out or answered with an error as `%{status: :error}` inside
  `{:ok, results}`. The component showed only "Registries Searched" and
  "Total Matches", so four failed registries read as "searched four, found
  nothing". It now names every registry that was not read, with its reason.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.CzechRegistriesLive

  defp results(answered, failed) do
    entries =
      Map.new(answered, &{&1, %{status: :success, data: [], source: &1}})
      |> Map.merge(Map.new(failed, fn {registry, reason} -> {registry, error(registry, reason)} end))

    Map.put(entries, :summary, %{
      search_query: "REDACTED HOLDING",
      registries_searched: length(answered) + length(failed),
      registries_answered: answered,
      registries_failed: Enum.map(failed, &elem(&1, 0)),
      total_matches: 0,
      key_findings: []
    })
  end

  defp error(registry, reason), do: %{status: :error, reason: reason, source: registry}

  test "every registry that was not read is named with its reason" do
    html =
      render_component(&CzechRegistriesLive.unified_results/1,
        results:
          results([],
            ares: {:api_error, 500},
            justice: {:api_error, 500},
            isir: :timeout,
            cuzk: :not_publicly_searchable
          )
      )

    assert html =~ ~s(data-role="registries-not-read")
    assert html =~ "ARES (Business Registry): {:api_error, 500}"
    assert html =~ "Justice.cz (Public Register): {:api_error, 500}"
    assert html =~ "ISIR (Insolvency Registry): :timeout"
    assert html =~ "ČÚZK (Property Registry): :not_publicly_searchable"
    assert html =~ ~r/data-role="registries-answered">\s*0\s*</
  end

  test "a registry that returned only the first page of its matches is named as incomplete" do
    page = [%{ico: "00177041"}, %{ico: "00213101"}]

    results =
      results([:ares, :isir], [])
      |> Map.put(:ares, %{status: :success, data: page, truncated: true, stated_count: 12})
      |> Map.put(:isir, %{status: :success, data: [%{}], truncated: true, stated_count: nil})

    html = render_component(&CzechRegistriesLive.unified_results/1, results: results)

    assert html =~ ~s(data-role="registries-incomplete")
    assert html =~ "ARES (Business Registry): 2 returned of 12 matched"
    assert html =~ "ISIR (Insolvency Registry): 1 returned of an unstated number matched"
  end

  test "with every registry answering, no not-read notice is shown" do
    html =
      render_component(&CzechRegistriesLive.unified_results/1,
        results: results([:ares, :justice, :isir], [])
      )

    refute html =~ "registries-not-read"
    refute html =~ "registries-incomplete"
    assert html =~ ~r/data-role="registries-answered">\s*3\s*</
  end
end

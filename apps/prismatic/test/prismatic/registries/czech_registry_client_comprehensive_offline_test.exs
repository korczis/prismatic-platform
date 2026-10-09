defmodule Prismatic.Registries.CzechRegistryClientComprehensiveOfflineTest do
  @moduledoc """
  Regression (GitLab #2093) for `CzechRegistryClient.comprehensive_search/1`.

    * The result map was built with `Enum.zip(results, keys)`, so it was keyed
      by the result maps: `results[:ares]` was `nil` for every registry and
      every search reported zero matches.
    * The summary stated `risk_level: :low` for every query; the four
      functions behind it were stubs returning `false`. No risk level is
      stated now; the summary says which registries answered.

  No socket is opened. Any host the stub does not know answers 404.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.Registries.CzechRegistryClient

  defp route(%Plug.Conn{host: "ares.gov.cz", method: "POST"} = conn) do
    Req.Test.json(conn, %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [Fixtures.ares("25725882")]})
  end

  defp route(%Plug.Conn{host: host} = conn) when host in ["or.justice.cz", "ares.gov.cz"] do
    Fixtures.route(conn)
  end

  defp route(%Plug.Conn{host: "isir.justice.cz"} = conn), do: Plug.Conn.send_resp(conn, 500, "")
  defp route(conn), do: Plug.Conn.send_resp(conn, 404, "")

  test "results are keyed by registry and the summary says which answered" do
    stub(&route/1)

    assert {:ok, results} = CzechRegistryClient.comprehensive_search("REDACTED HOLDING")

    assert Enum.sort(Map.keys(results)) == [:additional, :ares, :cuzk, :isir, :justice, :summary]

    assert %{status: :success, data: [%{name: "REDACTED a.s."}]} = results.ares

    assert %{status: :success, data: [%{name: "REDACTED HOLDING, SE", ico: "27927822"}]} =
             results.justice

    assert %{status: :error, reason: {:api_error, 500}} = results.isir
    assert %{status: :error} = results.cuzk

    summary = results.summary
    assert summary.registries_answered == [:ares, :justice]
    assert summary.registries_failed == [:isir, :cuzk]
    assert summary.registries_searched == 4
    assert summary.total_matches == 2

    assert summary.key_findings == [
             "Business registrations found in ARES (1)",
             "Subjects found in the public register (1)"
           ]
  end

  test "no risk level or confidence is stated" do
    stub(&route/1)

    assert {:ok, %{summary: summary}} = CzechRegistryClient.comprehensive_search("REDACTED HOLDING")

    refute Map.has_key?(summary, :risk_level)
    refute Map.has_key?(summary, :confidence_score)
  end

  test "a person search carries no computed-by-nothing risk indicators" do
    stub(&route/1)

    assert {:ok, person} = CzechRegistryClient.search_person("REDACTED HOLDING")

    refute Map.has_key?(person, :risk_indicators)
    assert :isir in person.sources_failed
  end
end

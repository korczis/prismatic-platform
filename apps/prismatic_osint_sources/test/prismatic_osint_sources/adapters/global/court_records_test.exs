defmodule PrismaticOsintSources.Adapters.Global.CourtRecordsTest do
  @moduledoc """
  Regression for GitLab #2124: `Adapters.Global.CourtRecords` requested the dead
  `infosoud.justice.cz` search (it answers `301` to an Angular application
  shell, `apps/prismatic/test/fixtures/infosoud/README.md`) and returned
  `{:ok, []}` for the page it could not read; its EU search parsed every CURIA
  answer into `[]`, and other jurisdictions answered `{:ok, []}` with no lookup.

  Every lookup now answers an error and sends no request. "No request" is
  checked by answering every `Req` call through an adapter installed with
  `Req.default_options/1`; that setting is global, so the module is not async.
  """
  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Global.CourtRecords

  doctest CourtRecords

  @moduletag :unit

  setup do
    test = self()
    previous = Req.default_options()

    Req.default_options(
      Keyword.put(previous, :adapter, fn request ->
        send(test, {:request, request.url.host})
        {request, Req.Response.new(status: 599, body: "")}
      end)
    )

    on_exit(fn -> Req.default_options(previous) end)
    :ok
  end

  test "positive control: a Req request in this process reaches the reporting adapter" do
    assert {:ok, %Req.Response{status: 599}} =
             Req.get("https://infosoud.justice.cz/InfoSoud/public/search.do")

    assert_received {:request, "infosoud.justice.cz"}
  end

  test "Czech lookups are :not_implemented and send no request" do
    assert CourtRecords.search("ACME s.r.o.") == {:error, :not_implemented}

    assert CourtRecords.search_by_party("ACME s.r.o.", jurisdiction: "cz") ==
             {:error, :not_implemented}

    assert CourtRecords.get_case("cz", "1 Cmo 123/2024") == {:error, :not_implemented}
    assert CourtRecords.get_details("cz/1 Cmo 123/2024") == {:error, :not_implemented}
    assert CourtRecords.search_by_case_number("1 Cmo 123/2024") == {:error, :not_implemented}
    assert CourtRecords.get_case_timeline("cz", "1 Cmo 123/2024") == {:error, :not_implemented}
    assert CourtRecords.get_legal_history("25725882") == {:error, :not_implemented}
    refute_received {:request, _host}
  end

  test "EU lookups are :not_implemented and send no request" do
    assert CourtRecords.search("ACME", jurisdiction: "eu") == {:error, :not_implemented}
    assert CourtRecords.get_case("eu", "C-123/24") == {:error, :not_implemented}
    refute_received {:request, _host}
  end

  test "a known jurisdiction in capitals is :not_implemented as well" do
    assert CourtRecords.search_by_party("ACME s.r.o.", jurisdiction: "CZ") ==
             {:error, :not_implemented}

    assert CourtRecords.search_by_party("ACME s.r.o.", jurisdiction: "EU") ==
             {:error, :not_implemented}

    refute_received {:request, _host}
  end

  test "another jurisdiction is unsupported, never an empty result" do
    assert CourtRecords.search_by_party("ACME", jurisdiction: "sk") ==
             {:error, {:unsupported_jurisdiction, "sk"}}

    assert CourtRecords.get_case("sk", "1 Cb 1/2024") ==
             {:error, {:unsupported_jurisdiction, "sk"}}
  end

  test "a source id without a jurisdiction is invalid" do
    assert CourtRecords.get_details("case-123") == {:error, :invalid_source_id}
    assert CourtRecords.get_details(123) == {:error, :invalid_source_id}
  end

  test "health_check/0 does not report the adapter as healthy and sends no request" do
    assert CourtRecords.health_check() == {:error, :not_implemented}
    refute_received {:request, _host}
  end
end

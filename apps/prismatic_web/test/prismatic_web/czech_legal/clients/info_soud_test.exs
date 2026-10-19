defmodule PrismaticWeb.CzechLegal.Clients.InfoSoudTest do
  @moduledoc """
  Regression for GitLab #2124: `PrismaticWeb.CzechLegal.Clients.InfoSoud`
  requested dead `infosoud.justice.cz` URLs and answered `{:ok, []}` for pages
  it never read (a `404`, or the Angular application shell the host now
  redirects to, see `apps/prismatic/test/fixtures/infosoud/README.md`).

  Every lookup now answers `{:error, :not_implemented}` and makes no request.
  "No request" is checked by routing every `Req` call of this process through
  an adapter that reports it: the client has no injection seam, so
  `Req.default_options/1` (global) is used and the module is not async.
  """
  use ExUnit.Case, async: false

  alias PrismaticWeb.CzechLegal.Clients.InfoSoud

  doctest InfoSoud

  @moduletag :czech_legal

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

  # Without this, the `refute_received` below could pass because the adapter
  # never sees anything.
  test "positive control: a Req request in this process reaches the reporting adapter" do
    assert {:ok, %Req.Response{status: 599}} = Req.get("https://infosoud.justice.cz/InfoSoud")
    assert_received {:request, "infosoud.justice.cz"}
  end

  describe "every lookup is :not_implemented and sends no request" do
    test "search_by_ico/1" do
      assert InfoSoud.search_by_ico("25725882") == {:error, :not_implemented}
      refute_received {:request, _host}
    end

    test "search_by_person/1" do
      assert InfoSoud.search_by_person(first_name: "Jan", last_name: "Novák") ==
               {:error, :not_implemented}

      refute_received {:request, _host}
    end

    test "search_court_proceedings/1" do
      assert InfoSoud.search_court_proceedings(%{ico: "25725882", case_type: :civil}) ==
               {:error, :not_implemented}

      refute_received {:request, _host}
    end

    test "get_hearing_schedule/1" do
      assert InfoSoud.get_hearing_schedule(%{court: "Obvodní soud pro Prahu 1"}) ==
               {:error, :not_implemented}

      refute_received {:request, _host}
    end

    test "get_case_details/2" do
      assert InfoSoud.get_case_details("1 C 123/2023", "Obvodní soud pro Prahu 1") ==
               {:error, :not_implemented}

      refute_received {:request, _host}
    end

    test "fetch/3 for a company and a person" do
      assert InfoSoud.fetch("25725882", :company) == {:error, :not_implemented}
      assert InfoSoud.fetch("Jan Novák", :person) == {:error, :not_implemented}
      refute_received {:request, _host}
    end

    test "health_check/0 does not report the client as available" do
      health = InfoSoud.health_check()

      assert health.status == :not_implemented
      assert health.available == false
      refute_received {:request, _host}
    end
  end

  describe "arguments of the wrong shape" do
    test "are :invalid_params" do
      for result <- [
            InfoSoud.search_by_ico(nil),
            InfoSoud.search_by_ico(123),
            InfoSoud.search_by_person(first_name: "Jan"),
            InfoSoud.search_by_person(nil),
            InfoSoud.search_court_proceedings("invalid"),
            InfoSoud.get_hearing_schedule(nil),
            InfoSoud.get_case_details(nil, "court"),
            InfoSoud.get_case_details("case", nil),
            InfoSoud.fetch("Novák", :person)
          ] do
        assert result == {:error, :invalid_params}
      end
    end

    test "an unsupported entity type is an error, not an {:ok, note}" do
      assert InfoSoud.fetch("123", :unknown) == {:error, :unsupported_entity_type}
    end
  end

  test "no public function answers {:ok, _}" do
    results = [
      InfoSoud.search_by_ico("25725882"),
      InfoSoud.search_by_person(first_name: "Jan", last_name: "Novák"),
      InfoSoud.search_court_proceedings(%{}),
      InfoSoud.get_hearing_schedule(%{}),
      InfoSoud.get_case_details("1 C 123/2023", "OS Praha 1"),
      InfoSoud.fetch("25725882", :company),
      InfoSoud.fetch("Jan Novák", :person),
      InfoSoud.fetch("x", :unknown)
    ]

    refute Enum.any?(results, &match?({:ok, _}, &1))
  end
end

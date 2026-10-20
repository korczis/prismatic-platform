defmodule PrismaticWeb.Contexts.CzechLegalIntelligenceSourcesTest do
  @moduledoc """
  Regression for GitLab #2124 through the source step of an investigation:
  `CzechLegalIntelligence.collect_company_sources/2` and
  `collect_person_sources/1`, the part of `investigate_company/2` and
  `investigate_person/1` after the report is created.

  Before the change that step could not run: both investigations read their
  keyword opts with `Map.get/2` (BadMapError), the InfoSoud task matched
  `{:ok, data} =` on a client that answers `{:error, :not_implemented}`
  (MatchError in a linked task), and the completeness count called
  `Map.has_key?/2` on list values (BadMapError).

  Every `Req` call is answered `599` by an adapter installed through
  `Req.default_options/1` (global, so the module is not async). The source
  clients that reach the network (Ares, Cuzk, JusticeCz) call `Req.get/2`
  and fall back to `:httpc` only when `Req` is not loaded; Rzp and Isir make
  no request. Each test drains what the adapter saw for its own source
  tasks and checks it: ARES or ČÚZK is among the hosts (positive control
  that the clients go through the adapter), and every host is one of
  `@source_hosts`. Every other request is answered 599 as well.
  """
  use ExUnit.Case, async: false

  alias PrismaticWeb.Contexts.CzechLegalIntelligence

  @moduletag :czech_legal

  @source_hosts ["ares.gov.cz", "or.justice.cz", "nahlizenidokn.cuzk.cz"]

  setup do
    test = self()
    previous = Req.default_options()

    Req.default_options(
      Keyword.put(previous, :adapter, fn request ->
        # The adapter is global, so background processes of the running
        # application reach it too; only requests made for this test (its
        # source tasks carry it in `$callers`) are reported.
        if test in [self() | Process.get(:"$callers", [])] do
          send(test, {:request, request.url.host})
        end

        {request, Req.Response.new(status: 599, body: "")}
      end)
    )

    on_exit(fn -> Req.default_options(previous) end)
    :ok
  end

  defp requested_hosts(acc \\ []) do
    receive do
      {:request, host} -> requested_hosts([host | acc])
    after
      0 -> Enum.uniq(acc)
    end
  end

  defp assert_only_source_hosts(hosts) do
    assert hosts -- @source_hosts == [], "unexpected hosts: #{inspect(hosts -- @source_hosts)}"
    refute "infosoud.justice.cz" in hosts
  end

  test "a company's sources run and its proceedings are not checked" do
    consolidated =
      CzechLegalIntelligence.collect_company_sources("25725882", include_properties: false)

    assert consolidated.legal_proceedings == %{status: :not_checked, error: :not_implemented}
    assert is_float(consolidated.data_completeness)
    assert CzechLegalIntelligence.assess_company_risk(consolidated).legal_risk == :not_assessed

    hosts = requested_hosts()
    assert "ares.gov.cz" in hosts
    assert_only_source_hosts(hosts)
  end

  # Cuzk answers {:error, :api_error} to the 599; the bare `{:ok, data} =`
  # match raised MatchError in the linked task, and ensure_list/1 would have
  # turned the failure into "no properties".
  test "a failed property source is its error, not an empty list" do
    consolidated = CzechLegalIntelligence.collect_company_sources("25725882", [])

    assert %{error: _reason} = consolidated.properties
    assert consolidated.legal_proceedings == %{status: :not_checked, error: :not_implemented}

    hosts = requested_hosts()
    assert "nahlizenidokn.cuzk.cz" in hosts
    assert_only_source_hosts(hosts)
  end

  # What comprehensive_investigation/1 and the finished event do with the
  # consolidated map: none of it may raise on an unread source, and none of
  # it may read one as data.
  test "the consumers of a consolidated map take unread sources" do
    consolidated = CzechLegalIntelligence.collect_company_sources("25725882", [])

    assert %{error: _reason} = consolidated.properties
    assert %{status: :not_checked} = consolidated.legal_proceedings

    assert CzechLegalIntelligence.discover_related_entities(consolidated).co_owners == []
    assert CzechLegalIntelligence.assess_company_risk(consolidated).legal_risk == :not_assessed

    # Under the 599 adapter only RŽP and ISIR answer (they make no request);
    # ARES, Justice.cz, ČÚZK and InfoSoud are unread.
    assert CzechLegalIntelligence.count_sources_processed(consolidated) == 2

    assert_only_source_hosts(requested_hosts())
  end

  # investigate_property/1 completes or fails its started report through
  # these; a missing one would raise UndefinedFunctionError on that path.
  test "the report functions of the property path exist" do
    assert Code.ensure_loaded?(PrismaticWeb.Contexts.Osint)
    assert function_exported?(PrismaticWeb.Contexts.Osint, :complete_investigation, 2)
    assert function_exported?(PrismaticWeb.Contexts.Osint, :fail_investigation, 2)
  end

  test "a person's sources run and their proceedings are not checked" do
    consolidated =
      CzechLegalIntelligence.collect_person_sources(
        first_name: "Jan",
        last_name: "Novák",
        include_properties: false
      )

    assert consolidated.legal_proceedings == %{status: :not_checked, error: :not_implemented}
    assert consolidated.person.last_name == "Novák"
    assert is_float(consolidated.data_completeness)
    assert_only_source_hosts(requested_hosts())
  end

  # Positive control: an investigation that leaves InfoSoud out gets another
  # reason, so the :not_implemented above comes from the InfoSoud task. Left
  # out is not "no proceedings" either.
  test "proceedings left out are not checked, not an empty list" do
    consolidated =
      CzechLegalIntelligence.collect_company_sources("25725882",
        include_properties: false,
        include_proceedings: false
      )

    assert consolidated.legal_proceedings == %{status: :not_checked, error: :not_requested}
    assert consolidated.properties == %{status: :not_checked, error: :not_requested}
    assert CzechLegalIntelligence.assess_company_risk(consolidated).legal_risk == :not_assessed
    assert_only_source_hosts(requested_hosts())
  end
end

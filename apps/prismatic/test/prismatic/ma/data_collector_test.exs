defmodule Prismatic.MA.DataCollectorTest do
  @moduledoc """
  `DataCollector.build_report/2` — how per-source results become a report.

  Regression for GitLab #2093: `extract_ok/2` turned every `{:error, _}` into
  `[]`, so a failed ISIR, court or enforcement fetch read as "none found" and
  the subject scored LOW risk. A source that could not be read must be
  `:unavailable`, be named, and stop the report from stating a risk level.
  """
  use ExUnit.Case, async: true

  alias Prismatic.MA.DataCollector
  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister.Parser

  @subject %{name: "REDACTED a.s.", ico: "25725882", confidence: 1.0}

  defp register_source do
    {:ok, [hit]} = Parser.parse_search_results(Fixtures.html("search_ico_25725882.html"))
    {:ok, extract} = Parser.parse_extract(Fixtures.html("extract_platny_515574.html"))
    {:ok, %{hit: hit, extract: extract, extract_error: nil}}
  end

  defp sources(overrides) do
    Map.merge(
      %{
        commercial_register: register_source(),
        isir: {:ok, []},
        court_cases: {:ok, [%{case_number: "5 C 1/2024"}]},
        executors: {:ok, [%{case_number: "EX 1/2024"}]}
      },
      Map.new(overrides)
    )
  end

  describe "a source that failed is unknown, not clean" do
    test "an ISIR error is :unavailable with its reason, and contributes no records" do
      report = DataCollector.build_report(@subject, sources(isir: {:error, {:api_error, 500}}))

      assert report.sources.isir == %{
               status: :unavailable,
               records: [],
               error: "{:api_error, 500}"
             }

      assert report.legal.insolvencies == []
      assert :isir in report.risk.unavailable_sources
    end

    test "the risk level is :incomplete instead of :low" do
      clean = sources([])
      assert DataCollector.build_report(@subject, clean).risk.risk_level == :low

      for failed <- [:isir, :court_cases, :executors] do
        report = DataCollector.build_report(@subject, Map.put(clean, failed, {:error, :timeout}))

        assert report.risk.risk_level == :incomplete
        assert report.risk.unavailable_sources == [failed]
      end
    end

    test "a red flag names every source that was not checked" do
      report =
        DataCollector.build_report(
          @subject,
          sources(isir: {:error, :timeout}, executors: {:error, {:http_error, 404}})
        )

      assert "Not checked — source unavailable: ISIR (insolvency register), Enforcement proceedings" in report.red_flags
    end

    test "findings from the sources that did answer still count, and :high stays :high" do
      report =
        DataCollector.build_report(
          @subject,
          sources(
            isir: {:ok, [%{case_number: "INS 1/2024"}, %{case_number: "INS 2/2024"}]},
            court_cases: {:error, :timeout}
          )
        )

      assert report.risk.legal == 70
      assert report.risk.legal_sources_read == [:isir, :executors]
      assert report.risk.risk_level == :high
      assert report.risk.unavailable_sources == [:court_cases]
    end

    test "a source that was never collected is unavailable too" do
      report = DataCollector.build_report(@subject, %{commercial_register: register_source()})

      assert report.risk.unavailable_sources == [:isir, :court_cases, :executors]
      assert report.sources.isir.error == ":not_collected"
    end

    test "a crashed or oddly shaped source result is unavailable" do
      report =
        DataCollector.build_report(
          @subject,
          sources(
            isir: {:error, {:source_crashed, "ArgumentError: boom"}},
            court_cases: :garbage
          )
        )

      assert report.sources.isir.status == :unavailable
      assert report.sources.isir.error =~ "boom"
      assert report.sources.court_cases.status == :unavailable
    end
  end

  describe "sources whose empty answer proves nothing" do
    test "an empty court or enforcement answer is recorded as not verified" do
      report =
        DataCollector.build_report(
          @subject,
          sources(court_cases: {:ok, []}, executors: {:ok, []})
        )

      for source <- [:court_cases, :executors] do
        assert %{status: :unavailable, records: [], error: "no verified result" <> _} =
                 report.sources[source]
      end

      assert report.risk.risk_level == :incomplete
    end

    test "records from those sources pass through" do
      report = DataCollector.build_report(@subject, sources([]))

      assert report.sources.court_cases.status == :ok
      assert report.legal.cases == [%{case_number: "5 C 1/2024"}]
      assert report.legal.enforcement == [%{case_number: "EX 1/2024"}]
    end

    test "an empty ISIR answer (a client with a verified parser) is a clean result" do
      report = DataCollector.build_report(@subject, sources(isir: {:ok, []}))

      assert report.sources.isir == %{status: :ok, records: [], error: nil}
      assert report.risk.unavailable_sources == []
      assert report.risk.risk_level == :low
    end
  end

  describe "the subject is built from what the register returned" do
    test "search hit and extract fill the company record" do
      report = DataCollector.build_report(@subject, sources([]))

      assert report.subject.legal_form == "Akciová společnost"
      assert report.subject.address == "Havlíčkova 1030/1, Nové Město, 110 00 Praha 1"

      assert report.subject.registration == %{
               registry: "OR",
               court: "Městský soud v Praze",
               file_number: "B 29579",
               since: ~D[1999-01-07],
               subjekt_id: "515574",
               state: nil
             }

      assert report.subject.officers == [
               %{name: "Ing. KAREL SMYŠLENÝ", role: "Člen správní rady", since: ~D[2025-03-12]}
             ]

      assert report.subject.owners == [%{name: "RPP Holding a. s.", ico: "07375603", share: nil}]
      assert report.sources.commercial_register.status == :ok
    end

    test "an unreadable register leaves every field nil instead of a default" do
      report =
        DataCollector.build_report(
          @subject,
          sources(commercial_register: {:error, {:http_error, 500}})
        )

      assert report.sources.commercial_register.status == :unavailable
      assert report.subject.name == "REDACTED a.s."
      assert report.subject.legal_form == nil
      assert report.subject.address == nil
      assert report.subject.registration.court == nil
      assert report.subject.officers == []
      assert report.subject.owners == []
    end

    test "a hit whose extract could not be read is :partial and keeps the hit's data" do
      {:ok, %{hit: hit}} = register_source()

      report =
        DataCollector.build_report(
          @subject,
          sources(
            commercial_register:
              {:ok, %{hit: hit, extract: nil, extract_error: {:http_error, 503}}}
          )
        )

      assert report.sources.commercial_register.status == :partial
      assert report.sources.commercial_register.error =~ "{:http_error, 503}"
      assert report.subject.address == "Havlíčkova 1030/1, Nové Město, 110 00 Praha 1"
      assert report.subject.legal_form == nil
    end
  end

  describe "the commercial register counts like any other source (regression)" do
    test "an unread register makes the report incomplete and raises a red flag" do
      for reason <- [:timeout, {:http_error, 500}, {:unexpected_page, :no_result_container}] do
        report =
          DataCollector.build_report(@subject, sources(commercial_register: {:error, reason}))

        assert report.risk.unavailable_sources == [:commercial_register]
        assert report.risk.risk_level == :incomplete
        assert "Not checked — source unavailable: Commercial Register" in report.red_flags
      end
    end

    test "a subject whose extract was not read is incomplete, and says so" do
      {:ok, %{hit: hit}} = register_source()

      report =
        DataCollector.build_report(
          @subject,
          sources(commercial_register: {:ok, %{hit: hit, extract: nil, extract_error: :timeout}})
        )

      assert report.risk.partial_sources == [:commercial_register]
      assert report.risk.unavailable_sources == []
      assert report.risk.risk_level == :incomplete

      assert "Commercial Register extract not read — legal form, officers and owners unknown" in report.red_flags
    end

    test "a struck-off subject raises a red flag, from the hit or from the resolver" do
      {:ok, [struck_off]} =
        Parser.parse_search_results(Fixtures.html("search_ico_28194306_struck_off.html"))

      flag = "Subject is struck off the Commercial Register (Vymazáno)"

      from_hit =
        DataCollector.build_report(
          %{name: "FH INVEST SE", ico: "28194306", confidence: 1.0},
          sources(
            commercial_register: {:ok, %{hit: struck_off, extract: nil, extract_error: nil}}
          )
        )

      assert flag in from_hit.red_flags
      assert from_hit.subject.registration.state == "Vymazáno"

      from_resolver =
        DataCollector.build_report(Map.put(@subject, :struck_off, true), sources([]))

      assert flag in from_resolver.red_flags
      refute flag in DataCollector.build_report(@subject, sources([])).red_flags
    end

    test "an IČO the register does not list raises a red flag" do
      report =
        DataCollector.build_report(
          @subject,
          sources(commercial_register: {:ok, %{hit: nil, extract: nil, extract_error: nil}})
        )

      assert "The Commercial Register lists no subject for IČO 25725882" in report.red_flags
    end
  end

  describe "only what is computed is scored (regression)" do
    test "there is no corporate or composite score" do
      risk = DataCollector.build_report(@subject, sources([])).risk

      refute Map.has_key?(risk, :corporate)
      refute Map.has_key?(risk, :composite)

      assert Map.keys(risk) |> Enum.sort() ==
               [:legal, :legal_sources_read, :partial_sources, :risk_level, :unavailable_sources]
    end

    test "the legal score is nil when no legal source was read" do
      report =
        DataCollector.build_report(
          @subject,
          sources(isir: {:error, :timeout}, court_cases: {:error, :timeout}, executors: {:ok, []})
        )

      assert report.risk.legal == nil
      assert report.risk.legal_sources_read == []
      assert report.risk.risk_level == :incomplete
    end
  end

  describe "a legal source that returned a cut-off list is :partial (regression)" do
    test "its records count, and the report is incomplete and says why" do
      records = for n <- 1..2, do: %{case_number: "INS #{n}/2024"}
      reason = "ISIR states 60 debtors and returned only the first 50"

      report =
        DataCollector.build_report(
          @subject,
          sources(
            isir: {:partial, records, reason},
            court_cases: {:ok, [%{}]},
            executors: {:ok, []}
          )
        )

      assert report.sources.isir == %{status: :partial, records: records, error: reason}
      assert report.legal.insolvencies == records
      assert :isir in report.risk.partial_sources
      assert :isir in report.risk.legal_sources_read
      assert report.risk.legal == 65
      assert report.risk.risk_level == :high

      low =
        DataCollector.build_report(
          @subject,
          sources(isir: {:partial, [], reason})
        )

      assert low.risk.partial_sources == [:isir]
      assert low.risk.risk_level == :incomplete
    end
  end
end

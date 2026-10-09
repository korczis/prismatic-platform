defmodule Prismatic.MA.Reports.ReportGeneratorTest do
  @moduledoc """
  The Markdown/JSON report built from `DataCollector` output.

  Regressions (GitLab #2093):

    * a source that could not be read rendered as "No ... found." — it must
      render as NOT CHECKED and the conclusion must not state a risk level;
    * `save/2` raised `Protocol.UndefinedError` while encoding the report
      (tuples in `sources`, `Decimal` amounts), so no report was ever written.
  """
  use ExUnit.Case, async: true

  alias Prismatic.MA.DataCollector
  alias Prismatic.MA.Reports.ReportGenerator
  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister.Parser

  @subject %{name: "REDACTED a.s.", ico: "25725882", confidence: 1.0}

  defp report(legal_sources) do
    {:ok, [hit]} = Parser.parse_search_results(Fixtures.html("search_ico_25725882.html"))
    {:ok, extract} = Parser.parse_extract(Fixtures.html("extract_platny_515574.html"))

    DataCollector.build_report(
      @subject,
      Map.merge(
        %{commercial_register: {:ok, %{hit: hit, extract: extract, extract_error: nil}}},
        Map.new(legal_sources)
      )
    )
  end

  describe "generate/1" do
    test "an unreadable source is NOT CHECKED, never \"none found\"" do
      {:ok, markdown} =
        report(
          isir: {:error, {:api_error, 500}},
          court_cases: {:error, :timeout},
          executors: {:error, {:http_error, 404}}
        )
        |> ReportGenerator.generate()

      refute markdown =~ "No insolvency proceedings found."
      refute markdown =~ "No court cases found."
      refute markdown =~ "No enforcement proceedings found."

      assert length(String.split(markdown, "**NOT CHECKED.**")) == 4
      assert markdown =~ "The source could not be read ({:api_error, 500})"
      assert markdown =~ "**Overall Risk Level:** INCOMPLETE"
      assert markdown =~ "**ASSESSMENT INCOMPLETE:**"
      refute markdown =~ "**LOW RISK:**"

      assert markdown =~
               "- **ISIR (insolvency register):** ❌ NOT CHECKED — source unavailable ({:api_error, 500})"
    end

    test "sources that answered empty render as clean and the level is stated" do
      {:ok, markdown} =
        report(
          isir: {:ok, []},
          court_cases: {:ok, [%{case_number: "5 C 1/2024", type: "civil", court: "OS Praha 1"}]},
          executors: {:ok, [%{case_number: "EX 1/2024"}]}
        )
        |> ReportGenerator.generate()

      assert markdown =~ "No insolvency proceedings found."
      assert markdown =~ "- Case: 5 C 1/2024"
      refute markdown =~ "NOT CHECKED"
      assert markdown =~ "**Overall Risk Level:** LOW"
      assert markdown =~ "**Legal Risk Score:** 15/100"
      assert markdown =~ "**LOW LEGAL-RISK SCORE, WITH RED FLAGS:**"
      refute markdown =~ "**LOW RISK:**"
    end

    test "the corporate section carries what the register returned" do
      {:ok, markdown} =
        report(isir: {:ok, []}, court_cases: {:error, :timeout}, executors: {:error, :timeout})
        |> ReportGenerator.generate()

      assert markdown =~ "**Legal Form:** Akciová společnost"
      assert markdown =~ "- **Court:** Městský soud v Praze"
      assert markdown =~ "- **File Number:** B 29579"
      assert markdown =~ "- **Registered Since:** 1999-01-07"
      assert markdown =~ "| Ing. KAREL SMYŠLENÝ | Člen správní rady | 2025-03-12 |"
      assert markdown =~ "| RPP Holding a. s. | N/A |"
    end
  end

  describe "save/2" do
    @tag :tmp_dir
    test "writes Markdown, JSON and per-source files for a report with Decimal amounts",
         %{tmp_dir: tmp_dir} do
      data = report(isir: {:ok, []}, court_cases: {:error, :timeout}, executors: {:ok, []})

      assert {:ok, %{markdown_path: md_path, report_dir: dir}} =
               ReportGenerator.save(data, tmp_dir)

      assert File.read!(md_path) =~ "REDACTED a.s."

      json = dir |> Path.join("report.json") |> File.read!() |> Jason.decode!()
      assert json["risk"]["risk_level"] == "incomplete"
      assert json["risk"]["unavailable_sources"] == ["court_cases", "executors"]
      assert json["sources"]["court_cases"]["status"] == "unavailable"
      assert json["sources"]["commercial_register"]["extract"]["share_capital"] == "350000000"
      assert json["subject"]["registration"]["subjekt_id"] == "515574"

      for source <- ~w(commercial_register isir court_cases executors) do
        assert dir |> Path.join("sources/#{source}.json") |> File.read!() |> Jason.decode!()
      end

      assert dir |> Path.join("run.log") |> File.read!() =~ "court_cases: ❌ NOT CHECKED"
    end
  end

  describe "source_status/1" do
    test "spells out each state" do
      assert ReportGenerator.source_status(%{status: :ok, records: [1, 2], error: nil}) ==
               "✅ Read (2 record(s))"

      assert ReportGenerator.source_status(%{status: :unavailable, records: [], error: "timeout"}) ==
               "❌ NOT CHECKED — source unavailable (timeout)"

      assert ReportGenerator.source_status(%{status: :partial, records: [1], error: "x"}) =~
               "Partly read"

      assert ReportGenerator.source_status(nil) ==
               "❌ NOT CHECKED — no result recorded for this source"
    end
  end

  describe "nothing is rated that was not read (regression)" do
    test "there is no invented corporate score row" do
      {:ok, markdown} =
        report(isir: {:ok, []}, court_cases: {:ok, [%{}]}, executors: {:ok, [%{}]})
        |> ReportGenerator.generate()

      refute markdown =~ "| Corporate | 0 | LOW |"
      refute markdown =~ "Composite"

      assert markdown =~
               "| Corporate (Commercial Register) | READ | not scored | facts collected, no score |"

      assert markdown =~
               "| Legal (insolvency, courts, enforcement) | 3 of 3 read | 15/100 | LOW |"
    end

    test "a category none of whose sources was read is NOT ASSESSED" do
      data =
        DataCollector.build_report(@subject, %{
          commercial_register: {:error, :timeout},
          isir: {:error, :timeout},
          court_cases: {:error, :timeout},
          executors: {:error, :timeout}
        })

      {:ok, markdown} = ReportGenerator.generate(data)

      assert markdown =~
               "| Corporate (Commercial Register) | NOT READ | not scored | NOT ASSESSED |"

      assert markdown =~
               "| Legal (insolvency, courts, enforcement) | 0 of 3 read | NOT ASSESSED | NOT ASSESSED |"

      assert markdown =~ "**Legal Risk Score:** NOT ASSESSED"
      refute markdown =~ "| LOW |"
    end

    test "a legal score from only some sources is a lower bound" do
      {:ok, markdown} =
        report(isir: {:ok, []}, court_cases: {:error, :timeout}, executors: {:ok, [%{}]})
        |> ReportGenerator.generate()

      assert markdown =~
               "| 2 of 3 read | at least 10/100 (lower bound, 2 of 3 legal sources read) | at least LOW |"
    end

    test "all sources read and no finding is the only plain LOW RISK conclusion" do
      data = report(isir: {:ok, []}, court_cases: {:ok, [%{}]}, executors: {:ok, [%{}]})
      clean = %{data | red_flags: []}

      {:ok, markdown} = ReportGenerator.generate(clean)
      assert markdown =~ "**LOW RISK:** Every source was read and none returned a finding."
    end

    test "an unread or partly read commercial register is spelled out in the conclusion" do
      {:ok, [hit]} = Parser.parse_search_results(Fixtures.html("search_ico_25725882.html"))

      data =
        DataCollector.build_report(@subject, %{
          commercial_register: {:ok, %{hit: hit, extract: nil, extract_error: :timeout}},
          isir: {:ok, []},
          court_cases: {:ok, [%{}]},
          executors: {:ok, [%{}]}
        })

      {:ok, markdown} = ReportGenerator.generate(data)

      assert markdown =~
               "| Corporate (Commercial Register) | PARTLY READ | not scored | NOT ASSESSED |"

      assert markdown =~
               "**ASSESSMENT INCOMPLETE:** Not every source was read — partly read: Commercial Register."

      refute markdown =~ "**LOW RISK:**"
    end
  end

  describe "a report without source results fails closed (regression)" do
    test "unavailable_notice/1 is nil only for a source that answered" do
      assert ReportGenerator.unavailable_notice(%{status: :ok, records: [], error: nil}) == nil

      for missing <- [nil, %{}, :garbage, %{status: :partial}] do
        assert ReportGenerator.unavailable_notice(missing) =~ "**NOT CHECKED.**"
      end
    end

    test "a report map with no `sources` entries renders NOT CHECKED, not \"none found\"" do
      data = report(isir: {:ok, []}, court_cases: {:ok, [%{}]}, executors: {:ok, [%{}]})

      {:ok, markdown} = ReportGenerator.generate(%{data | sources: %{}})

      assert length(String.split(markdown, "**NOT CHECKED.** The report data holds no result")) ==
               4

      refute markdown =~ "No insolvency proceedings found."
      refute markdown =~ "No court cases found."
      refute markdown =~ "No enforcement proceedings found."
    end
  end

  describe "a partly read legal source (regression)" do
    test "the section shows the records and says they are not all of them" do
      reason = "ISIR states 60 debtors and returned only the first 50"

      {:ok, markdown} =
        report(
          isir: {:partial, [%{case_number: "INS 1/2024", status: "Prohlášený konkurs"}], reason},
          court_cases: {:ok, [%{}]},
          executors: {:ok, [%{}]}
        )
        |> ReportGenerator.generate()

      assert markdown =~ "**PARTLY READ.** #{reason}. The records below are not all of them"
      assert markdown =~ "- Case: INS 1/2024"
      assert markdown =~ "**Partly read:** ISIR (insolvency register)."
      assert markdown =~ "at least 45/100 (lower bound, a legal source returned a cut-off list)"
      assert markdown =~ "**ASSESSMENT INCOMPLETE:**"
      refute markdown =~ "No insolvency proceedings found."
    end

    test "partial_notice/1 is nil for anything but a partial result" do
      assert ReportGenerator.partial_notice(%{status: :ok, records: [], error: nil}) == nil
      assert ReportGenerator.partial_notice(nil) == nil
    end
  end
end

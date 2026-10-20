defmodule PrismaticCer.ReportBuilderNotCheckedTest do
  @moduledoc """
  Regression tests for GitLab #2105: the corporate DD report counted court cases and
  executions from `legal_issues`, so a source that was never read printed
  "Celkem pripadu 0" and "Zadne soudni pripady nenalezeny", and the HR screening report
  printed "Zadne soudni pripad nalezy". A source listed in `sources_not_checked` now renders
  as NEPROVERENO with no count.

  `ReportBuilder.generate/3` writes the report under `File.cwd!()/priv/reports`; each test
  runs it inside its own temporary directory so the run leaves the tree as it found it.
  """
  use ExUnit.Case, async: false

  alias PrismaticCer.ReportBuilder
  alias PrismaticCer.Vetting

  setup do
    dir = Path.join(System.tmp_dir!(), "report_not_checked_#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    %{dir: dir}
  end

  defp generate_html(product_type, data, dir) do
    File.cd!(dir, fn -> ReportBuilder.generate(product_type, data, format: :html) end)
  end

  defp vetting_result(overrides) do
    Map.merge(
      %{
        company_name: "Testovaci Spolecnost s.r.o.",
        ico: "12345678",
        company_info: %{legal_form: "s.r.o.", status: "AKTIVNI"},
        beneficial_owners: [],
        financial_health: %{},
        legal_issues: [],
        risk_score: 0.05,
        risk_level: :minimal,
        compliant: false,
        review_required: true,
        sources_checked: [:ares, :isir, :commercial_register],
        sources_not_checked: [:court_cases, :executors],
        metadata: %{risk_factors: %{sanctions: 0.0, tax_compliance: 0.0}}
      },
      overrides
    )
  end

  defp screening_result(overrides) do
    Map.merge(
      %{
        id: "SCR-20261018-000001",
        name: "Jana Testovaci",
        risk_score: 0.0,
        risk_level: :minimal,
        compliant: false,
        review_required: true,
        findings: [],
        sources_checked: [:isir, :ares],
        sources_not_checked: [:court_cases, :executors],
        metadata: %{mode: :minimal}
      },
      overrides
    )
  end

  defp dossier(overrides) do
    Map.merge(
      %{name: "Jan Novak", type: :person, risk_score: 0.1, risk_level: :low, findings: []},
      overrides
    )
  end

  describe "corporate DD report" do
    test "unread court and enforcement sources print NEPROVERENO, not a zero count", %{dir: dir} do
      assert {:ok, report} = generate_html(:corporate_dd, vetting_result(%{}), dir)

      assert report.content =~ "Soudni pripady: NEPROVERENO"
      assert report.content =~ "Exekucni rizeni: NEPROVERENO"
      refute report.content =~ "Zadne soudni pripady nenalezeny"
      refute report.content =~ "Zadna exekucni rizeni nenalezena"
      refute report.content =~ "Celkem pripadu"
    end

    test "a result read back from the database carries the list in its metadata", %{dir: dir} do
      data =
        vetting_result(%{
          sources_not_checked: nil,
          metadata: %{"sources_not_checked" => ["court_cases", "executors"]}
        })

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Soudni pripady: NEPROVERENO"
    end

    test "positive control: checked sources with nothing found print the count", %{dir: dir} do
      data =
        vetting_result(%{
          sources_checked: [:ares, :isir, :court_cases, :executors],
          sources_not_checked: []
        })

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Zadne soudni pripady nenalezeny"
      assert report.content =~ "Celkem pripadu"
      refute report.content =~ "NEPROVERENO"
    end
  end

  describe "insolvency (ISIR) section" do
    test "DD report: a failed ISIR lookup prints NEPROVERENO, not \"Insolvencni rizeni: NE\"",
         %{dir: dir} do
      data = vetting_result(%{sources_checked: [:ares], sources_not_checked: [:isir]})

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Insolvencni rizeni: NEPROVERENO"
      refute report.content =~ "Zadna insolvencni rizeni nenalezena"
    end

    test "HR report: a failed ISIR lookup prints NEPROVERENO", %{dir: dir} do
      data = screening_result(%{sources_checked: [:ares], sources_not_checked: [:isir]})

      assert {:ok, report} = generate_html(:hr_screening, data, dir)

      assert report.content =~ "insolvence: NEPROVERENO"
      refute report.content =~ "Zadne insolvence nalezy"
    end

    test "positive control: a read ISIR with nothing found says so", %{dir: dir} do
      assert {:ok, dd} =
               generate_html(:corporate_dd, vetting_result(%{sources_not_checked: []}), dir)

      assert {:ok, hr} =
               generate_html(:hr_screening, screening_result(%{sources_not_checked: []}), dir)

      assert dd.content =~ "Zadna insolvencni rizeni nenalezena"
      assert hr.content =~ "Zadne insolvence nalezy"
    end
  end

  describe "HR screening report" do
    test "unread court and enforcement sources print NEPROVERENO", %{dir: dir} do
      assert {:ok, report} = generate_html(:hr_screening, screening_result(%{}), dir)

      assert report.content =~ "soudni pripad: NEPROVERENO"
      assert report.content =~ "exekuce: NEPROVERENO"
      refute report.content =~ "Zadne soudni pripad nalezy"
    end

    test "positive control: checked sources with nothing found say so", %{dir: dir} do
      data = screening_result(%{sources_not_checked: []})

      assert {:ok, report} = generate_html(:hr_screening, data, dir)

      assert report.content =~ "Zadne soudni pripad nalezy"
      refute report.content =~ "NEPROVERENO"
    end
  end

  # Vetting scores an unread sanctions list or unreliable-payer register as factor 0.0, and the
  # report took the factor's presence as "checked": an unread list printed "Provereno: ANO",
  # "Nalez na sankcnich seznamech: NE" (GitLab #2105).
  describe "corporate DD report: sanctions and unreliable-payer sections" do
    test "an unread sanctions list prints NEPROVERENO, not a clean answer", %{dir: dir} do
      data = vetting_result(%{sources_not_checked: [:ofac_sanctions]})

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Sankcni seznamy: NEPROVERENO"
      refute report.content =~ "Nalez na sankcnich seznamech:</strong> NE"
    end

    test "an unread unreliable-payer register prints NEPROVERENO", %{dir: dir} do
      data = vetting_result(%{sources_not_checked: [:tax_authority_unreliable_payer]})

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Nespolehlivy platce DPH: NEPROVERENO"
      refute report.content =~ "Nespolehlivy platce DPH:</strong> NE"
    end

    test "a hit is reported even when another list was not read", %{dir: dir} do
      data =
        vetting_result(%{
          sources_not_checked: [:ofac_sanctions],
          metadata: %{risk_factors: %{sanctions: 0.95, tax_compliance: 0.0}}
        })

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "ANO - KRITICKE"
      assert report.content =~ "Provereno:</strong> NE"
    end

    # `nil > 0.5` is true in term order: a result without risk factors printed
    # "ANO - KRITICKE" for sanctions and "ANO - VYSOKE RIZIKO" for the tax register.
    test "missing risk factors are neither checked nor a hit", %{dir: dir} do
      data = vetting_result(%{sources_not_checked: [], metadata: %{}})

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      refute report.content =~ "ANO - KRITICKE"
      refute report.content =~ "ANO - VYSOKE RIZIKO"
      assert report.content =~ "Sankcni seznamy: NEPROVERENO"
    end

    test "positive control: read and clean prints checked, no hit", %{dir: dir} do
      data =
        vetting_result(%{
          sources_not_checked: nil,
          metadata: %{
            "risk_factors" => %{"sanctions" => 0.0, "tax_compliance" => 0.0},
            "sources_not_checked" => []
          }
        })

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Provereno:</strong> ANO"
      assert report.content =~ "Nalez na sankcnich seznamech:</strong> NE"
      assert report.content =~ "Nespolehlivy platce DPH:</strong> NE"
      refute report.content =~ "NEPROVERENO"
    end
  end

  describe "unread sources in the summary and the sources section" do
    test "DD and HR reports name every unread source", %{dir: dir} do
      assert {:ok, dd} = generate_html(:corporate_dd, vetting_result(%{}), dir)
      assert {:ok, hr} = generate_html(:hr_screening, screening_result(%{}), dir)

      for report <- [dd, hr] do
        assert report.content =~ "Neproverene zdroje:</strong> InfoSoud, Exekutori"
        assert report.content =~ "<h3>Neproverene zdroje</h3>"
      end
    end

    test "a result read back from the database names its string sources", %{dir: dir} do
      data =
        vetting_result(%{
          sources_not_checked: nil,
          metadata: %{
            "risk_factors" => %{"sanctions" => 0.0, "tax_compliance" => 0.0},
            "sources_not_checked" => ["court_cases", "executors"]
          }
        })

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Neproverene zdroje:</strong> InfoSoud, Exekutori"
      assert report.content =~ "<span class='source-tag'>InfoSoud</span>"
    end

    test "an unknown stored source name is escaped, not rendered as HTML", %{dir: dir} do
      data = vetting_result(%{sources_not_checked: ["<b>x</b>"]})

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "&lt;b&gt;x&lt;/b&gt;"
      refute report.content =~ "<b>x</b>"
    end

    test "positive control: nothing unread, nothing listed", %{dir: dir} do
      data = vetting_result(%{sources_not_checked: []})

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      refute report.content =~ "Neproverene zdroje"
    end
  end

  # The OSINT dossier listed legal findings by type only, so an unread court or enforcement
  # source printed "Zadne soudni pripad nalezy". `LegalEconomicRisk` names the enforcement
  # source `:executions`.
  describe "OSINT dossier legal records" do
    test "unread legal sources print NEPROVERENO", %{dir: dir} do
      data = dossier(%{sources_not_checked: [:isir, :court_cases, :executions]})

      assert {:ok, report} = generate_html(:osint_dossier, data, dir)

      assert report.content =~ "insolvence: NEPROVERENO"
      assert report.content =~ "soudni pripad: NEPROVERENO"
      assert report.content =~ "exekuce: NEPROVERENO"
      refute report.content =~ "Zadne soudni pripad nalezy"
    end

    test "positive control: read legal sources with nothing found say so", %{dir: dir} do
      assert {:ok, report} = generate_html(:osint_dossier, dossier(%{}), dir)

      assert report.content =~ "Zadne soudni pripad nalezy"
      assert report.content =~ "Zadne exekuce nalezy"
      refute report.content =~ "NEPROVERENO"
    end
  end

  # P1 on #2105: a lower depth must be judged on its own sources. Every depth runs every
  # lookup today; the report of a :standard vetting shows exactly its unread source.
  describe "vetting depth" do
    for depth <- [:basic, :standard] do
      @depth depth

      test "#{depth}: a failed court source is NEPROVERENO, the rest are checked", %{dir: dir} do
        vetting_data = %{
          insolvency: %{has_insolvency: false, proceedings: []},
          legal_status: %{active: true, in_liquidation: false},
          company_info: %{legal_form: %{code: "112"}},
          court_cases: Vetting.court_cases_from_result({:error, :not_implemented}),
          executions: Vetting.executions_from_result({:ok, []}),
          commercial_register: {:ok, %{}},
          sanctions: %{has_sanctions_hit: false, confidence: :none, requires_review: false, errors: []},
          tax_compliance: %{is_unreliable_payer: false, status: :not_listed},
          ubo_intelligence: {:ok, %{intelligence_available: false, hlidac_statu_consulted: false}},
          beneficial_owners: %{verified: true, owners: []},
          financial_health: %{capital_adequate: true},
          subsidiaries: %{subsidiaries: [], total: 0}
        }

        assert {:ok, risk} = Vetting.calculate_risk(vetting_data, @depth)
        assert risk.sources_not_checked == [:court_cases]

        data =
          vetting_result(%{
            depth: @depth,
            compliant: risk.compliant,
            review_required: risk.review_required,
            sources_checked: Vetting.sources_for_depth(@depth) -- risk.sources_not_checked,
            sources_not_checked: risk.sources_not_checked,
            metadata: %{risk_factors: risk.factors}
          })

        assert {:ok, report} = generate_html(:corporate_dd, data, dir)

        assert report.content =~ "Soudni pripady: NEPROVERENO"
        assert report.content =~ "Soulad s pozadavky CER:</strong> NE"
        refute report.content =~ "Exekucni rizeni: NEPROVERENO"
        refute report.content =~ "Sankcni seznamy: NEPROVERENO"
      end
    end
  end

  # A result read back from the database carries `sources_not_checked` in its metadata, with
  # string keys and values (or atom keys, when the metadata map was built in memory). The
  # fallback must reach every legal source, not only court cases.
  describe "metadata fallback for ISIR and executors" do
    test "DD report: string-keyed DB metadata marks ISIR and executors", %{dir: dir} do
      data =
        vetting_result(%{
          sources_not_checked: nil,
          metadata: %{
            "risk_factors" => %{"sanctions" => 0.0, "tax_compliance" => 0.0},
            "sources_not_checked" => ["isir", "executors"]
          }
        })

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Insolvencni rizeni: NEPROVERENO"
      assert report.content =~ "Exekucni rizeni: NEPROVERENO"
      refute report.content =~ "Zadna insolvencni rizeni nenalezena"
      # positive control: the court source, read, keeps its count
      refute report.content =~ "Soudni pripady: NEPROVERENO"
      assert report.content =~ "Celkem pripadu"
    end

    test "HR report: string-keyed DB metadata marks ISIR and executors", %{dir: dir} do
      data =
        screening_result(%{
          sources_not_checked: nil,
          metadata: %{"sources_not_checked" => ["isir", "executors"]}
        })

      assert {:ok, report} = generate_html(:hr_screening, data, dir)

      assert report.content =~ "insolvence: NEPROVERENO"
      assert report.content =~ "exekuce: NEPROVERENO"
      refute report.content =~ "Zadne insolvence nalezy"
      refute report.content =~ "Zadne exekuce nalezy"
      # positive control: the court source, read, says it found nothing
      assert report.content =~ "Zadne soudni pripad nalezy"
    end

    test "atom-keyed metadata marks ISIR and executors in both reports", %{dir: dir} do
      dd =
        vetting_result(%{
          sources_not_checked: nil,
          metadata: %{
            risk_factors: %{sanctions: 0.0, tax_compliance: 0.0},
            sources_not_checked: [:isir, :executors]
          }
        })

      hr =
        screening_result(%{
          sources_not_checked: nil,
          metadata: %{sources_not_checked: [:isir, :executors]}
        })

      assert {:ok, dd_report} = generate_html(:corporate_dd, dd, dir)
      assert {:ok, hr_report} = generate_html(:hr_screening, hr, dir)

      assert dd_report.content =~ "Insolvencni rizeni: NEPROVERENO"
      assert dd_report.content =~ "Exekucni rizeni: NEPROVERENO"
      assert hr_report.content =~ "insolvence: NEPROVERENO"
      assert hr_report.content =~ "exekuce: NEPROVERENO"
    end
  end

  describe "sanctions and unreliable-payer sections when unread" do
    for list <- [:eu_sanctions, :ofac_sanctions, :un_sanctions] do
      @list list

      test "#{list} alone unread prints the sanctions section NEPROVERENO", %{dir: dir} do
        data = vetting_result(%{sources_not_checked: [@list]})

        assert {:ok, report} = generate_html(:corporate_dd, data, dir)

        assert report.content =~ "Sankcni seznamy: NEPROVERENO"
        refute report.content =~ "Nalez na sankcnich seznamech:</strong> NE"
        # positive control: the read unreliable-payer register stays a clean answer
        assert report.content =~ "Nespolehlivy platce DPH:</strong> NE"
      end
    end

    test "a result read back from the database marks both sections", %{dir: dir} do
      data =
        vetting_result(%{
          sources_not_checked: nil,
          metadata: %{
            "risk_factors" => %{"sanctions" => 0.0, "tax_compliance" => 0.0},
            "sources_not_checked" => ["un_sanctions", "tax_authority_unreliable_payer"]
          }
        })

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Sankcni seznamy: NEPROVERENO"
      assert report.content =~ "Nespolehlivy platce DPH: NEPROVERENO"
      refute report.content =~ "Provereno:</strong> ANO"
    end

    # End to end: the risk Vetting computes for a failed sanctions list and a failed register
    # lookup, rendered by the report.
    test "a vetting whose sanctions list and register failed renders both unread", %{dir: dir} do
      vetting_data = %{
        insolvency: %{has_insolvency: false, proceedings: []},
        legal_status: %{active: true, in_liquidation: false},
        company_info: %{legal_form: %{code: "112"}},
        court_cases: Vetting.court_cases_from_result({:ok, []}),
        executions: Vetting.executions_from_result({:ok, []}),
        commercial_register: {:ok, %{company_id: "1"}},
        sanctions: %{
          has_sanctions_hit: false,
          confidence: :none,
          requires_review: false,
          errors: [{:eu_consolidated, {:http_error, 503}}]
        },
        tax_compliance: Vetting.tax_compliance_from_result({:error, :timeout}),
        # An s.r.o.: Hlídač státu is not consulted, and the score-only lookups answered (#2120).
        ubo_intelligence: {:ok, %{intelligence_available: false, hlidac_statu_consulted: false}},
        beneficial_owners: %{verified: true, owners: []},
        financial_health: %{capital_adequate: true},
        subsidiaries: %{subsidiaries: [], total: 0}
      }

      assert {:ok, risk} = Vetting.calculate_risk(vetting_data, :comprehensive)
      assert risk.sources_not_checked == [:eu_sanctions, :tax_authority_unreliable_payer]

      data =
        vetting_result(%{
          compliant: risk.compliant,
          review_required: risk.review_required,
          sources_checked: Vetting.sources_for_depth(:comprehensive) -- risk.sources_not_checked,
          sources_not_checked: risk.sources_not_checked,
          metadata: %{risk_factors: risk.factors}
        })

      assert {:ok, report} = generate_html(:corporate_dd, data, dir)

      assert report.content =~ "Sankcni seznamy: NEPROVERENO"
      assert report.content =~ "Nespolehlivy platce DPH: NEPROVERENO"
      assert report.content =~ "Soulad s pozadavky CER:</strong> NE"
      refute report.content =~ "Soudni pripady: NEPROVERENO"
    end
  end

  # `:json` wraps the rendered HTML, so a JSON consumer sees the same NEPROVERENO text and
  # never the normalized `:not_checked` / `nil` values. `:pdf` prints the same HTML through
  # ChromicPDF, which is not started offline.
  describe "JSON output" do
    test "carries only the rendered HTML, with unread sources NEPROVERENO", %{dir: dir} do
      data = vetting_result(%{sources_not_checked: [:court_cases, :ofac_sanctions]})

      assert {:ok, report} =
               File.cd!(dir, fn ->
                 ReportBuilder.generate(:corporate_dd, data, format: :json)
               end)

      assert %{"html" => html} = decoded = Jason.decode!(report.content)
      assert Map.keys(decoded) == ["html"]
      assert html =~ "Soudni pripady: NEPROVERENO"
      assert html =~ "Sankcni seznamy: NEPROVERENO"
      refute html =~ "not_checked"
    end
  end
end

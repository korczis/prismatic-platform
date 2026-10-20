defmodule PrismaticCer.OSINT.SupplierRiskUncheckedSourcesTest do
  @moduledoc """
  Regression tests for GitLab #2105: company verification ignored a court-cases adapter
  error and still marked the company `:verified`, `check_company_court_cases/1` rescued an
  `ArgumentError` into `{:ok, []}`, and the profile listed `:court_cases` as checked.

  Owner decision on #2105 (2026-10-18): an unreadable court source is reported as not
  checked and makes the supplier-risk verdict review required. The same holds for ISIR, the
  ARES company lookup and the two discovery searches; a skipped affiliation was not checked.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.OSINT.SupplierRisk

  defp affiliation do
    %{
      company_name: "ACME s.r.o.",
      ico: "12345678",
      role: "jednatel",
      role_type: :jednatel,
      company_status: :unknown,
      company_risk_level: :unknown,
      risk_factors: [],
      verification_status: :pending,
      start_date: nil,
      end_date: nil,
      source: :commercial_register
    }
  end

  describe "assess_company/4" do
    test "an unreadable court source leaves the company only partly verified" do
      assessed =
        SupplierRisk.assess_company(
          affiliation(),
          {:ok, []},
          {:error, :not_implemented},
          {:ok, %{}}
        )

      assert assessed.verification_status == :partial
      assert assessed.not_checked == [:court_cases]
      assert assessed.risk_factors == []
    end

    test "positive control: every lookup answered verifies the company" do
      assessed = SupplierRisk.assess_company(affiliation(), {:ok, []}, {:ok, []}, {:ok, %{}})

      assert assessed.verification_status == :verified
      assert assessed.not_checked == []
    end
  end

  describe "sources_not_checked/1" do
    test "collects the sources any affiliation could not read" do
      partial =
        SupplierRisk.assess_company(
          affiliation(),
          {:ok, []},
          {:error, :not_implemented},
          {:ok, %{}}
        )

      verified = SupplierRisk.assess_company(affiliation(), {:ok, []}, {:ok, []}, {:ok, %{}})

      assert SupplierRisk.sources_not_checked([verified, partial]) == [:court_cases]
      assert SupplierRisk.sources_not_checked([verified]) == []
    end

    test "an affiliation that was never assessed contributes nothing" do
      assert SupplierRisk.sources_not_checked([affiliation()]) == []
    end
  end

  describe "assess_company/4, the other lookups" do
    # An ISIR error used to be ignored, so a company in active insolvency could read as a
    # clean, verified affiliation.
    test "an ISIR error is not checked and the company only partly verified" do
      assessed =
        SupplierRisk.assess_company(affiliation(), {:error, :timeout}, {:ok, []}, {:ok, %{}})

      assert assessed.verification_status == :partial
      assert assessed.not_checked == [:isir]
      assert assessed.checked == [:court_cases, :ares]
    end

    test "a failed ARES details lookup is not checked" do
      assessed =
        SupplierRisk.assess_company(affiliation(), {:ok, []}, {:ok, []}, {:error, :timeout})

      assert assessed.not_checked == [:ares]
    end

    test "a malformed lookup result fails the company and checks nothing" do
      malformed = {:ok, [%{no_data_key: true}]}

      assessed = SupplierRisk.assess_company(affiliation(), malformed, {:ok, []}, {:ok, %{}})

      assert assessed.verification_status == :failed
      assert assessed.checked == []
      assert assessed.not_checked == [:isir, :court_cases, :ares]
    end
  end

  # GitLab #2122: ARES has no search by a person's name; the adapter answers
  # {:error, :not_publicly_searchable} without a request. The ARES discovery search must then
  # be a source that was not checked, never "no affiliations".
  describe "the ARES discovery search" do
    test "is not publicly searchable and sends no request" do
      assert SupplierRisk.ares_affiliations("Jan Novák") == {:error, :not_publicly_searchable}
    end

    test "is listed as not checked, and the register's affiliations are kept" do
      ares = SupplierRisk.ares_affiliations("Jan Novák")

      assert {:ok, [%{ico: "12345678"}], [:ares]} =
               SupplierRisk.discovery_result([ares, {:ok, [affiliation()]}])
    end

    test "positive control: two answered searches leave nothing unchecked" do
      assert {:ok, [_], []} = SupplierRisk.discovery_result([{:ok, []}, {:ok, [affiliation()]}])
    end
  end

  describe "source_accounting/2" do
    test "no affiliations: only the discovery searches were run" do
      assert SupplierRisk.source_accounting([], []) == {[:ares, :commercial_register], []}
    end

    test "failed discovery searches are not checked" do
      assert SupplierRisk.source_accounting([], [:ares, :commercial_register]) ==
               {[], [:ares, :commercial_register]}
    end

    test "a skipped affiliation leaves ISIR and court cases not checked" do
      skipped =
        Map.merge(affiliation(), %{
          verification_status: :skipped,
          checked: [],
          not_checked: [:isir, :court_cases]
        })

      assert SupplierRisk.source_accounting([skipped], []) ==
               {[:ares, :commercial_register], [:isir, :court_cases]}
    end

    test "positive control: a fully verified affiliation checks every source" do
      verified = SupplierRisk.assess_company(affiliation(), {:ok, []}, {:ok, []}, {:ok, %{}})

      assert SupplierRisk.source_accounting([verified], []) ==
               {[:ares, :commercial_register, :isir, :court_cases], []}
    end

    test "one unread lookup wins over another affiliation's answer" do
      verified = SupplierRisk.assess_company(affiliation(), {:ok, []}, {:ok, []}, {:ok, %{}})

      partial =
        SupplierRisk.assess_company(
          affiliation(),
          {:ok, []},
          {:error, :not_implemented},
          {:ok, %{}}
        )

      assert SupplierRisk.source_accounting([verified, partial], []) ==
               {[:ares, :commercial_register, :isir], [:court_cases]}
    end
  end

  describe "build_supplier_verifications/1" do
    # While the court adapter answers :not_implemented every assessed company is :partial;
    # filtering on :verified alone dropped every one of them.
    test "a partly verified company is listed with what was not checked" do
      partial =
        SupplierRisk.assess_company(affiliation(), {:ok, []}, {:error, :not_implemented}, {:ok, %{}})

      assert [%{ico: "12345678", verification_status: :partial, not_checked: [:court_cases]}] =
               SupplierRisk.build_supplier_verifications([partial])
    end

    test "skipped companies are not listed; positive control: verified ones are" do
      verified = SupplierRisk.assess_company(affiliation(), {:ok, []}, {:ok, []}, {:ok, %{}})
      skipped = %{affiliation() | verification_status: :skipped}

      assert [%{verification_status: :verified, not_checked: []}] =
               SupplierRisk.build_supplier_verifications([verified, skipped])
    end
  end

  describe "company_details/1" do
    # `Ares.get_by_ico/1` answers the record itself; reading `company.data` raised KeyError
    # for every company, which would mark every company's ARES lookup as not checked.
    test "reads the flat record Ares.get_by_ico/1 returns" do
      ares_record = %{ico: "12345678", name: "ACME s.r.o.", status: "Likvidace", legal_form: nil}

      assert {:ok, %{status: :in_liquidation}} = SupplierRisk.company_details({:ok, ares_record})
    end

    test "an ARES error stays an error" do
      assert SupplierRisk.company_details({:error, :timeout}) == {:error, :timeout}
    end
  end

  describe "Screening.supplier_risk_result/1" do
    test "a profile with unread sources is a partial supplier-risk check" do
      profile = %{company_affiliations: [], outsourcing_risks: [], sources_not_checked: [:isir]}

      assert PrismaticCer.Screening.supplier_risk_result(profile) ==
               {:partial, :osint_supplier_risk, [], {:not_checked, [:isir]}}
    end

    test "positive control: a fully read profile is a checked source" do
      profile = %{company_affiliations: [], outsourcing_risks: [], sources_not_checked: []}

      assert PrismaticCer.Screening.supplier_risk_result(profile) == {:ok, []}
    end
  end

  # The lookups ran under linked `Task.async/1` + `Task.await_many/2`: one adapter that raised
  # crashed the whole analysis instead of leaving its source not checked.
  describe "run_lookups/2" do
    test "a lookup that raises, exits or does not answer is an error, in order" do
      test_pid = self()

      answers =
        SupplierRisk.run_lookups(
          [
            fn -> {:ok, []} end,
            fn -> raise ArgumentError, "unparseable court page" end,
            fn -> exit(:adapter_down) end,
            fn ->
              send(test_pid, {:blocked, self()})
              receive do: (:never_sent -> {:ok, []})
            end
          ],
          300
        )

      assert [
               {:ok, []},
               {:error, {:exit, {%ArgumentError{}, _stack}}},
               {:error, {:exit, :adapter_down}},
               {:error, :timeout}
             ] = answers

      assert_received {:blocked, blocked}
      refute Process.alive?(blocked)
      # Shut down, not just killed with the supervisor: no monitor message is left in the
      # caller's mailbox.
      refute_receive {:DOWN, _ref, :process, ^blocked, _reason}, 200
    end

    test "a raising court lookup leaves the company partial, with court cases not checked" do
      [insolvency, court, details] =
        SupplierRisk.run_lookups(
          [fn -> {:ok, []} end, fn -> raise ArgumentError end, fn -> {:ok, %{}} end],
          5_000
        )

      assessed = SupplierRisk.assess_company(affiliation(), insolvency, court, details)

      assert assessed.verification_status == :partial
      assert assessed.not_checked == [:court_cases]
    end
  end

  # Every reader of `verification_status`: the score and `to_findings/1` keep a `:partial`
  # company; only the confidence counts it as not fully verified.
  describe "a :partial company in the score, the confidence and the findings" do
    defp risky(status) do
      Map.merge(affiliation(), %{company_risk_level: :critical, verification_status: status})
    end

    test "it counts in the score as much as a :verified one, and lowers the confidence" do
      assert {:ok, partial} = SupplierRisk.calculate_supplier_risk([risky(:partial)], [])
      assert {:ok, verified} = SupplierRisk.calculate_supplier_risk([risky(:verified)], [])

      assert partial.risk_score > 0.0
      assert partial.risk_score == verified.risk_score
      assert partial.confidence_level == 0.0
      assert verified.confidence_level == 1.0
    end

    test "to_findings/1 reports a risky :partial company" do
      profile = %{company_affiliations: [risky(:partial)], outsourcing_risks: []}

      assert [%{type: :company_affiliation_risk, severity: :critical}] =
               SupplierRisk.to_findings(profile)
    end
  end
end

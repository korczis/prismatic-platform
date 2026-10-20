defmodule PrismaticCer.VettingUncheckedSourcesTest do
  @moduledoc """
  Regression tests for GitLab #2105: supplier vetting turned an unreadable court-cases or
  enforcement source into `%{cases: [], total: 0}`, so the supplier read as having no court
  cases and no executions, kept `:court_cases`/`:executors` in `sources_checked` and stayed
  compliant.

  The adapters now answer `{:error, :not_implemented}` (Infosoud has no party-name search; no
  free enforcement register is wired). The owner decision recorded on #2105 (2026-10-18): an
  unreadable court or enforcement source makes the verdict `compliant: false` with
  `review_required: true`, and the source is reported as not checked.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Vetting

  # The smallest vetting data `Vetting.calculate_risk/2` reads: an active s.r.o. with no
  # insolvency, no sanctions, no tax listing and no ownership data, every source answered.
  defp clean_vetting_data(overrides) do
    Map.merge(
      %{
        insolvency: %{has_insolvency: false, proceedings: []},
        legal_status: %{active: true, in_liquidation: false},
        company_info: %{legal_form: %{code: "112", name: "Společnost s ručením omezeným"}},
        court_cases: Vetting.court_cases_from_result({:ok, []}),
        executions: Vetting.executions_from_result({:ok, []}),
        commercial_register: {:ok, %{}},
        sanctions: %{has_sanctions_hit: false, confidence: :none, requires_review: false, errors: []},
        tax_compliance: %{is_unreliable_payer: false, status: :not_listed},
        # The score-only lookups answered too (#2120: an absent one is not checked).
        beneficial_owners: %{verified: true, owners: []},
        financial_health: %{capital_adequate: true},
        subsidiaries: %{subsidiaries: [], total: 0},
        # An s.r.o.: UboIntelligence answers without consulting Hlídač státu (#2120).
        ubo_intelligence: {:ok, %{intelligence_available: false, hlidac_statu_consulted: false}}
      },
      overrides
    )
  end

  describe "court_cases_from_result/1 and executions_from_result/1" do
    test "an adapter error is not checked, with no count" do
      assert %{checked: false, total: nil, cases: [], error: :not_implemented} =
               Vetting.court_cases_from_result({:error, :not_implemented})

      assert %{checked: false, total: nil, executions: [], error: :not_implemented} =
               Vetting.executions_from_result({:error, :not_implemented})
    end

    test "positive control: an answer with no rows is checked with total 0" do
      assert %{checked: true, total: 0, cases: []} = Vetting.court_cases_from_result({:ok, []})

      assert %{checked: true, total: 0, executions: []} =
               Vetting.executions_from_result({:ok, []})
    end
  end

  describe "calculate_risk/2" do
    test "positive control: all sources read and clean is compliant" do
      assert {:ok, risk} = Vetting.calculate_risk(clean_vetting_data(%{}), :comprehensive)

      assert risk.compliant == true
      assert risk.review_required == false
      assert risk.sources_not_checked == []
    end

    test "unreadable court and enforcement sources make the verdict review required" do
      data =
        clean_vetting_data(%{
          court_cases: Vetting.court_cases_from_result({:error, :not_implemented}),
          executions: Vetting.executions_from_result({:error, :not_implemented})
        })

      assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)

      assert risk.compliant == false
      assert risk.review_required == true
      assert risk.sources_not_checked == [:court_cases, :executors]
    end

    test "one unreadable source is enough" do
      data =
        clean_vetting_data(%{
          executions: Vetting.executions_from_result({:error, :not_implemented})
        })

      assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)

      assert risk.compliant == false
      assert risk.sources_not_checked == [:executors]
    end

    # `total: nil` for an unread source must not score as many cases: `nil > 5` is true in
    # Erlang term order, which would give court risk 0.6 and execution risk 0.8.
    test "an unread source scores no court or execution risk" do
      data =
        clean_vetting_data(%{
          court_cases: Vetting.court_cases_from_result({:error, :not_implemented}),
          executions: Vetting.executions_from_result({:error, :not_implemented})
        })

      assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)

      assert risk.factors.court_cases == 0.0
      assert risk.factors.executions == 0.0
      refute Enum.any?(risk.priority_triggers.high_risk, &(&1.reason =~ "court cases"))
    end
  end

  describe "sources_not_checked/2" do
    test "a lookup that never answered (absent key) is not checked either" do
      data = clean_vetting_data(%{}) |> Map.drop([:court_cases, :executions])

      assert Vetting.sources_not_checked(data, :comprehensive) == [:court_cases, :executors]
    end

    test "positive control: answered lookups are checked" do
      assert Vetting.sources_not_checked(clean_vetting_data(%{}), :comprehensive) == []
    end

    # An ISIR error used to read as `has_insolvency: false` with `:isir` still listed as
    # checked, so an ISIR outage alone could give a clean, compliant vetting.
    test "an ISIR error is not checked and makes the verdict review required" do
      data =
        clean_vetting_data(%{
          insolvency: %{has_insolvency: false, proceedings: [], error: true}
        })

      assert Vetting.sources_not_checked(data, :comprehensive) == [:isir]
      assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)
      assert risk.compliant == false
      assert risk.review_required == true
    end

    test "a failed Commercial Register lookup is not checked" do
      data = clean_vetting_data(%{commercial_register: {:error, :timeout}})

      assert Vetting.sources_not_checked(data, :comprehensive) == [:commercial_register]
    end

    test "a failed sanctions list is not checked; a timed-out list marks all three" do
      one = clean_vetting_data(%{sanctions: sanctions_with(errors: [{:ofac_sdn, :http_500}])})
      unknown = clean_vetting_data(%{sanctions: sanctions_with(errors: [{:unknown, :timeout}])})

      raised =
        clean_vetting_data(%{sanctions: sanctions_with(error: %RuntimeError{message: "boom"})})

      assert Vetting.sources_not_checked(one, :comprehensive) == [:ofac_sanctions]
      assert Vetting.sources_not_checked(unknown, :comprehensive) == [:eu_sanctions, :ofac_sanctions, :un_sanctions]
      assert Vetting.sources_not_checked(raised, :comprehensive) == [:eu_sanctions, :ofac_sanctions, :un_sanctions]

      unnamed = clean_vetting_data(%{sanctions: sanctions_with(errors: [:timeout])})
      assert Vetting.sources_not_checked(unnamed, :comprehensive) == [:eu_sanctions, :ofac_sanctions, :un_sanctions]
    end

    test "a failed unreliable-payer lookup is not checked" do
      data =
        clean_vetting_data(%{
          tax_compliance: %{is_unreliable_payer: false, status: :unknown, error: :timeout}
        })

      assert Vetting.sources_not_checked(data, :comprehensive) == [:tax_authority_unreliable_payer]
    end

    test "every source whose lookup never answered is not checked" do
      assert Vetting.sources_not_checked(%{}, :comprehensive) == [
               :isir,
               :commercial_register,
               :court_cases,
               :executors,
               :eu_sanctions,
               :ofac_sanctions,
               :un_sanctions,
               :tax_authority_unreliable_payer,
               :hlidac_statu,
               :legal_status,
               :beneficial_owners,
               :financial_health,
               :subsidiaries
             ]
    end
  end

  describe "calculate_risk/2 with lookups that never answered" do
    test "absent keys are not checked and review required, never a KeyError" do
      data = %{company_info: %{legal_form: %{code: "112"}}}

      assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)

      assert risk.compliant == false
      assert risk.review_required == true
      assert :isir in risk.sources_not_checked
      assert :court_cases in risk.sources_not_checked
    end
  end

  # A depth is judged only on the lookups it runs (`lookups_for_depth/1`, which also drives
  # `gather_vetting_data/3`): a source a depth does not consult is out of scope, never unread,
  # and must not flip compliance. Today every depth runs every lookup.
  describe "per-depth scope" do
    test "every depth runs every lookup and consults every source" do
      sources = [
        :ares,
        :isir,
        :commercial_register,
        :court_cases,
        :executors,
        :eu_sanctions,
        :ofac_sanctions,
        :un_sanctions,
        :tax_authority_unreliable_payer,
        :hlidac_statu
      ]

      for depth <- [:basic, :standard, :comprehensive] do
        assert Vetting.lookups_for_depth(depth) == Vetting.lookups_for_depth(:comprehensive)
        assert Vetting.sources_for_depth(depth) == sources
      end
    end

    for depth <- [:basic, :standard] do
      @depth depth

      test "#{depth}: every in-scope source answers clean, so compliant with nothing unread" do
        assert {:ok, risk} = Vetting.calculate_risk(clean_vetting_data(%{}), @depth)

        assert risk.compliant == true
        assert risk.review_required == false
        assert risk.sources_not_checked == []

        assert Vetting.sources_for_depth(@depth) -- risk.sources_not_checked ==
                 Vetting.sources_for_depth(@depth)
      end

      test "#{depth}: an in-scope source that fails is not checked and not compliant" do
        data =
          clean_vetting_data(%{
            court_cases: Vetting.court_cases_from_result({:error, :not_implemented})
          })

        assert {:ok, risk} = Vetting.calculate_risk(data, @depth)

        assert risk.compliant == false
        assert risk.review_required == true
        assert risk.sources_not_checked == [:court_cases]
        refute :court_cases in (Vetting.sources_for_depth(@depth) -- risk.sources_not_checked)
      end
    end
  end

  describe "unread_sources/2" do
    test "a lookup out of scope is not judged: its absent key is not unread" do
      data = clean_vetting_data(%{}) |> Map.drop([:court_cases, :executions, :sanctions])

      assert Vetting.unread_sources(data, [:insolvency, :commercial_register, :tax_compliance]) ==
               []
    end

    test "positive control: the same absent keys in scope are unread" do
      data = clean_vetting_data(%{}) |> Map.drop([:court_cases, :executions, :sanctions])

      assert Vetting.unread_sources(data, [:insolvency, :court_cases, :executions]) == [
               :court_cases,
               :executors
             ]
    end
  end

  describe "answered_tasks/1" do
    # A timed-out lookup was kept as `{:error, :timeout}` and became an `:error` key.
    test "a lookup that did not answer in time is left out, never an :error key" do
      answered = Task.async(fn -> {:insolvency, %{has_insolvency: false, proceedings: []}} end)
      blocked = Task.async(fn -> receive do: (:never_sent -> {:court_cases, :late}) end)

      data = [answered, blocked] |> Task.yield_many(500) |> Vetting.answered_tasks()

      assert data == %{insolvency: %{has_insolvency: false, proceedings: []}}
      assert :court_cases in Vetting.sources_not_checked(data, :comprehensive)
    end
  end

  defp sanctions_with(fields) do
    Map.merge(
      %{has_sanctions_hit: false, confidence: :none, requires_review: false, errors: []},
      Map.new(fields)
    )
  end
end

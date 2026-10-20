defmodule PrismaticCer.VettingHlidacAndCrashedLookupsTest do
  @moduledoc """
  Regression tests for GitLab #2120, which extends the #2105 rule (an unread source is NOT
  CHECKED, never clean) to two cases supplier vetting still read as clean or did not survive:

  - Hlídač státu (`:hlidac_statu`) stayed in `sources_checked` whatever the UBO intelligence
    lookup answered, so a failed Hlídač státu query, whose criminal-records check feeds the
    "criminal conviction" condition, left the vetting compliant. A legal form for which it is
    not consulted at all is now left out of `sources_checked` without changing compliance.
  - The lookups ran under a linked `Task.async/1`, so one raising adapter took the whole
    vetting, and its caller, down. `Vetting.run_lookups/2` runs them unlinked.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Vetting

  # Every lookup answered clean, Hlídač státu set per test.
  defp vetting_data(ubo_intelligence) do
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
      ubo_intelligence: ubo_intelligence
    }
  end

  defp consulted(available) do
    {:ok,
     %{
       intelligence_available: true,
       hlidac_statu_consulted: true,
       hlidac_statu_intelligence: %{
         available: available,
         criminal_records: %{has_records: false, records: []}
       }
     }}
  end

  describe "Hlídač státu (#2120)" do
    test "consulted without an answer is not checked and makes the verdict review required" do
      data = vetting_data(consulted(false))

      assert Vetting.sources_not_checked(data, :comprehensive) == [:hlidac_statu]
      assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)
      assert risk.compliant == false
      assert risk.review_required == true
      assert risk.sources_not_consulted == []
    end

    test "a failed or missing UBO intelligence lookup leaves Hlídač státu not checked" do
      for ubo <- [{:error, :timeout}, nil] do
        data = vetting_data(ubo)

        assert Vetting.sources_not_checked(data, :comprehensive) == [:hlidac_statu]
        assert {:ok, %{compliant: false}} = Vetting.calculate_risk(data, :comprehensive)
      end

      absent = Map.delete(vetting_data(nil), :ubo_intelligence)
      assert Vetting.sources_not_checked(absent, :comprehensive) == [:hlidac_statu]
    end

    test "not consulted (an s.r.o.) is neither checked nor unread, and stays compliant" do
      data = vetting_data({:ok, %{intelligence_available: false, hlidac_statu_consulted: false}})

      assert Vetting.sources_not_checked(data, :comprehensive) == []
      assert Vetting.sources_not_consulted(data, :comprehensive) == [:hlidac_statu]
      assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)
      assert risk.compliant == true
      assert risk.sources_not_consulted == [:hlidac_statu]
    end

    test "positive control: consulted and answered is checked and compliant" do
      data = vetting_data(consulted(true))

      assert Vetting.sources_not_checked(data, :comprehensive) == []
      assert Vetting.sources_not_consulted(data, :comprehensive) == []
      assert {:ok, %{compliant: true}} = Vetting.calculate_risk(data, :comprehensive)
    end
  end

  # A lookup that reads no source of its own but feeds the score used to be judged `[]`
  # whatever it answered, so once `run_lookups/2` left out a crashed one, the score read the
  # missing answer as clean (a crashed UBO analysis scored like a verified ownership).
  describe "lookups that only feed the score (#2120)" do
    for lookup <- [:legal_status, :beneficial_owners, :financial_health, :subsidiaries] do
      @lookup lookup

      test "#{lookup} that did not answer is not checked and makes the verdict review required" do
        data = consulted(true) |> vetting_data() |> Map.delete(@lookup)

        assert Vetting.sources_not_checked(data, :comprehensive) == [@lookup]
        assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)
        assert risk.compliant == false
        assert risk.review_required == true
        assert risk.sources_not_checked == [@lookup]
      end
    end

    test "a beneficial-owner analysis that raises under run_lookups/2 is listed as not checked" do
      data =
        Vetting.run_lookups(
          [
            beneficial_owners: fn -> raise KeyError, key: :owners, term: %{} end,
            financial_health: fn -> %{capital_adequate: true} end
          ],
          5_000
        )

      assert data == %{financial_health: %{capital_adequate: true}}
      assert Vetting.unread_sources(data, [:beneficial_owners, :financial_health]) == [:beneficial_owners]
    end

    test "a legal status without a registration status is not checked" do
      for status <- [nil, ""] do
        data = vetting_data(consulted(true))
        data = %{data | legal_status: %{active: false, in_liquidation: false, status: status}}

        assert Vetting.sources_not_checked(data, :comprehensive) == [:legal_status]
      end
    end

    test "positive control: a legal status with a registration status is checked" do
      data = vetting_data(consulted(true))
      data = %{data | legal_status: %{active: true, in_liquidation: false, status: "AKTIVNI"}}

      assert Vetting.sources_not_checked(data, :comprehensive) == []
      assert {:ok, %{compliant: true}} = Vetting.calculate_risk(data, :comprehensive)
    end
  end

  # vet_supplier/2 runs the vetting itself through run_vetting/3.
  describe "run_vetting/3 (#2120)" do
    # An IČO no cache holds, so a timeout has no cached result to fall back to.
    defp fresh_ico,
      do:
        "9#{System.unique_integer([:positive]) |> rem(10_000_000) |> Integer.to_string() |> String.pad_leading(7, "0")}"

    test "a vetting that raises is {:vetting_crashed, _}, and the caller lives" do
      assert {:error, {:vetting_crashed, reason}} =
               Vetting.run_vetting(fn -> raise ArgumentError, "unparseable ARES answer" end, fresh_ico(), 5_000)

      assert reason =~ "unparseable ARES answer"
      assert Process.alive?(self())
      refute_received _stray
    end

    test "a vetting that exits is {:vetting_crashed, _}" do
      assert {:error, {:vetting_crashed, _reason}} =
               Vetting.run_vetting(fn -> exit(:adapter_down) end, fresh_ico(), 5_000)

      refute_received _stray
    end

    test "a vetting that does not answer in time is a timeout, shut down, with no stray message" do
      test_pid = self()

      vetting = fn ->
        send(test_pid, {:started, self()})
        receive do: (:never_sent -> :ok)
      end

      assert {:error, {:timeout, _message}} = Vetting.run_vetting(vetting, fresh_ico(), 200)
      assert_received {:started, pid}
      refute Process.alive?(pid)
      refute_received _stray
    end

    test "positive control: the vetting's own answer is returned as is" do
      assert Vetting.run_vetting(fn -> {:ok, %{risk_level: :low}} end, fresh_ico(), 5_000) == {:ok, %{risk_level: :low}}
    end
  end

  describe "run_lookups/2 (#2120)" do
    test "a lookup that raises or exits is left out; the others answer and the caller lives" do
      data =
        Vetting.run_lookups(
          [
            insolvency: fn -> raise ArgumentError, "unparseable ISIR page" end,
            sanctions: fn -> exit(:adapter_down) end,
            tax_compliance: fn -> %{is_unreliable_payer: false, status: :not_listed} end
          ],
          5_000
        )

      assert data == %{tax_compliance: %{is_unreliable_payer: false, status: :not_listed}}
      assert Process.alive?(self())

      assert [:isir, :eu_sanctions, :ofac_sanctions, :un_sanctions] ==
               Vetting.unread_sources(data, [:insolvency, :sanctions, :tax_compliance])
    end

    test "a lookup that does not answer in time is left out and shut down" do
      test_pid = self()

      data =
        Vetting.run_lookups(
          [
            insolvency: fn ->
              send(test_pid, {:blocked, self()})
              receive do: (:never_sent -> :ok)
            end,
            legal_status: fn -> %{active: true, in_liquidation: false} end
          ],
          300
        )

      assert data == %{legal_status: %{active: true, in_liquidation: false}}
      assert_received {:blocked, blocked}
      refute Process.alive?(blocked)
    end

    test "positive control: every lookup answering is kept, keyed by lookup" do
      assert Vetting.run_lookups([insolvency: fn -> :a end, sanctions: fn -> :b end], 5_000) ==
               %{insolvency: :a, sanctions: :b}
    end
  end
end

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
  alias PrismaticOsintSources.Adapters.Czech.Ares

  # Unmodified ARES v3 base records (see the README there).
  @ares_fixtures Path.expand("../../../../prismatic/test/fixtures/ares", __DIR__)

  defp ares_json(ico) do
    @ares_fixtures
    |> Path.join("ekonomicke_subjekty_#{ico}.json")
    |> File.read!()
    |> Jason.decode!()
  end

  # What `Ares.get_by_ico/1` answers for `ico`: the captured record mapped by `format_record/1`.
  defp ares_record(json) when is_map(json), do: Ares.format_record(json)
  defp ares_record(ico), do: ico |> ares_json() |> Ares.format_record()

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

  # #2122: the status was matched against words ("aktivní", "likvidace", "zaniklá"), but the
  # ARES v3 record states AKTIVNI / ZANIKLY / ..., so every real record read :unknown and a
  # dissolved company was never flagged. The test that stood here fed an invented record
  # ("Likvidace"), a state ARES v3 never answers.
  describe "company_details/1 on captured ARES v3 records" do
    test "an active subject is :active, never :unknown" do
      for ico <- ["00177041", "25725882", "45317054"] do
        assert {:ok, details} = SupplierRisk.company_details({:ok, ares_record(ico)})
        assert details.status == :active, "#{ico}: #{inspect(details)}"
        assert details.termination_date == nil
      end
    end

    test "liquidation is not in the base record: not determined, never cleared" do
      # Sberbank CZ, a.s. v likvidaci: AKTIVNI in ARES, no termination date.
      assert {:ok, details} = SupplierRisk.company_details({:ok, ares_record("25083325")})

      assert details.status == :active
      assert details.liquidation == :not_determined
    end

    test "a subject with a termination date is dissolved, whatever its source state" do
      ended = Map.put(ares_json("00177041"), "datumZaniku", "2020-01-31")

      zanikly =
        put_in(ended, ["seznamRegistraci", "stavZdrojeRos"], "ZANIKLY")

      for json <- [ended, zanikly] do
        assert {:ok, details} = SupplierRisk.company_details({:ok, ares_record(json)})
        assert details.status == :dissolved
        assert details.termination_date == ~D[2020-01-31]
      end
    end

    test "a dissolved company is a finding in assess_company/4" do
      json = Map.put(ares_json("00177041"), "datumZaniku", "2020-01-31")
      details = SupplierRisk.company_details({:ok, ares_record(json)})

      assessed = SupplierRisk.assess_company(affiliation(), {:ok, []}, {:ok, []}, details)

      assert assessed.company_status == :dissolved
      assert [%{type: :company_dissolved}] = assessed.risk_factors
    end

    test "ARES :active never clears a liquidation the Commercial Register stated" do
      details = SupplierRisk.company_details({:ok, ares_record("25083325")})
      in_liquidation = %{affiliation() | company_status: :in_liquidation}

      assessed = SupplierRisk.assess_company(in_liquidation, {:ok, []}, {:ok, []}, details)

      assert assessed.company_status == :in_liquidation
      assert assessed.liquidation == :in_liquidation
      assert [%{type: :company_in_liquidation}] = assessed.risk_factors
    end

    test "ARES :suspended never clears a liquidation or insolvency the register stated" do
      suspended = {:ok, %{status: :suspended, liquidation: :not_determined}}

      for {register_status, factor} <- [
            in_liquidation: :company_in_liquidation,
            insolvent: :company_insolvent
          ] do
        affiliation = %{affiliation() | company_status: register_status}
        assessed = SupplierRisk.assess_company(affiliation, {:ok, []}, {:ok, []}, suspended)

        assert assessed.company_status == register_status
        assert Enum.any?(assessed.risk_factors, &(&1.type == factor))
      end
    end

    test "positive control: an active company read by ARES is verified with no finding" do
      details = SupplierRisk.company_details({:ok, ares_record("00177041")})

      assessed = SupplierRisk.assess_company(affiliation(), {:ok, []}, {:ok, []}, details)

      assert assessed.company_status == :active
      assert assessed.liquidation == :not_determined
      assert assessed.risk_factors == []
      assert assessed.verification_status == :verified

      assert [%{legal_status: %{status: :active, liquidation: :not_determined}}] =
               SupplierRisk.build_supplier_verifications([assessed])
    end

    test "an ARES error stays an error" do
      assert SupplierRisk.company_details({:error, :timeout}) == {:error, :timeout}
    end
  end

  describe "parse_company_status/1 (#2122)" do
    test "every ARES v3 subject state (code list StavZdroje)" do
      assert SupplierRisk.parse_company_status("AKTIVNI") == :active
      assert SupplierRisk.parse_company_status("ZANIKLY") == :dissolved
      assert SupplierRisk.parse_company_status("HISTORICKY") == :dissolved
      assert SupplierRisk.parse_company_status("NEAKTIVNI") == :dissolved
      assert SupplierRisk.parse_company_status("POZASTAVENY") == :suspended

      for state <- ["LOGICKY_SMAZANY", "NEEXISTUJICI", "BUDOUCI"] do
        assert SupplierRisk.parse_company_status(state) == :unknown
      end
    end

    test "the Commercial Register extract states" do
      assert SupplierRisk.parse_company_status("AKTIVNI") == :active
      assert SupplierRisk.parse_company_status("V LIKVIDACI") == :in_liquidation
      assert SupplierRisk.parse_company_status("VYMAZAN") == :dissolved
    end

    test "words, with or without diacritics, in any case" do
      assert SupplierRisk.parse_company_status("Aktivní subjekt") == :active
      assert SupplierRisk.parse_company_status("Zaniklý subjekt") == :dissolved
      assert SupplierRisk.parse_company_status("v likvidaci") == :in_liquidation
      assert SupplierRisk.parse_company_status("úpadek") == :insolvent
      assert SupplierRisk.parse_company_status("Pozastavená") == :suspended
    end

    test "inactive is never read as active" do
      for status <- ["neaktivní subjekt", "inactive", "INACTIVE"] do
        refute SupplierRisk.parse_company_status(status) == :active
      end
    end

    test "nothing stated is :unknown" do
      for status <- [nil, "", "   ", :aktivni, 1] do
        assert SupplierRisk.parse_company_status(status) == :unknown
      end
    end
  end

  # #2122 (the rule of #2142 item 6): a profile was cached for 4 hours whatever it read.
  describe "cache_profile/2 and cache_ttl_seconds/1" do
    defp cached_ttl(profile) do
      key = {__MODULE__, make_ref()}
      :ok = SupplierRisk.cache_profile(key, profile)
      on_exit(fn -> PrismaticCer.Cache.delete(:cer_supplier_risk, key) end)

      assert [{^key, ^profile, expires_at}] = :ets.lookup(:cer_supplier_risk, key)
      expires_at - System.monotonic_time(:second)
    end

    test "a profile with an unread source is cached for one minute, not four hours" do
      profile = %{person_name: "Jan Novák", sources_not_checked: [:court_cases]}

      assert SupplierRisk.cache_ttl_seconds(profile) == 60
      assert cached_ttl(profile) <= 60
    end

    test "positive control: a fully read profile is cached for four hours" do
      profile = %{person_name: "Jan Novák", sources_not_checked: []}

      assert SupplierRisk.cache_ttl_seconds(profile) == 4 * 60 * 60
      assert cached_ttl(profile) > 4 * 60 * 60 - 60
    end
  end

  # #2120 hardening: Isir parses with String.to_integer, which raises ArgumentError on a
  # malformed register page; that is a register that was not read, never {:ok, []}.
  describe "insolvency_lookup/1" do
    test "an ArgumentError from the ISIR search is an unread register" do
      answer = SupplierRisk.insolvency_lookup(fn -> String.to_integer("1.5") end)

      assert {:error, {:malformed_register_data, %ArgumentError{}}} = answer

      assessed = SupplierRisk.assess_company(affiliation(), answer, {:ok, []}, {:ok, %{}})
      assert assessed.not_checked == [:isir]
      assert assessed.verification_status == :partial
    end

    test "any other exception is not swallowed" do
      assert_raise RuntimeError, fn ->
        SupplierRisk.insolvency_lookup(fn -> raise "adapter bug" end)
      end
    end

    test "positive control: an answered search is passed through unchanged" do
      assert SupplierRisk.insolvency_lookup(fn -> {:ok, []} end) == {:ok, []}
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

defmodule PrismaticCer.OSINT.LegalEconomicRiskUncheckedSourcesTest do
  @moduledoc """
  Regression tests for GitLab #2105: `check_court_cases_detailed` turned both adapter errors
  into `[]` and returned `{:ok, []}`, so `determine_sources_checked/1` reported
  `:court_cases` as checked with no findings although nothing had been read.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.OSINT.LegalEconomicRisk

  describe "court_cases_result/2" do
    test "civil and criminal both failing is a source that was not checked" do
      assert LegalEconomicRisk.court_cases_result(
               {:error, :not_implemented},
               {:error, :not_implemented}
             ) ==
               {:error, :court_cases, :not_implemented}
    end

    test "one failing half is partial" do
      assert {:partial, :court_cases, [], {:civil, :not_implemented}} =
               LegalEconomicRisk.court_cases_result({:error, :not_implemented}, {:ok, []})
    end

    test "positive control: both halves answering is checked" do
      assert LegalEconomicRisk.court_cases_result({:ok, []}, {:ok, []}) == {:ok, []}
    end
  end

  describe "build_profile/3" do
    test "unread court and enforcement sources are not checked" do
      results = %{
        isir: {:ok, []},
        court_cases: {:error, :court_cases, :not_implemented},
        executions: {:error, :executors, :not_implemented}
      }

      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})

      assert profile.sources_checked == [:isir]
      assert profile.sources_not_checked == [:court_cases, :executions]
      assert profile.legal_findings == []
      assert profile.economic_findings == []
    end

    test "a partial court check keeps its findings but is not checked" do
      finding = %{
        source: :court_cases,
        type: :criminal,
        status: :active,
        severity: :critical,
        description: "Criminal proceeding (active) - Case: 1 T 1/2026",
        data: %{}
      }

      results = %{
        isir: {:ok, []},
        court_cases: {:partial, :court_cases, [finding], {:civil, :not_implemented}},
        executions: {:ok, []}
      }

      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})

      assert profile.legal_findings == [finding]
      assert profile.sources_not_checked == [:court_cases]
      refute :court_cases in profile.sources_checked
    end

    test "positive control: answered checks are listed as checked" do
      results = %{isir: {:ok, []}, court_cases: {:ok, []}, executions: {:ok, []}}

      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})

      assert Enum.sort(profile.sources_checked) == [:court_cases, :executions, :isir]
      assert profile.sources_not_checked == []
    end
  end

  # `analyze/2` is `check_list/4 |> run_checks/3 |> build_profile/3`. The real checks call the
  # adapters, so these tests run the same collection path with stand-in checks.
  describe "analyze/2's collection path: check_list/4, run_checks/3, build_profile/3" do
    test "check_list/4 names every check build_profile/3 reads" do
      assert Keyword.keys(LegalEconomicRisk.check_list("Jan Novák", %{}, true, true)) ==
               [:isir, :executions, :court_cases, :connections, :media]

      assert Keyword.keys(LegalEconomicRisk.check_list("Jan Novák", %{}, false, false)) ==
               [:isir, :executions, :court_cases]

      for {_key, check} <- LegalEconomicRisk.check_list("Jan Novák", %{}, true, true) do
        assert is_function(check, 0)
      end
    end

    test "an adapter that raises is not checked, and the analysis survives" do
      results =
        LegalEconomicRisk.run_checks(
          [
            isir: fn -> {:ok, []} end,
            executions: fn -> raise ArgumentError, "unparseable executor page" end,
            court_cases: fn ->
              LegalEconomicRisk.court_cases_result({:error, :not_implemented}, {:ok, []})
            end
          ],
          5_000,
          "Jan Novák"
        )

      assert {:error, :executions, {:exit, {%ArgumentError{}, _stack}}} = results.executions
      assert {:partial, :court_cases, [], {:civil, :not_implemented}} = results.court_cases

      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})
      assert profile.sources_checked == [:isir]
      assert profile.sources_not_checked == [:court_cases, :executions]
    end

    test "a check that exits or does not answer in time is not checked and is shut down" do
      test_pid = self()

      results =
        LegalEconomicRisk.run_checks(
          [
            isir: fn -> exit(:adapter_down) end,
            executions: fn ->
              send(test_pid, {:blocked, self()})
              receive do: (:never_sent -> {:ok, []})
            end,
            court_cases: fn -> {:ok, []} end
          ],
          300,
          "Jan Novák"
        )

      assert results.isir == {:error, :isir, {:exit, :adapter_down}}
      assert results.executions == {:error, :timeout}
      assert_received {:blocked, blocked}
      refute Process.alive?(blocked)
      # Shut down, not just killed with the supervisor: no monitor message is left in the
      # caller's mailbox.
      refute_receive {:DOWN, _ref, :process, ^blocked, _reason}, 200

      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})
      assert profile.sources_checked == [:court_cases]
      assert profile.sources_not_checked == [:executions, :isir]
    end

    test "positive control: every check answering is checked" do
      results =
        LegalEconomicRisk.run_checks(
          [isir: fn -> {:ok, []} end, executions: fn -> {:ok, []} end, court_cases: fn -> {:ok, []} end],
          5_000,
          "Jan Novák"
        )

      assert results == %{isir: {:ok, []}, executions: {:ok, []}, court_cases: {:ok, []}}
      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})
      assert profile.sources_not_checked == []
    end
  end

  # #2120: the media check answered `{:ok, []}` from a placeholder, so `:media` was listed as
  # checked with no adverse mention although no media source is wired.
  describe "media check (#2120)" do
    test "the media search is not performed, never an empty answer" do
      assert LegalEconomicRisk.search_media_mentions("Jan Novák", %{}) ==
               {:error, :media, :not_implemented}
    end

    test "the media check from check_list/4 lands in sources_not_checked" do
      [media: media_check] =
        "Jan Novák"
        |> LegalEconomicRisk.check_list(%{}, true, false)
        |> Keyword.take([:media])

      results =
        LegalEconomicRisk.run_checks(
          [isir: fn -> {:ok, []} end, media: media_check],
          5_000,
          "Jan Novák"
        )

      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})
      assert profile.sources_not_checked == [:media]
      refute :media in profile.sources_checked
      assert profile.media_mentions == []
    end

    test "positive control: without media monitoring the check is not listed at all" do
      refute Keyword.has_key?(LegalEconomicRisk.check_list("Jan Novák", %{}, false, false), :media)
    end
  end

  # #2120: both connection lookups mapped an error (and the ARES one any raise) to `[]`, so the
  # check always answered `{:ok, connections}` and `:connections` was listed as checked while
  # neither the Commercial Register nor ARES had answered.
  describe "connections check (#2120)" do
    @risky %{entity_name: "Likvidace s.r.o.", connection_type: :statutory, risk_level: :high}

    test "neither register answering is an error for the check, never an empty list" do
      assert LegalEconomicRisk.connections_result({:error, :timeout}, {:error, :rate_limited}) ==
               {:error, :connections, {:timeout, :rate_limited}}

      assert LegalEconomicRisk.connections_result(:not_queried, {:error, :rate_limited}) ==
               {:error, :connections, :rate_limited}
    end

    test "one register failing is partial, keeping what the other answered" do
      assert LegalEconomicRisk.connections_result({:error, :timeout}, {:ok, [@risky]}) ==
               {:partial, :connections, [@risky], :timeout}

      assert LegalEconomicRisk.connections_result({:ok, [@risky]}, {:error, :rate_limited}) ==
               {:partial, :connections, [@risky], :rate_limited}
    end

    test "an unread or partial connections check lands in sources_not_checked" do
      for answer <- [
            LegalEconomicRisk.connections_result({:error, :timeout}, {:error, :rate_limited}),
            LegalEconomicRisk.connections_result({:error, :timeout}, {:ok, [@risky]})
          ] do
        results = %{isir: {:ok, []}, connections: answer}

        assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})
        assert profile.sources_not_checked == [:connections]
        refute :connections in profile.sources_checked
      end
    end

    test "positive control: both registers answering is checked, with every connection" do
      answer = LegalEconomicRisk.connections_result({:ok, []}, {:ok, [@risky]})
      assert answer == {:ok, [@risky]}

      assert LegalEconomicRisk.connections_result(:not_queried, {:ok, []}) == {:ok, []}

      assert {:ok, profile} =
               LegalEconomicRisk.build_profile("Jan Novák", %{connections: answer}, %{})

      assert profile.sources_checked == [:connections]
      assert profile.risky_connections == [@risky]
    end
  end

  # #2142: a profile was cached for 4 hours whatever it read, so a transient adapter outage
  # was served as "not checked" for 4 hours after the source came back.
  describe "cache_profile/2 and cache_ttl_seconds/1 (#2142)" do
    defp cached_ttl(profile) do
      key = {__MODULE__, make_ref()}
      :ok = LegalEconomicRisk.cache_profile(key, profile)
      on_exit(fn -> PrismaticCer.Cache.delete(:cer_osint, key) end)

      assert [{^key, ^profile, expires_at}] = :ets.lookup(:cer_osint, key)
      expires_at - System.monotonic_time(:second)
    end

    test "a profile with an unread source is cached for one minute, not four hours" do
      results = %{
        isir: {:ok, []},
        court_cases: {:error, :court_cases, :not_implemented},
        executions: {:ok, []}
      }

      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})
      assert profile.sources_not_checked == [:court_cases]

      assert LegalEconomicRisk.cache_ttl_seconds(profile) == 60
      assert cached_ttl(profile) <= 60
    end

    test "positive control: a profile in which every check answered is cached for four hours" do
      results = %{isir: {:ok, []}, court_cases: {:ok, []}, executions: {:ok, []}}

      assert {:ok, profile} = LegalEconomicRisk.build_profile("Jan Novák", results, %{})
      assert profile.sources_not_checked == []

      assert LegalEconomicRisk.cache_ttl_seconds(profile) == 4 * 60 * 60
      assert cached_ttl(profile) > 4 * 60 * 60 - 60
    end
  end
end

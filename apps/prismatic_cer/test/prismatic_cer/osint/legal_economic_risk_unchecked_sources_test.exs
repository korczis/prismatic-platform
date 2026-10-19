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
end

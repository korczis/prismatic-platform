defmodule PrismaticOsintCzechLegal.DomainAdapterCrashTest do
  @moduledoc """
  Regression tests for GitLab #2127 (child c7).

  `Domain` called every adapter directly, with no task, rescue or catch around the call, so an
  adapter that raised or exited crashed `search_company_by_ico/2`, `search_person/2`,
  `search_all/2`, `get_company_profile/2` and `calculate_risk/2` (on the code before the fix,
  every test here fails because the test process itself raises or exits). Each adapter call now
  runs in a task under `PrismaticOsintCzechLegal.TaskSupervisor`; a crash is a source that did
  not answer, with `{:adapter_crashed, %{kind: _, reason: _}}` as its reason and `nil` (never
  `[]`) as its data.

  The adapters are stubbed through the `sources:` option, so no request is made.
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintCzechLegal.Domain
  alias PrismaticOsintSources.Adapters.Czech.{CommercialRegister, Isir}

  @ico "12345678"

  defmodule RaisingAdapter do
    @moduledoc false
    def search(_query), do: raise(RuntimeError, "adapter blew up")
    def search_by_ico(_ico), do: raise(RuntimeError, "adapter blew up")
    def search_by_name(_name), do: raise(RuntimeError, "adapter blew up")
  end

  defmodule ExitingAdapter do
    @moduledoc false
    def search(_query), do: exit(:boom)
    def search_by_ico(_ico), do: exit(:boom)
    def search_by_name(_name), do: exit(:boom)
  end

  defmodule ThrowingAdapter do
    @moduledoc false
    def search(_query), do: throw(:thrown)
  end

  defmodule HangingAdapter do
    @moduledoc false
    # Waits for a message nobody sends: the call only ends when the task is shut down.
    def search(_query) do
      receive do
        :never_sent -> {:ok, []}
      end
    end
  end

  defmodule Register do
    @moduledoc false
    def search_by_ico(ico), do: {:ok, [record(ico)]}
    def search_by_name(_name), do: {:ok, [record("12345678")]}
    def search(_query), do: {:ok, [record("12345678")]}

    defp record(ico) do
      %{source: :czech_or, data: %{ico: ico, company_name: "ACME s.r.o.", status: "active"}}
    end
  end

  defmodule Insolvency do
    @moduledoc false
    def search(ico) do
      {:ok, [%{source: :isir, data: %{debtor_ico: ico, debtor_name: "ACME", status: "active"}}]}
    end

    def search_by_name(_name) do
      {:ok, [%{source: :isir, data: %{debtor_name: "Jan Novák", status: "active"}}]}
    end
  end

  defmodule Empty do
    @moduledoc false
    def search(_query), do: {:ok, []}
  end

  defmodule MismatchingAdapter do
    @moduledoc false
    # A runtime error, not a `raise`: the task exits with `{{:badmatch, nil}, stacktrace}`.
    def search(_query) do
      {:ok, records} = Process.get(:b52a_key_that_is_never_set)
      {:ok, records}
    end
  end

  defmodule ListExitingAdapter do
    @moduledoc false
    # An exit whose reason is a pair with a list that is not a stacktrace.
    def search(_query), do: exit({:gave_up, [:not_a_frame]})
  end

  defmodule BreakerReader do
    @moduledoc false
    # Answers what the real adapters' circuit breakers say in the task's process dictionary.
    def search(_query) do
      with :ok <- Isir.check_circuit_breaker(),
           :ok <- CommercialRegister.check_circuit_breaker() do
        {:ok, []}
      end
    end
  end

  defmodule BreakerResetter do
    @moduledoc false
    # Answers the way the real adapters do after a request succeeds: resets both breakers.
    def search(_query) do
      Isir.reset_circuit_breaker()
      CommercialRegister.reset_circuit_breaker()
      {:ok, []}
    end
  end

  defmodule BreakerDeleter do
    @moduledoc false
    # Clears the breaker entries outright, which the caller must see as well.
    def search(_query) do
      Process.delete(:isir_circuit_breaker)
      Process.delete(:or_circuit_breaker)
      {:ok, []}
    end
  end

  defmodule BreakerFailer do
    @moduledoc false
    # Fails the way the real adapters do: records one failure on their circuit breaker.
    def search(_query) do
      Isir.record_failure()
      CommercialRegister.record_failure()
      {:error, :unavailable}
    end
  end

  @commercial [
    %{
      source: :czech_commercial_register,
      data: %{ico: @ico, company_name: "ACME s.r.o.", registration_date: ~D[2015-03-15]}
    }
  ]

  describe "search_company_by_ico/2" do
    test "a raising optional source is not checked, nil, with an :adapter_crashed reason" do
      sources = [
        commercial_register: Register,
        isir: Insolvency,
        court_cases: RaisingAdapter,
        executors: Empty
      ]

      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: sources)

      assert profile.sources_not_checked == [:court_cases]
      assert profile.sources.court_cases == nil
      assert profile.sources.executors == []

      assert {:adapter_crashed, %{kind: :error, reason: %RuntimeError{} = exception}} =
               profile.source_errors.court_cases

      assert exception.message == "adapter blew up"

      assert profile.risk_score == nil
    end

    test "with every source raising, no source answered" do
      sources = [
        commercial_register: RaisingAdapter,
        isir: RaisingAdapter,
        court_cases: RaisingAdapter,
        executors: RaisingAdapter
      ]

      assert {:error, {:no_source_answered, errors}} =
               Domain.search_company_by_ico(@ico, sources: sources)

      assert errors |> Map.keys() |> Enum.sort() ==
               [:commercial_register, :court_cases, :executors, :isir]

      assert Enum.all?(errors, &match?({_source, {:adapter_crashed, %{kind: :error}}}, &1))
    end

    test "a throwing source is a crash of kind :throw" do
      sources = [
        commercial_register: Register,
        isir: Insolvency,
        court_cases: ThrowingAdapter,
        executors: Empty
      ]

      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: sources)

      assert profile.source_errors.court_cases ==
               {:adapter_crashed, %{kind: :throw, reason: :thrown}}
    end

    test "a source that does not answer in time is shut down and reads :timeout" do
      sources = [
        commercial_register: Register,
        isir: Insolvency,
        court_cases: HangingAdapter,
        executors: Empty
      ]

      assert {:ok, profile} =
               Domain.search_company_by_ico(@ico, sources: sources, adapter_timeout: 50)

      assert profile.sources_not_checked == [:court_cases]
      assert profile.sources.court_cases == nil
      assert profile.source_errors.court_cases == :timeout
    end

    test "an adapter_timeout that is not a positive integer raises" do
      assert_raise ArgumentError, ~r/adapter_timeout must be a positive integer/, fn ->
        Domain.search_company_by_ico(@ico, sources: [court_cases: Empty], adapter_timeout: 0)
      end
    end

    test "positive control: with every source answering nothing is unread" do
      sources = [
        commercial_register: Register,
        isir: Insolvency,
        court_cases: Empty,
        executors: Empty
      ]

      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: sources)

      assert profile.sources_not_checked == []
      assert profile.source_errors == %{}
    end
  end

  describe "search_person/2" do
    test "an exiting source is not checked, with an :adapter_crashed reason" do
      sources = [
        commercial_register: ExitingAdapter,
        isir: Insolvency,
        court_cases: Empty,
        executors: Empty
      ]

      assert {:ok, result} = Domain.search_person("Jan Novák", sources: sources)

      assert result.sources_not_checked == [:commercial_register]

      assert result.source_errors.commercial_register ==
               {:adapter_crashed, %{kind: :exit, reason: :boom}}

      assert Enum.any?(result.matches, &Map.has_key?(&1.sources, :isir))
    end
  end

  describe "search_all/2" do
    test "an exiting source is nil and not checked, never []" do
      sources = [
        commercial_register: Register,
        isir: ExitingAdapter,
        court_cases: Empty,
        executors: Empty
      ]

      assert {:ok, results} = Domain.search_all("ACME", sources: sources)

      assert results.isir == nil
      assert results.sources_not_checked == [:isir]
      assert results.source_errors.isir == {:adapter_crashed, %{kind: :exit, reason: :boom}}
      assert [%{data: %{ico: @ico}}] = results.commercial_register
    end
  end

  describe "get_company_profile/2 and calculate_risk/2" do
    test "a raising required source fails the profile with :source_failed" do
      sources = [
        commercial_register: RaisingAdapter,
        isir: Insolvency,
        court_cases: Empty,
        executors: Empty
      ]

      assert {:error,
              {:source_failed, :commercial_register,
               {:adapter_crashed, %{kind: :error, reason: %RuntimeError{}}}}} =
               Domain.get_company_profile(@ico, sources: sources)

      assert {:error, {:source_failed, :commercial_register, {:adapter_crashed, _}}} =
               Domain.calculate_risk(@ico, sources: sources)
    end

    test "an exiting ISIR fails the profile with :source_failed" do
      sources = [
        commercial_register: Register,
        isir: ExitingAdapter,
        court_cases: Empty,
        executors: Empty
      ]

      assert {:error, {:source_failed, :isir, crash}} =
               Domain.get_company_profile(@ico, sources: sources)

      assert crash == {:adapter_crashed, %{kind: :exit, reason: :boom}}
    end

    test "a raising optional source degrades the profile instead of failing it" do
      sources = [
        commercial_register: Register,
        isir: Insolvency,
        court_cases: RaisingAdapter,
        executors: Empty
      ]

      assert {:ok, profile} = Domain.get_company_profile(@ico, sources: sources)

      assert profile.sources_not_checked == [:court_cases]
      assert profile.legal_proceedings.court_cases == nil
      assert profile.risk_assessment.level == :unassessed
    end
  end

  describe "kinds of crash" do
    test "a runtime error is of kind :error, normalised to its exception" do
      sources = [court_cases: MismatchingAdapter, executors: Empty]

      assert {:ok, results} = Domain.search_all("ACME", sources: sources ++ answering())

      assert {:adapter_crashed, %{kind: :error, reason: %MatchError{term: nil}}} =
               results.source_errors.court_cases

      assert results.court_cases == nil
    end

    test "an exit with a pair whose list is not a stacktrace stays an exit" do
      sources = [court_cases: ListExitingAdapter, executors: Empty]

      assert {:ok, results} = Domain.search_all("ACME", sources: sources ++ answering())

      assert results.source_errors.court_cases ==
               {:adapter_crashed, %{kind: :exit, reason: {:gave_up, [:not_a_frame]}}}
    end
  end

  describe "circuit breakers of the ISIR and Commercial Register adapters" do
    test "a breaker opened in the caller is seen by the adapter task" do
      for _ <- 1..3 do
        Isir.record_failure()
        CommercialRegister.record_failure()
      end

      sources = [court_cases: BreakerReader, executors: Empty]

      assert {:ok, results} = Domain.search_all("ACME", sources: sources ++ answering())

      assert results.court_cases == nil
      assert results.source_errors.court_cases == :circuit_open
    end

    test "failures recorded in adapter tasks come back to the caller and open the breaker" do
      assert Isir.check_circuit_breaker() == :ok
      assert CommercialRegister.check_circuit_breaker() == :ok

      sources = [court_cases: BreakerFailer, executors: Empty]

      for _ <- 1..3 do
        assert {:ok, results} = Domain.search_all("ACME", sources: sources ++ answering())
        assert results.source_errors.court_cases == :unavailable
      end

      assert Isir.check_circuit_breaker() == {:error, :circuit_open}
      assert CommercialRegister.check_circuit_breaker() == {:error, :circuit_open}
    end

    test "a reset in the adapter task resets the caller's breaker" do
      for _ <- 1..2 do
        Isir.record_failure()
        CommercialRegister.record_failure()
      end

      sources = [court_cases: BreakerResetter, executors: Empty]

      assert {:ok, %{sources_not_checked: []}} =
               Domain.search_all("ACME", sources: sources ++ answering())

      # Two earlier failures were cleared by the success: one more does not open the breaker.
      Isir.record_failure()
      CommercialRegister.record_failure()

      assert Isir.check_circuit_breaker() == :ok
      assert CommercialRegister.check_circuit_breaker() == :ok
    end

    test "an entry the adapter task deletes is deleted in the caller" do
      for _ <- 1..3 do
        Isir.record_failure()
        CommercialRegister.record_failure()
      end

      sources = [court_cases: BreakerDeleter, executors: Empty]

      assert {:ok, %{sources_not_checked: []}} =
               Domain.search_all("ACME", sources: sources ++ answering())

      assert Process.get(:isir_circuit_breaker) == nil
      assert Process.get(:or_circuit_breaker) == nil
    end
  end

  describe "build_profile/4" do
    test "a raising court-cases module is nil and listed as not checked" do
      optional = [{:court_cases, RaisingAdapter, :court_cases}, {:executors, Empty, :executions}]

      assert {:ok, profile} = Domain.build_profile(@ico, @commercial, [], optional)

      assert profile.legal_proceedings.court_cases == nil
      assert profile.legal_proceedings.executions == []
      assert profile.sources_not_checked == [:court_cases]
      assert {:adapter_crashed, %{kind: :error}} = profile.source_errors.court_cases
      assert profile.risk_assessment.not_checked == [:court_cases]
      assert profile.risk_assessment.score == nil
    end
  end

  defp answering, do: [commercial_register: Register, isir: Insolvency]
end

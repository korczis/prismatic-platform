defmodule PrismaticOsintCzechLegal.DomainTest do
  @moduledoc """
  Offline tests of the `Domain` searches (GitLab #2123), with the Commercial Register and ISIR
  stubbed through `sources:` and the real court-cases and enforcement adapters, which answer
  `{:error, :not_implemented}` without a request.

  On the code before #2123:
  - `search_company_by_ico/1` passed the list from `Correlation.correlate_results/1` to
    `ProfileBuilder.build_company_profile/1`, whose only clause takes a map, so it raised
    `FunctionClauseError` whenever any source answered.
  - `search_company_by_ico/1` and `search_person/1` kept only the sources that answered and
    said nothing about the others.
  - `search_person/1` never searched ISIR.
  - The risk read the Commercial Register status from the list of records, so it never saw an
    inactive company, and scored unread sources as clean.
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintCzechLegal.Domain

  @ico "12345678"

  defmodule Register do
    @moduledoc false
    # The Commercial Register answers a list of records, the IČO and name under `:data`.
    def search_by_ico(ico), do: {:ok, [record(ico)]}
    def search_by_name(_name), do: {:ok, [record("12345678")]}
    def search(_query), do: {:ok, [record("12345678")]}

    defp record(ico) do
      %{source: :czech_or, data: %{ico: ico, company_name: "ACME s.r.o.", status: "active"}}
    end
  end

  defmodule InactiveRegister do
    @moduledoc false
    def search_by_ico(ico) do
      {:ok, [%{source: :czech_or, data: %{ico: ico, company_name: "ACME", status: "inactive"}}]}
    end
  end

  defmodule Insolvency do
    @moduledoc false
    # One active proceeding; the second record does not repeat the IČO.
    def search(ico) do
      {:ok,
       [
         %{source: :isir, data: %{debtor_ico: ico, debtor_name: "ACME s.r.o.", status: "active"}},
         %{source: :isir, data: %{case_number: "INS 1/2024", status: "active"}}
       ]}
    end

    def search_by_name(_name) do
      {:ok, [%{source: :isir, data: %{debtor_name: "Jan Novák", status: "active"}}]}
    end
  end

  defmodule Bankrupt do
    @moduledoc false
    # The ISIR adapter passes a state it does not normalise through as ISIR wrote it; this
    # is the "Stav řízení" of apps/prismatic/test/fixtures/isir/lustrace_ic_25083325_one_debtor.html.
    def search(ico) do
      {:ok, [%{source: :isir, data: %{debtor_ico: ico, status: "Prohlášený konkurs"}}]}
    end
  end

  defmodule UnclassifiedInsolvency do
    @moduledoc false
    def search(ico),
      do: {:ok, [%{source: :isir, data: %{debtor_ico: ico, status: "Obživlá věc"}}]}
  end

  defmodule EmptyRegister do
    @moduledoc false
    # No company has the IČO: the adapter answers an empty list (commercial_register.ex on 404).
    def search_by_ico(_ico), do: {:ok, []}
  end

  defmodule NoInsolvency do
    @moduledoc false
    def search(_ico), do: {:ok, []}
  end

  defmodule Down do
    @moduledoc false
    def search(_query), do: {:error, :timeout}
    def search_by_ico(_ico), do: {:error, :timeout}
    def search_by_name(_name), do: {:error, :timeout}
  end

  defmodule Cases do
    @moduledoc false
    # Stands in for an implemented court-cases adapter: three cases.
    def search(_query), do: {:ok, [%{data: %{}}, %{data: %{}}, %{data: %{}}]}
  end

  defmodule NoExecutions do
    @moduledoc false
    def search(_query), do: {:ok, []}
  end

  @stubbed [commercial_register: Register, isir: Insolvency]

  describe "search_company_by_ico/2" do
    test "builds a profile without raising and names the sources that did not answer" do
      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: @stubbed)

      assert profile.ico == @ico
      assert profile.entity_type == :company
      assert profile.sources_not_checked == [:court_cases, :executors]

      assert profile.source_errors == %{
               court_cases: :not_implemented,
               executors: :not_implemented
             }

      assert profile.sources.court_cases == nil
      assert profile.sources.executors == nil
    end

    test "keeps every record of a source searched by the IČO" do
      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: @stubbed)

      assert length(profile.sources.isir) == 2
      assert [%{data: %{ico: @ico}}] = profile.sources.commercial_register
      assert profile.correlation_strength > 0.0
    end

    test "the risk score is unknown while a risk source is unread" do
      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: @stubbed)

      assert profile.risk_score == nil
      assert profile.risk_score_floor == 0.3
      assert :active_insolvency in profile.flags
    end

    test "positive control: every source read gives a risk score" do
      sources = @stubbed ++ [court_cases: Cases, executors: NoExecutions]

      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: sources)

      assert profile.sources_not_checked == []
      assert profile.risk_score == 0.4
      assert profile.sources.executors == []
    end

    test "an answering source that found nothing is still a profile" do
      sources = [commercial_register: Register, isir: NoInsolvency]

      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: sources)

      assert profile.sources.isir == []
      refute :isir in profile.sources_not_checked
    end

    test "with no source answering the error names every source" do
      sources = [commercial_register: Down, isir: Down]

      assert {:error, {:no_source_answered, errors}} =
               Domain.search_company_by_ico(@ico, sources: sources)

      assert errors == %{
               commercial_register: :timeout,
               isir: :timeout,
               court_cases: :not_implemented,
               executors: :not_implemented
             }
    end
  end

  # GitLab #2123: a state outside "active"/"probíhá"/"aktivní" and "concluded"/"ukončen" fell
  # through to "no insolvency", and the flag read `:past_insolvency`.
  describe "ISIR proceeding states" do
    @all_read [court_cases: NoExecutions, executors: NoExecutions]

    test "a declared bankruptcy is an active insolvency, never no insolvency" do
      sources = [commercial_register: Register, isir: Bankrupt] ++ @all_read

      assert {:ok, risk} = Domain.calculate_risk(@ico, sources: sources)

      assert {:active_insolvency, 0.4} in risk.factors
      refute Enum.any?(risk.factors, &match?({:no_insolvency, _}, &1))
      assert risk.score == 0.4
      assert risk.level == :medium

      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: sources)
      assert :active_insolvency in profile.flags
      refute :past_insolvency in profile.flags
    end

    test "a state that is not recognised needs review and is weighted as active" do
      sources = [commercial_register: Register, isir: UnclassifiedInsolvency] ++ @all_read

      assert {:ok, risk} = Domain.calculate_risk(@ico, sources: sources)

      assert {:unclassified_insolvency, 0.4} in risk.factors
      assert risk.score == 0.4
      assert risk.review_required == true

      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: sources)
      assert :unclassified_insolvency in profile.flags
    end
  end

  # GitLab #2123: an empty register answer built a profile with no name that scored as an
  # active company with no proceedings.
  describe "a company that is not in the Commercial Register" do
    test "the profile and the risk fail with :not_in_register" do
      sources = [commercial_register: EmptyRegister, isir: NoInsolvency] ++ @all_read

      assert {:error, {:not_in_register, @ico}} =
               Domain.get_company_profile(@ico, sources: sources)

      assert {:error, {:not_in_register, @ico}} = Domain.calculate_risk(@ico, sources: sources)
    end

    test "the IČO search flags it" do
      sources = [commercial_register: EmptyRegister, isir: NoInsolvency] ++ @all_read

      assert {:ok, profile} = Domain.search_company_by_ico(@ico, sources: sources)

      assert :not_in_register in profile.flags
      assert profile.sources.commercial_register == []
    end
  end

  describe "search_person/2" do
    test "returns the matches with the sources that did not answer" do
      sources = [commercial_register: Down, isir: Insolvency]

      assert {:ok, result} = Domain.search_person("Jan Novák", sources: sources)

      assert [%{name: "jan novák", sources: %{isir: [_record]}}] = result.matches
      assert result.sources_not_checked == [:commercial_register, :court_cases, :executors]

      assert result.source_errors == %{
               commercial_register: :timeout,
               court_cases: :not_implemented,
               executors: :not_implemented
             }
    end

    test "ISIR is searched by name" do
      assert {:ok, result} = Domain.search_person("Jan Novák", sources: @stubbed)

      refute :isir in result.sources_not_checked
      assert Enum.any?(result.matches, &Map.has_key?(&1.sources, :isir))
    end

    test "with no source answering the search fails" do
      sources = [commercial_register: Down, isir: Down]

      assert {:error, {:no_source_answered, errors}} =
               Domain.search_person("Jan Novák", sources: sources)

      assert Map.keys(errors) |> Enum.sort() ==
               [:commercial_register, :court_cases, :executors, :isir]
    end
  end

  describe "search_all/2" do
    test "a failed source is nil and named; the answers are correlated" do
      sources = [commercial_register: Register, isir: Down]

      assert {:ok, results} = Domain.search_all("ACME", sources: sources)

      assert [%{data: %{ico: @ico}}] = results.commercial_register
      assert results.isir == nil
      assert results.court_cases == nil
      assert results.executors == nil
      assert results.sources_not_checked == [:court_cases, :executors, :isir]
      assert results.source_errors.isir == :timeout
      assert [%{ico: @ico}] = results.correlated
    end
  end

  describe "the :sources option" do
    test "a key that names no source raises instead of reaching the live adapter" do
      assert_raise ArgumentError, ~r/unknown sources: \[:isr\]/, fn ->
        Domain.search_company_by_ico(@ico, sources: [isr: Insolvency])
      end
    end
  end

  describe "get_company_profile/2" do
    test "a failed required source is named" do
      sources = [commercial_register: Register, isir: Down]

      assert {:error, {:source_failed, :isir, :timeout}} =
               Domain.get_company_profile(@ico, sources: sources)
    end
  end

  describe "calculate_risk/2" do
    test "ISIR findings are scored, and the level is unassessed while court sources are unread" do
      assert {:ok, risk} = Domain.calculate_risk(@ico, sources: @stubbed)

      assert {:active_insolvency, 0.4} in risk.factors
      assert risk.score == nil
      assert risk.level == :unassessed
      assert risk.score_floor == 0.4
      assert risk.not_checked == [:court_cases, :executors]
    end

    test "with every source read, ISIR and court findings give a non-zero score" do
      sources = @stubbed ++ [court_cases: Cases, executors: NoExecutions]

      assert {:ok, risk} = Domain.calculate_risk(@ico, sources: sources)

      assert risk.score == 0.55
      assert risk.level == :high
      assert risk.not_checked == []
      assert risk.review_required == false
    end

    test "an inactive company is scored from the register's record list" do
      sources = [
        commercial_register: InactiveRegister,
        isir: NoInsolvency,
        court_cases: NoExecutions,
        executors: NoExecutions
      ]

      assert {:ok, risk} = Domain.calculate_risk(@ico, sources: sources)

      assert {:inactive_status, 0.2} in risk.factors
      assert risk.score == 0.2
      assert risk.level == :low
    end
  end
end

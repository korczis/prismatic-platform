defmodule PrismaticOsintCzechLegal.DomainPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintCzechLegal.Domain.

  Every search names each source that did not answer, and only those (GitLab #2123). The
  properties run offline: they generate each source's search result and pass it to the
  functions the searches build their answer with. The old properties fed any term to the
  public searches, which the `is_binary/1` guards reject, and the person search reached the
  live registers.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintCzechLegal.Domain

  @ico "12345678"
  @sources [:commercial_register, :isir, :court_cases, :executors]

  defp record do
    StreamData.one_of([
      StreamData.constant(%{data: %{ico: @ico, company_name: "ACME s.r.o.", status: "active"}}),
      StreamData.constant(%{data: %{debtor_ico: @ico, debtor_name: "ACME", status: "active"}}),
      StreamData.constant(%{data: %{debtor_name: "Jan Novák", status: "concluded"}}),
      StreamData.constant(%{name: "Jan Novák", role: "plaintiff"})
    ])
  end

  defp outcome do
    StreamData.one_of([
      StreamData.map(StreamData.list_of(record(), max_length: 3), &{:ok, &1}),
      StreamData.member_of([
        {:error, :timeout},
        {:error, :not_implemented},
        {:error, {:http_error, 503}},
        :unexpected
      ])
    ])
  end

  defp searched do
    StreamData.fixed_map(Map.new(@sources, &{&1, outcome()}))
  end

  defp failed(searched) do
    for {source, result} <- searched, not match?({:ok, _}, result), do: source
  end

  @tag :property
  property "company_result/2 names every source that did not answer" do
    check all(searched <- searched()) do
      failed = failed(searched)

      case Domain.company_result(@ico, searched) do
        {:ok, profile} ->
          assert Enum.sort(profile.sources_not_checked) == Enum.sort(failed)
          assert Enum.sort(Map.keys(profile.source_errors)) == Enum.sort(failed)
          assert Enum.all?(failed, &is_nil(profile.sources[&1]))

          for {source, {:ok, data}} <- searched, do: assert(profile.sources[source] == data)

          risk_failed? = Enum.any?([:isir, :court_cases, :executors], &(&1 in failed))
          assert is_nil(profile.risk_score) == risk_failed?

        {:error, {:no_source_answered, errors}} ->
          assert Enum.sort(Map.keys(errors)) == Enum.sort(@sources)
      end
    end
  end

  @tag :property
  property "person_result/1 names every source that did not answer" do
    check all(searched <- searched()) do
      failed = failed(searched)

      case Domain.person_result(searched) do
        {:ok, result} ->
          assert result.sources_not_checked == Enum.sort(failed)
          assert Enum.sort(Map.keys(result.source_errors)) == Enum.sort(failed)
          assert is_list(result.matches)

        {:error, {:no_source_answered, errors}} ->
          assert Enum.sort(Map.keys(errors)) == Enum.sort(@sources)
      end
    end
  end

  @tag :property
  property "search_results/1 gives an unread source nil and names it" do
    check all(searched <- searched()) do
      failed = failed(searched)

      assert {:ok, results} = Domain.search_results(searched)

      assert results.sources_not_checked == Enum.sort(failed)
      assert Enum.all?(failed, &is_nil(results[&1]))
      assert Enum.all?(@sources -- failed, &is_list(results[&1]))
    end
  end
end

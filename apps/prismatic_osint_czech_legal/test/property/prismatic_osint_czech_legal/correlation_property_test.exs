defmodule PrismaticOsintCzechLegal.CorrelationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintCzechLegal.Correlation.

  The generated input has the shape the Domain passes: each source maps to a list of records,
  with the IČO and name at the top level or under `:data`. The old properties fed any term,
  which the `is_map/1` guards reject, and failed on every run (GitLab #2123).
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintCzechLegal.Correlation

  @icos ["12345678", "87654321"]

  defp name, do: StreamData.member_of(["Jan Novák", "ACME s.r.o.", "Petr Svoboda"])

  defp record do
    StreamData.one_of([
      StreamData.fixed_map(%{ico: StreamData.member_of(@icos), company_name: name()}),
      StreamData.fixed_map(%{debtor_ico: StreamData.member_of(@icos), debtor_name: name()}),
      StreamData.fixed_map(%{name: name(), role: StreamData.member_of(["plaintiff", "debtor"])}),
      StreamData.fixed_map(%{data: StreamData.fixed_map(%{ico: StreamData.member_of(@icos)})}),
      StreamData.fixed_map(%{data: StreamData.fixed_map(%{debtor_name: name()})}),
      StreamData.constant(%{})
    ])
  end

  # Any subset of the four sources, each answering with up to four records.
  # optional_map/1 instead of map_of/2: drawing unique keys from a four-element
  # space raises StreamData.TooManyDuplicatesError.
  defp results do
    [:commercial_register, :isir, :court_cases, :executors]
    |> Map.new(&{&1, StreamData.list_of(record(), max_length: 4)})
    |> StreamData.optional_map()
  end

  @tag :property
  property "correlate_results/1 returns one company per IČO found in the records" do
    check all(results <- results()) do
      assert {:ok, correlated} = Correlation.correlate_results(results)

      icos = Enum.map(correlated, & &1.ico)
      assert icos == Enum.uniq(icos)
      assert Enum.all?(icos, &(&1 in @icos))
      assert Enum.all?(correlated, &(&1.entity_type == :company))
    end
  end

  @tag :property
  property "correlate_all/1 handles records with and without :data" do
    check all(results <- results()) do
      assert {:ok, correlated} = Correlation.correlate_all(results)

      assert Enum.all?(correlated, &(&1.correlation_strength >= 0.0))
      assert Enum.all?(correlated, &(&1.correlation_strength <= 1.0))
    end
  end
end

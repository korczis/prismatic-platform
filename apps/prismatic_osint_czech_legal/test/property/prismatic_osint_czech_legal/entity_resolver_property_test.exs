defmodule PrismaticOsintCzechLegal.EntityResolverPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintCzechLegal.EntityResolver.

  The generated input has the shape the Domain passes: each source maps to a list of records,
  the name at the top level or under `:data`. The old property fed any term, which the
  `is_map/1` guard rejects, and failed on every run (GitLab #2123).
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintCzechLegal.EntityResolver

  defp name, do: StreamData.member_of(["Jan Novák", "jan  novák", "Petr Svoboda"])

  defp record do
    StreamData.one_of([
      StreamData.fixed_map(%{name: name(), role: StreamData.member_of(["plaintiff", "debtor"])}),
      StreamData.fixed_map(%{debtor_name: name()}),
      StreamData.fixed_map(%{data: StreamData.fixed_map(%{debtor_name: name()})}),
      StreamData.fixed_map(%{data: StreamData.fixed_map(%{role: StreamData.constant("debtor")})}),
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
  property "resolve_person_entities/1 keeps every source that answered" do
    check all(results <- results()) do
      assert {:ok, resolved} = EntityResolver.resolve_person_entities(results)

      sources_in = for {source, [_ | _]} <- results, into: MapSet.new(), do: source

      sources_out =
        for entity <- resolved, source <- Map.keys(entity.sources), into: MapSet.new() do
          source
        end

      assert sources_out == sources_in
      assert Enum.all?(resolved, &(&1.confidence > 0.0 and &1.confidence <= 1.0))
    end
  end
end

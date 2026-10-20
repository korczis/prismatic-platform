defmodule PrismaticOsintCzechLegal.EntityResolverTest do
  @moduledoc """
  Unit tests for `PrismaticOsintCzechLegal.EntityResolver.resolve_person_entities/1`.

  A record keeps the person's name and role at the top level or under `:data`. Reading
  `record.data` raised `KeyError` for a record without `:data`, such as an ISIR record
  `%{debtor_name: ..}` (GitLab #2123).
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintCzechLegal.EntityResolver

  describe "resolve_person_entities/1" do
    test "a record without :data is resolved, not a KeyError" do
      results = %{isir: [%{debtor_name: "Jan Novák"}]}

      assert {:ok, [person]} = EntityResolver.resolve_person_entities(results)

      assert person.name == "jan novák"
      assert person.role == "unknown"
      assert person.sources == %{isir: [%{debtor_name: "Jan Novák"}]}
    end

    test "records of one person from two sources merge under the normalised name" do
      court = %{name: "  Jan   NOVÁK ", role: "defendant"}
      isir = %{data: %{debtor_name: "Jan Novák", role: "debtor"}}
      executors = %{data: %{debtor_name: "jan novák", role: "debtor"}}

      results = %{court_cases: [court], isir: [isir], executors: [executors]}

      assert {:ok, [person]} = EntityResolver.resolve_person_entities(results)

      assert person.name == "jan novák"
      assert person.role == "debtor"
      assert person.sources == %{court_cases: [court], isir: [isir], executors: [executors]}
      # 3 of 4 sources: 3 / 4 * 0.8 + 0.2
      assert person.confidence == 0.8
    end

    test "different people stay apart and confidence grows with the sources" do
      results = %{
        isir: [%{debtor_name: "Jan Novák"}, %{debtor_name: "Eva Malá"}],
        court_cases: [%{name: "Jan Novák"}]
      }

      assert {:ok, people} = EntityResolver.resolve_person_entities(results)

      by_name = Map.new(people, &{&1.name, &1})
      assert Map.keys(by_name) |> Enum.sort() == ["eva malá", "jan novák"]
      assert by_name["jan novák"].confidence == 0.6
      assert by_name["eva malá"].confidence == 0.4
    end

    test "a single record that is not a list is resolved" do
      assert {:ok, [person]} =
               EntityResolver.resolve_person_entities(%{isir: %{debtor_name: "Eva Malá"}})

      assert person.sources == %{isir: [%{debtor_name: "Eva Malá"}]}
    end

    test "no records give no people" do
      assert {:ok, []} = EntityResolver.resolve_person_entities(%{})
      assert {:ok, []} = EntityResolver.resolve_person_entities(%{isir: [], executors: []})
    end
  end
end

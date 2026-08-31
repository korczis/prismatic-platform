defmodule Prismatic.Milestones.AttrsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.Attrs

  doctest Attrs

  describe "get/3" do
    test "prefers the atom key when both shapes are present" do
      assert Attrs.get(%{"title" => "string", title: "atom"}, :title) == "atom"
    end

    test "returns a falsy stored value instead of the default" do
      assert Attrs.get(%{"flag" => false}, :flag, true) == false
    end
  end

  describe "enum/3" do
    test "never creates atoms for unknown input" do
      before = :erlang.system_info(:atom_count)

      assert {:error, "definitely_not_an_atom_yet_xyz"} =
               Attrs.enum("definitely_not_an_atom_yet_xyz", [:a], :a)

      assert :erlang.system_info(:atom_count) == before
    end

    test "is case-insensitive for strings" do
      assert {:ok, :high} = Attrs.enum("HIGH", [:low, :high], :low)
    end

    test "rejects non-string, non-atom input" do
      assert {:error, 12} = Attrs.enum(12, [:a], :a)
    end
  end

  describe "string_list/1 and list/1" do
    test "drops blanks and nils but keeps order" do
      assert Attrs.string_list([" b", nil, "a", ""]) == ["b", "a"]
    end

    test "wraps maps into a one-element list" do
      assert Attrs.list(%{"k" => 1}) == [%{"k" => 1}]
    end
  end

  describe "integer/2 and date/1" do
    test "rejects floats and partial numbers" do
      assert {:error, 1.5} = Attrs.integer(1.5, 0)
      assert {:error, "12abc"} = Attrs.integer("12abc", 0)
    end

    test "passes Date structs through" do
      assert {:ok, ~D[2026-01-02]} = Attrs.date(~D[2026-01-02])
    end
  end
end

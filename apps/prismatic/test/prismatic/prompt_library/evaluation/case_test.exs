defmodule Prismatic.PromptLibrary.Evaluation.CaseTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Evaluation.Case

  describe "new/1 valid input" do
    test "builds a case from a string-keyed map" do
      assert {:ok, %Case{} = c} =
               Case.new(%{
                 "id" => "greeting-1",
                 "variables" => %{"name" => "Ada"},
                 "expected" => "Hello Ada",
                 "assertions" => [%{"type" => "contains", "substring" => "Ada"}],
                 "metadata" => %{"tag" => "smoke"}
               })

      assert c.id == "greeting-1"
      assert c.variables == %{"name" => "Ada"}
      assert c.expected == "Hello Ada"
      assert c.assertions == [%{"type" => "contains", "substring" => "Ada"}]
      assert c.metadata == %{"tag" => "smoke"}
    end

    test "builds a case from an atom-keyed map" do
      assert {:ok, %Case{id: "x", variables: %{a: 1}}} =
               Case.new(%{id: "x", variables: %{a: 1}})
    end

    test "builds a case from a keyword list" do
      assert {:ok, %Case{id: "kw", variables: %{}}} = Case.new(id: "kw", variables: %{})
    end

    test "defaults assertions, metadata and expected" do
      assert {:ok, %Case{assertions: [], metadata: %{}, expected: nil}} =
               Case.new(%{"id" => "d", "variables" => %{}})
    end
  end

  describe "new/1 invalid input" do
    test "missing id" do
      assert {:error, %Error{code: :evaluation_error}} = Case.new(%{"variables" => %{}})
    end

    test "blank id" do
      assert {:error, %Error{code: :evaluation_error}} =
               Case.new(%{"id" => "   ", "variables" => %{}})
    end

    test "non-string id" do
      assert {:error, %Error{code: :evaluation_error}} =
               Case.new(%{"id" => 123, "variables" => %{}})
    end

    test "missing variables" do
      assert {:error, %Error{code: :evaluation_error}} = Case.new(%{"id" => "a"})
    end

    test "non-map variables" do
      assert {:error, %Error{code: :evaluation_error}} =
               Case.new(%{"id" => "a", "variables" => [1, 2]})
    end

    test "non-list assertions" do
      assert {:error, %Error{code: :evaluation_error}} =
               Case.new(%{"id" => "a", "variables" => %{}, "assertions" => %{"not" => "a list"}})
    end

    test "non-map, non-keyword input" do
      assert {:error, %Error{code: :evaluation_error}} = Case.new("nope")
      assert {:error, %Error{code: :evaluation_error}} = Case.new([1, 2, 3])
    end
  end
end

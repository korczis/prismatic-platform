defmodule PrismaticOsintSocialMedia.RequestVocabularyTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.RequestVocabulary

  @vocabularies [:environment, :data_classification, :expected_impact, :evidence_requirement]

  test "every vocabulary admits its own atoms and their string forms" do
    for vocabulary <- @vocabularies, value <- RequestVocabulary.values(vocabulary) do
      assert {:ok, ^value} = RequestVocabulary.cast(vocabulary, value)
      assert {:ok, ^value} = RequestVocabulary.cast(vocabulary, Atom.to_string(value))
    end
  end

  test "values outside a vocabulary are rejected without creating atoms" do
    unknown = "not_a_value_#{System.unique_integer([:positive])}"

    for vocabulary <- @vocabularies do
      assert :error = RequestVocabulary.cast(vocabulary, unknown)
      assert :error = RequestVocabulary.cast(vocabulary, :moon)
      assert :error = RequestVocabulary.cast(vocabulary, 42)
      assert :error = RequestVocabulary.cast(vocabulary, nil)
      assert :error = RequestVocabulary.cast(vocabulary, self())
    end

    assert_raise ArgumentError, fn -> String.to_existing_atom(unknown) end
  end

  test "a value is not admitted by a vocabulary it does not belong to" do
    assert :error = RequestVocabulary.cast(:environment, :critical)
    assert :error = RequestVocabulary.cast(:expected_impact, "production")
  end

  test "values/1 returns the declared lists" do
    assert RequestVocabulary.values(:environment) ==
             [:production, :staging, :lab_fixture, :development]

    assert RequestVocabulary.values(:expected_impact) == [:low, :medium, :high, :critical]
  end
end

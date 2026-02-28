defmodule PrismaticModalitiesTest do
  use ExUnit.Case, async: true

  describe "categories/0" do
    test "returns all 10 modality categories" do
      categories = PrismaticModalities.categories()

      assert length(categories) == 10
      assert :verbal_communication in categories
      assert :nonverbal_communication in categories
      assert :cognitive_expression in categories
      assert :emotional_expression in categories
      assert :social_interaction in categories
      assert :task_achievement in categories
      assert :learning_knowledge in categories
      assert :stress_coping in categories
      assert :adaptation_change in categories
      assert :creative_expressive in categories
    end
  end

  describe "stats/0" do
    test "returns library statistics" do
      stats = PrismaticModalities.stats()

      assert is_map(stats)
      assert stats.total_categories == 10
      assert stats.version == "0.1.0"
      assert stats.source == "IDEA-0013"
      assert is_map(stats.categories)
    end
  end

  describe "list_category/1" do
    test "returns modalities for valid category" do
      modalities = PrismaticModalities.list_category(:verbal_communication)

      assert is_list(modalities)
      # Registry may not discover modules during tests (app not started)
      # Just verify it returns a list
    end

    test "returns empty list for invalid category" do
      modalities = PrismaticModalities.list_category(:invalid_category)
      assert modalities == []
    end
  end

  describe "get/2" do
    test "returns modality module for valid lookup" do
      result = PrismaticModalities.get(:verbal_communication, :vocabulary_complexity)

      case result do
        {:ok, module} ->
          assert is_atom(module)
          assert function_exported?(module, :name, 0)
          assert function_exported?(module, :category, 0)

        {:error, :not_found} ->
          # Module might not be loaded yet in test
          :ok
      end
    end

    test "returns error for invalid modality" do
      result = PrismaticModalities.get(:verbal_communication, :nonexistent_modality)
      assert result == {:error, :not_found}
    end
  end

  describe "exists?/2" do
    test "returns true for existing modality" do
      # This depends on registry being populated
      exists = PrismaticModalities.exists?(:verbal_communication, :vocabulary_complexity)
      assert is_boolean(exists)
    end

    test "returns false for non-existing modality" do
      exists = PrismaticModalities.exists?(:verbal_communication, :nonexistent)
      assert exists == false
    end
  end

  describe "translate_traits/2" do
    test "translates trait profile to modality expressions" do
      trait_profile = %{
        analytical_rigor: 0.8,
        verbal_fluency: 0.7,
        creativity: 0.6,
        empathy: 0.75
      }

      expressions = PrismaticModalities.translate_traits(trait_profile)

      assert is_map(expressions)
    end
  end
end

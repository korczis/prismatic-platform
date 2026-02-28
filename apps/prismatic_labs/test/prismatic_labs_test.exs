defmodule PrismaticLabsTest do
  use ExUnit.Case

  describe "supported_lab_types/0" do
    test "returns all lab types" do
      types = PrismaticLabs.supported_lab_types()
      assert is_list(types)
      assert :playbook in types
      assert :blackboard in types
      assert :lean4 in types
      assert :smalltalk in types
      assert :ollama in types
    end

    test "returns exactly 5 lab types" do
      assert length(PrismaticLabs.supported_lab_types()) == 5
    end

    test "returns atoms" do
      types = PrismaticLabs.supported_lab_types()
      assert Enum.all?(types, &is_atom/1)
    end
  end

  describe "classification_levels/0" do
    test "returns all levels" do
      levels = PrismaticLabs.classification_levels()
      assert is_list(levels)
      assert :public in levels
      assert :internal in levels
      assert :confidential in levels
      assert :secret in levels
      assert :top_secret in levels
    end

    test "returns exactly 5 classification levels" do
      assert length(PrismaticLabs.classification_levels()) == 5
    end

    test "returns atoms" do
      levels = PrismaticLabs.classification_levels()
      assert Enum.all?(levels, &is_atom/1)
    end

    test "returns levels in expected order" do
      levels = PrismaticLabs.classification_levels()
      assert levels == [:public, :internal, :confidential, :secret, :top_secret]
    end
  end
end

defmodule PrismaticLabsTest do
  use ExUnit.Case

  test "supported_lab_types returns all lab types" do
    types = PrismaticLabs.supported_lab_types()
    assert :playbook in types
    assert :blackboard in types
    assert :lean4 in types
    assert :smalltalk in types
  end

  test "classification_levels returns all levels" do
    levels = PrismaticLabs.classification_levels()
    assert :public in levels
    assert :internal in levels
    assert :confidential in levels
    assert :secret in levels
    assert :top_secret in levels
  end
end

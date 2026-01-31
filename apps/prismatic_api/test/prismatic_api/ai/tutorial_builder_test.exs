defmodule PrismaticApi.AI.TutorialBuilderTest do
  @moduledoc """
  Comprehensive tests for AI Tutorial Builder.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.AI.TutorialBuilder
  alias PrismaticApi.Discovery.Registry

  setup do
    case GenServer.whereis(Registry) do
      nil -> start_supervised!(Registry)
      _pid -> :ok
    end

    :ok
  end

  describe "build_getting_started/0" do
    test "returns a valid tutorial struct" do
      tutorial = TutorialBuilder.build_getting_started()

      assert is_map(tutorial)
      assert tutorial.type == :quick_start
      assert is_binary(tutorial.title)
      assert is_binary(tutorial.description)
      assert is_binary(tutorial.estimated_time)
      assert is_list(tutorial.prerequisites)
      assert is_list(tutorial.sections)
      assert is_list(tutorial.next_steps)
    end

    test "title is about getting started" do
      tutorial = TutorialBuilder.build_getting_started()
      assert String.contains?(tutorial.title, "Getting Started")
    end

    test "sections have required fields" do
      tutorial = TutorialBuilder.build_getting_started()

      for section <- tutorial.sections do
        assert Map.has_key?(section, :title)
        assert Map.has_key?(section, :content)
        assert Map.has_key?(section, :code_examples)
        assert Map.has_key?(section, :tips)
      end
    end
  end

  describe "build/1" do
    test "builds quick_start tutorial" do
      tutorial = TutorialBuilder.build(:quick_start)
      assert tutorial.type == :quick_start
    end

    test "builds authentication tutorial" do
      tutorial = TutorialBuilder.build(:authentication)
      assert tutorial.type == :authentication
    end

    test "builds crud_operations tutorial" do
      tutorial = TutorialBuilder.build(:crud_operations)
      assert tutorial.type == :crud_operations
    end

    test "builds search_and_filter tutorial" do
      tutorial = TutorialBuilder.build(:search_and_filter)
      assert tutorial.type == :search_and_filter
    end

    test "builds pagination tutorial" do
      tutorial = TutorialBuilder.build(:pagination)
      assert tutorial.type == :pagination
    end

    test "builds error_handling tutorial" do
      tutorial = TutorialBuilder.build(:error_handling)
      assert tutorial.type == :error_handling
    end

    test "builds best_practices tutorial" do
      tutorial = TutorialBuilder.build(:best_practices)
      assert tutorial.type == :best_practices
    end
  end

  describe "build_all/0" do
    test "returns all tutorial types" do
      tutorials = TutorialBuilder.build_all()
      assert is_list(tutorials)
      assert length(tutorials) == 7
    end

    test "covers all tutorial types" do
      tutorials = TutorialBuilder.build_all()
      types = Enum.map(tutorials, & &1.type)

      assert :quick_start in types
      assert :authentication in types
      assert :crud_operations in types
      assert :error_handling in types
    end
  end

  describe "export/2" do
    setup do
      tutorial = TutorialBuilder.build_getting_started()
      {:ok, tutorial: tutorial}
    end

    test "exports to markdown", %{tutorial: tutorial} do
      markdown = TutorialBuilder.export(tutorial, :markdown)
      assert is_binary(markdown)
      assert String.contains?(markdown, tutorial.title)
    end

    test "exports to json", %{tutorial: tutorial} do
      json = TutorialBuilder.export(tutorial, :json)
      assert {:ok, decoded} = Jason.decode(json)
      assert decoded["type"] == "quick_start"
    end

    test "exports to html", %{tutorial: tutorial} do
      html = TutorialBuilder.export(tutorial, :html)
      assert String.contains?(html, "<!DOCTYPE html>")
    end

    test "default format is markdown", %{tutorial: tutorial} do
      result = TutorialBuilder.export(tutorial)
      assert String.contains?(result, tutorial.title)
    end
  end

  describe "build_index/0" do
    test "returns index page content" do
      index = TutorialBuilder.build_index()
      assert is_binary(index)
      assert String.contains?(index, "# Prismatic API Tutorials")
    end

    test "includes learning path" do
      index = TutorialBuilder.build_index()
      assert String.contains?(index, "Learning Path")
    end
  end
end

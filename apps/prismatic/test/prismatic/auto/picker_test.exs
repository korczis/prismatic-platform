defmodule Prismatic.Auto.PickerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Auto.Picker

  describe "extract_priority/1" do
    test "extracts priority from GitLab labels" do
      assert Picker.extract_priority(["priority::critical", "type::bug"]) == :critical
      assert Picker.extract_priority(["priority::high"]) == :high
      assert Picker.extract_priority(["priority::medium"]) == :medium
      assert Picker.extract_priority(["priority::low"]) == :low
    end

    test "defaults to :medium when no priority label" do
      assert Picker.extract_priority(["enhancement"]) == :medium
      assert Picker.extract_priority([]) == :medium
    end

    test "picks the first matching priority" do
      # Should pick critical (first match)
      assert Picker.extract_priority(["priority::critical", "priority::low"]) == :critical
    end
  end

  describe "eligible?/1" do
    test "eligible with enhancement label and no assignee" do
      issue = %{
        "labels" => [%{"name" => "enhancement"}],
        "assignees" => []
      }

      assert Picker.eligible?(issue)
    end

    test "eligible with bug label" do
      issue = %{
        "labels" => [%{"name" => "bug"}, %{"name" => "priority::high"}],
        "assignees" => []
      }

      assert Picker.eligible?(issue)
    end

    test "eligible with type::feature scoped label" do
      issue = %{
        "labels" => [%{"name" => "type::feature"}],
        "assignees" => []
      }

      assert Picker.eligible?(issue)
    end

    test "not eligible with security label" do
      issue = %{
        "labels" => [%{"name" => "enhancement"}, %{"name" => "security"}],
        "assignees" => []
      }

      refute Picker.eligible?(issue)
    end

    test "not eligible with manual-only label" do
      issue = %{
        "labels" => [%{"name" => "bug"}, %{"name" => "manual-only"}],
        "assignees" => []
      }

      refute Picker.eligible?(issue)
    end

    test "not eligible with blocked label" do
      issue = %{
        "labels" => [%{"name" => "feature"}, %{"name" => "blocked"}],
        "assignees" => []
      }

      refute Picker.eligible?(issue)
    end

    test "not eligible without any eligible label" do
      issue = %{
        "labels" => [%{"name" => "priority::high"}],
        "assignees" => []
      }

      refute Picker.eligible?(issue)
    end

    test "not eligible when assigned (by default)" do
      issue = %{
        "labels" => [%{"name" => "enhancement"}],
        "assignees" => [%{"username" => "someone"}]
      }

      refute Picker.eligible?(issue)
    end

    test "eligible when assigned with include_assigned option" do
      issue = %{
        "labels" => [%{"name" => "enhancement"}],
        "assignees" => [%{"username" => "someone"}]
      }

      assert Picker.eligible?(issue, %{include_assigned: true})
    end

    test "handles string labels (not map)" do
      issue = %{
        "labels" => ["enhancement", "priority::high"],
        "assignees" => []
      }

      assert Picker.eligible?(issue)
    end

    test "handles missing labels key" do
      issue = %{"assignees" => []}

      refute Picker.eligible?(issue)
    end
  end
end

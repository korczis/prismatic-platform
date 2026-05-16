defmodule PrismaticClaude.Diff.SemanticTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Diff.Semantic

  doctest PrismaticClaude.Diff.Semantic

  doctest Semantic

  describe "diff/2" do
    test "generates add operation for new keys" do
      old = %{"name" => "agent-a"}
      new = %{"name" => "agent-a", "version" => 1}

      diff = Semantic.diff(old, new)

      assert {:add, "/version", 1} in diff
    end

    test "generates remove operation for deleted keys" do
      old = %{"name" => "agent-a", "version" => 1}
      new = %{"name" => "agent-a"}

      diff = Semantic.diff(old, new)

      assert {:remove, "/version", 1} in diff
    end

    test "generates replace operation for changed values" do
      old = %{"version" => 1}
      new = %{"version" => 2}

      diff = Semantic.diff(old, new)

      assert {:replace, "/version", 2} in diff
    end

    test "handles nested map changes" do
      old = %{"config" => %{"timeout" => 30}}
      new = %{"config" => %{"timeout" => 60, "retries" => 3}}

      diff = Semantic.diff(old, new)

      assert {:replace, "/config/timeout", 60} in diff
      assert {:add, "/config/retries", 3} in diff
    end

    test "returns empty list for identical maps" do
      map = %{"name" => "test", "version" => 1}

      diff = Semantic.diff(map, map)

      assert diff == []
    end
  end

  describe "merge/3" do
    test "merges non-conflicting changes successfully" do
      base = %{"name" => "agent-a", "version" => 1}
      current = %{"name" => "agent-a", "version" => 2}
      patch = %{"name" => "agent-a", "version" => 1, "new_field" => "value"}

      assert {:ok, merged} = Semantic.merge(base, current, patch)
      assert merged["version"] == 2
      assert merged["new_field"] == "value"
    end

    test "detects conflicts when both sides modify same field" do
      base = %{"version" => 1}
      current = %{"version" => 2}
      patch = %{"version" => 3}

      assert {:conflict, ["/version"], _partial} = Semantic.merge(base, current, patch)
    end

    test "allows identical changes (no conflict)" do
      base = %{"version" => 1}
      current = %{"version" => 2}
      patch = %{"version" => 2}

      assert {:ok, merged} = Semantic.merge(base, current, patch)
      assert merged["version"] == 2
    end

    test "handles nested map merges" do
      base = %{"config" => %{"timeout" => 30}}
      current = %{"config" => %{"timeout" => 30, "retries" => 3}}
      patch = %{"config" => %{"timeout" => 30, "max_conn" => 10}}

      assert {:ok, merged} = Semantic.merge(base, current, patch)
      assert merged["config"]["retries"] == 3
      assert merged["config"]["max_conn"] == 10
      assert merged["config"]["timeout"] == 30
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_input} = Semantic.merge("not a map", %{}, %{})
      assert {:error, :invalid_input} = Semantic.merge(%{}, "not a map", %{})
      assert {:error, :invalid_input} = Semantic.merge(%{}, %{}, "not a map")
    end

    test "handles add/remove operations without conflict" do
      base = %{"a" => 1, "b" => 2}
      current = %{"a" => 1, "b" => 2, "c" => 3}
      patch = %{"a" => 1}

      assert {:ok, merged} = Semantic.merge(base, current, patch)
      assert merged["a"] == 1
      assert merged["c"] == 3
      assert Map.has_key?(merged, "b") == false
    end

    test "complex real-world agent spec merge" do
      base = %{
        "agent" => %{
          "name" => "test-agent",
          "version" => 1,
          "traits" => %{"precision" => 0.8}
        }
      }

      current = %{
        "agent" => %{
          "name" => "test-agent",
          "version" => 2,
          "traits" => %{"precision" => 0.8, "creativity" => 0.5}
        }
      }

      patch = %{
        "agent" => %{
          "name" => "test-agent",
          "version" => 1,
          "traits" => %{"precision" => 0.9},
          "tools" => ["blackboard", "replay"]
        }
      }

      assert {:ok, merged} = Semantic.merge(base, current, patch)
      assert merged["agent"]["version"] == 2
      assert merged["agent"]["traits"]["precision"] == 0.9
      assert merged["agent"]["traits"]["creativity"] == 0.5
      assert merged["agent"]["tools"] == ["blackboard", "replay"]
    end
  end

  describe "apply_patches/2" do
    test "applies add operation" do
      base = %{"name" => "test"}
      patches = [{:add, "/version", 1}]

      result = Semantic.apply_patches(base, patches)

      assert result["version"] == 1
    end

    test "applies remove operation" do
      base = %{"name" => "test", "version" => 1}
      patches = [{:remove, "/version", 1}]

      result = Semantic.apply_patches(base, patches)

      assert Map.has_key?(result, "version") == false
    end

    test "applies replace operation" do
      base = %{"version" => 1}
      patches = [{:replace, "/version", 2}]

      result = Semantic.apply_patches(base, patches)

      assert result["version"] == 2
    end

    test "applies multiple operations in sequence" do
      base = %{"a" => 1}

      patches = [
        {:add, "/b", 2},
        {:replace, "/a", 10},
        {:add, "/c", 3}
      ]

      result = Semantic.apply_patches(base, patches)

      assert result["a"] == 10
      assert result["b"] == 2
      assert result["c"] == 3
    end

    test "applies nested operations" do
      base = %{"config" => %{"timeout" => 30}}
      patches = [{:add, "/config/retries", 3}]

      result = Semantic.apply_patches(base, patches)

      assert result["config"]["timeout"] == 30
      assert result["config"]["retries"] == 3
    end
  end

  describe "preview/2" do
    test "generates human-readable diff preview" do
      base = %{"name" => "test", "version" => 1}

      patches = [
        {:replace, "/version", 2},
        {:add, "/new_field", "value"}
      ]

      preview = Semantic.preview(base, patches)

      assert preview =~ "~ /version: 2"
      assert preview =~ "+ /new_field: \"value\""
    end

    test "shows remove operations" do
      base = %{"name" => "test", "version" => 1}
      patches = [{:remove, "/version", 1}]

      preview = Semantic.preview(base, patches)

      assert preview =~ "- /version: 1"
    end

    test "returns empty string for no patches" do
      base = %{"name" => "test"}
      patches = []

      preview = Semantic.preview(base, patches)

      assert preview == ""
    end
  end

  describe "telemetry" do
    test "emits preview telemetry on successful merge" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic_claude, :diff, :preview]
        ])

      base = %{"version" => 1}
      current = %{"version" => 2}
      patch = %{"version" => 1, "new" => "field"}

      Semantic.merge(base, current, patch)

      assert_receive {[:prismatic_claude, :diff, :preview], ^ref, %{count: 1}, metadata}
      assert metadata.conflicts == 0
      assert metadata.applied > 0
    end

    test "emits preview telemetry on conflict" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic_claude, :diff, :preview]
        ])

      base = %{"version" => 1}
      current = %{"version" => 2}
      patch = %{"version" => 3}

      Semantic.merge(base, current, patch)

      assert_receive {[:prismatic_claude, :diff, :preview], ^ref, %{count: 1}, metadata}
      assert metadata.conflicts > 0
    end
  end

  describe "edge cases" do
    test "handles empty maps" do
      assert {:ok, %{}} = Semantic.merge(%{}, %{}, %{})
    end

    test "handles base = current (no current changes)" do
      base = %{"version" => 1}
      patch = %{"version" => 2}

      assert {:ok, merged} = Semantic.merge(base, base, patch)
      assert merged["version"] == 2
    end

    test "handles base = patch (no patch changes)" do
      base = %{"version" => 1}
      current = %{"version" => 2}

      assert {:ok, merged} = Semantic.merge(base, current, base)
      assert merged["version"] == 2
    end

    test "handles deeply nested structures" do
      base = %{"a" => %{"b" => %{"c" => 1}}}
      current = %{"a" => %{"b" => %{"c" => 1, "d" => 2}}}
      patch = %{"a" => %{"b" => %{"c" => 1, "e" => 3}}}

      assert {:ok, merged} = Semantic.merge(base, current, patch)
      assert merged["a"]["b"]["c"] == 1
      assert merged["a"]["b"]["d"] == 2
      assert merged["a"]["b"]["e"] == 3
    end
  end
end

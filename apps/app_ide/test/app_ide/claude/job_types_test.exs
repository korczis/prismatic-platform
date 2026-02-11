defmodule AppIde.Claude.JobTypesTest do
  use ExUnit.Case, async: true

  alias AppIde.Claude.JobTypes

  describe "valid_types/0" do
    test "returns all four supported types" do
      types = JobTypes.valid_types()

      assert :analyze in types
      assert :suggest_diff in types
      assert :apply_patch in types
      assert :explain_changes in types
      assert length(types) == 4
    end
  end

  describe "valid_type?/1" do
    test "returns true for supported types" do
      assert JobTypes.valid_type?(:analyze)
      assert JobTypes.valid_type?(:suggest_diff)
      assert JobTypes.valid_type?(:apply_patch)
      assert JobTypes.valid_type?(:explain_changes)
    end

    test "returns false for unsupported types" do
      refute JobTypes.valid_type?(:unknown)
      refute JobTypes.valid_type?(:shell_exec)
      refute JobTypes.valid_type?("analyze")
    end
  end

  describe "build/1" do
    test "builds analyze job spec" do
      params = %{
        type: :analyze,
        workspace: "/tmp/test-workspace",
        file_path: "lib/app.ex"
      }

      assert {:ok, spec} = JobTypes.build(params)
      assert spec.type == :analyze
      assert spec.workspace == "/tmp/test-workspace"
      assert is_binary(spec.prompt)
      assert String.contains?(spec.prompt, "lib/app.ex")
      assert "Read" in spec.allowed_tools
      assert "Edit" not in spec.allowed_tools
      assert is_integer(spec.timeout_ms)
      assert spec.max_turns == 3
    end

    test "builds suggest_diff job spec with Edit tool allowed" do
      params = %{
        type: :suggest_diff,
        workspace: "/tmp/test-workspace",
        file_path: "lib/app.ex",
        context: "Add error handling"
      }

      assert {:ok, spec} = JobTypes.build(params)
      assert spec.type == :suggest_diff
      assert "Edit" in spec.allowed_tools
      assert String.contains?(spec.prompt, "Add error handling")
    end

    test "builds apply_patch job spec with diff content" do
      diff = """
      --- a/lib/app.ex
      +++ b/lib/app.ex
      @@ -1,3 +1,4 @@
       defmodule App do
      +  require Logger
         def hello, do: :world
       end
      """

      params = %{
        type: :apply_patch,
        workspace: "/tmp/test-workspace",
        file_path: "lib/app.ex",
        diff: diff
      }

      assert {:ok, spec} = JobTypes.build(params)
      assert spec.type == :apply_patch
      assert "Write" in spec.allowed_tools
      assert String.contains?(spec.prompt, "require Logger")
    end

    test "builds explain_changes job spec" do
      params = %{
        type: :explain_changes,
        workspace: "/tmp/test-workspace",
        file_path: "lib/app.ex",
        diff: "+ new line",
        context: "refactoring session"
      }

      assert {:ok, spec} = JobTypes.build(params)
      assert spec.type == :explain_changes
      assert String.contains?(spec.prompt, "refactoring session")
      assert String.contains?(spec.prompt, "new line")
    end

    test "respects custom model parameter" do
      params = %{
        type: :analyze,
        workspace: "/tmp/ws",
        model: "sonnet"
      }

      assert {:ok, spec} = JobTypes.build(params)
      assert spec.model == "sonnet"
    end

    test "respects custom max_turns parameter" do
      params = %{
        type: :analyze,
        workspace: "/tmp/ws",
        max_turns: 10
      }

      assert {:ok, spec} = JobTypes.build(params)
      assert spec.max_turns == 10
    end

    test "returns error for invalid job type" do
      params = %{type: :dangerous_thing, workspace: "/tmp/ws"}
      assert {:error, {:invalid_job_type, :dangerous_thing}} = JobTypes.build(params)
    end

    test "returns error for missing type" do
      params = %{workspace: "/tmp/ws"}
      assert {:error, :missing_type} = JobTypes.build(params)
    end
  end

  describe "timeout_for/1" do
    test "returns specific timeouts for each type" do
      assert JobTypes.timeout_for(:analyze) == 120_000
      assert JobTypes.timeout_for(:suggest_diff) == 120_000
      assert JobTypes.timeout_for(:apply_patch) == 180_000
      assert JobTypes.timeout_for(:explain_changes) == 90_000
    end

    test "returns default timeout for unknown type" do
      assert JobTypes.timeout_for(:unknown) == 120_000
    end
  end

  describe "prompt construction" do
    test "analyze prompt includes file path when provided" do
      params = %{type: :analyze, workspace: "/tmp/ws", file_path: "src/main.ex"}
      {:ok, spec} = JobTypes.build(params)
      assert String.contains?(spec.prompt, "src/main.ex")
    end

    test "analyze prompt includes context when provided" do
      params = %{type: :analyze, workspace: "/tmp/ws", context: "focus on performance"}
      {:ok, spec} = JobTypes.build(params)
      assert String.contains?(spec.prompt, "focus on performance")
    end

    test "prompt omits empty optional fields" do
      params = %{type: :analyze, workspace: "/tmp/ws"}
      {:ok, spec} = JobTypes.build(params)
      refute String.contains?(spec.prompt, "File:")
      refute String.contains?(spec.prompt, "Context:")
    end
  end

  describe "tool allowlists" do
    test "analyze has read-only tools" do
      {:ok, spec} = JobTypes.build(%{type: :analyze, workspace: "/tmp/ws"})
      assert "Read" in spec.allowed_tools
      assert "Glob" in spec.allowed_tools
      assert "Grep" in spec.allowed_tools
      refute "Edit" in spec.allowed_tools
      refute "Write" in spec.allowed_tools
      refute "Bash" in spec.allowed_tools
    end

    test "suggest_diff includes Edit but not Write" do
      {:ok, spec} = JobTypes.build(%{type: :suggest_diff, workspace: "/tmp/ws"})
      assert "Edit" in spec.allowed_tools
      refute "Write" in spec.allowed_tools
    end

    test "apply_patch includes Write" do
      {:ok, spec} = JobTypes.build(%{type: :apply_patch, workspace: "/tmp/ws"})
      assert "Write" in spec.allowed_tools
      assert "Edit" in spec.allowed_tools
    end

    test "no job type allows Bash" do
      for type <- JobTypes.valid_types() do
        {:ok, spec} = JobTypes.build(%{type: type, workspace: "/tmp/ws"})
        refute "Bash" in spec.allowed_tools, "#{type} should not allow Bash"
      end
    end
  end
end

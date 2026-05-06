defmodule Mix.Tasks.Aiad.Commands.ValidateOrchestrationTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Aiad.Commands.ValidateOrchestration, as: Validator

  @block_begin "<!-- ORCHESTRATION_FANOUT:BEGIN -->"
  @block_end "<!-- ORCHESTRATION_FANOUT:END -->"

  describe "parse_metadata/1" do
    test "extracts single agent binding from inline markdown format" do
      content = """
      # /auto - Autonomous Development Command

      **Command**: `/auto` **Agent**: `autonomous-evolution-commander` **Category**: automation
      """

      meta = Validator.parse_metadata(content)
      assert meta.agent == "autonomous-evolution-commander"
    end

    test "extracts agent_id alongside agent" do
      content = """
      ```yaml
      command-spec:
        id: mcp
        agent_id: "mcp-evolution-coordinator"
      ```
      """

      meta = Validator.parse_metadata(content)
      assert meta.agent == "mcp-evolution-coordinator"
    end

    test "extracts agent from YAML-style frontmatter" do
      content = """
      ---
      agent: unified-orchestrator
      category: orchestration
      ---

      # /orchestrate
      """

      meta = Validator.parse_metadata(content)
      assert meta.agent == "unified-orchestrator"
      assert meta.category == "orchestration"
    end

    test "detects multi-agent lists" do
      content = """
      ---
      agents:
        - strategic-command
        - tactical-command
      primary_agents:
        - alpha
      ---
      """

      meta = Validator.parse_metadata(content)
      assert meta.agents == true
      assert meta.primary_agents == true
      assert meta.supporting_agents == false
    end

    test "detects Task in allowed-tools" do
      content = ~s|"allowed-tools": "Task, Read, Bash"|

      meta = Validator.parse_metadata(content)
      assert meta.task_in_tools == true
    end

    test "Task-in-tools is case-insensitive on key" do
      content = ~s|tools: ["Task", "Read"]|

      meta = Validator.parse_metadata(content)
      assert meta.task_in_tools == true
    end

    test "no task in tools when only Read/Write present" do
      content = ~s|"allowed-tools": "Read, Write, Bash"|

      meta = Validator.parse_metadata(content)
      assert meta.task_in_tools == false
    end

    test "detects coordination and orchestration metadata" do
      content_a = "## Coordination\nfoo: bar\n  coordination: required\n"
      content_b = "  orchestration: enabled\n"

      assert Validator.parse_metadata(content_a).coordination == true
      assert Validator.parse_metadata(content_b).orchestration_field == true
    end
  end

  describe "eligible?/1" do
    test "single agent binding triggers eligibility" do
      meta = %{
        agent: "fix-specialist",
        agents: false,
        primary_agents: false,
        supporting_agents: false,
        specialist_agents: false,
        coordination: false,
        orchestration_field: false,
        task_in_tools: false,
        category: nil
      }

      assert Validator.eligible?(meta)
    end

    test "Task in tools triggers eligibility even without agent" do
      meta = base_meta() |> Map.put(:task_in_tools, true)
      assert Validator.eligible?(meta)
    end

    test "orchestration-class category triggers eligibility" do
      assert Validator.eligible?(base_meta() |> Map.put(:category, "orchestration"))
      assert Validator.eligible?(base_meta() |> Map.put(:category, "crisis-management"))
      assert Validator.eligible?(base_meta() |> Map.put(:category, "fix"))
    end

    test "non-orchestration category does NOT trigger eligibility on its own" do
      refute Validator.eligible?(base_meta() |> Map.put(:category, "documentation"))
      refute Validator.eligible?(base_meta() |> Map.put(:category, "demo"))
    end

    test "completely empty metadata is not eligible" do
      refute Validator.eligible?(base_meta())
    end
  end

  describe "has_fanout_block?/1" do
    test "true when both markers present" do
      content = "header\n#{@block_begin}\nbody\n#{@block_end}\nfooter"
      assert Validator.has_fanout_block?(content)
    end

    test "false when only begin marker present" do
      content = "header\n#{@block_begin}\nbody\nno-end-here"
      refute Validator.has_fanout_block?(content)
    end

    test "false when only end marker present" do
      content = "header\nbody\n#{@block_end}\nfooter"
      refute Validator.has_fanout_block?(content)
    end

    test "false on empty content" do
      refute Validator.has_fanout_block?("")
    end
  end

  describe "render_block/3" do
    test "produces a block with markers and command-specific min/max" do
      block = Validator.render_block("auto", 4, 8)

      assert String.contains?(block, @block_begin)
      assert String.contains?(block, @block_end)
      assert String.contains?(block, "min_agents: 4")
      assert String.contains?(block, "max_agents: 8")
      assert String.contains?(block, "/auto")
      assert String.contains?(block, "MANDATORY FIRST ACTION")
      assert String.contains?(block, "Selection algorithm")
      assert String.contains?(block, "protocol_ref:")
    end

    test "contains the FORBIDDEN anti-patterns section" do
      block = Validator.render_block("orchestrate", 4, 8)
      assert String.contains?(block, "Anti-patterns")
      assert String.contains?(block, "FORBIDDEN")
      assert String.contains?(block, "Sequential agent launches")
    end
  end

  describe "inject_block/2 insertion points" do
    setup do
      block = Validator.render_block("test-cmd", 3, 6)
      %{block: block}
    end

    test "inserts after YAML frontmatter when present", %{block: block} do
      content = """
      ---
      agent: foo
      category: orchestration
      ---

      # /test-cmd

      Body content.
      """

      result = Validator.inject_block(content, block)

      # Frontmatter must remain at top
      assert String.starts_with?(result, "---\n")
      # Block must appear after the closing frontmatter `---` and before the heading
      block_pos = :binary.match(result, @block_begin) |> elem(0)
      heading_pos = :binary.match(result, "# /test-cmd") |> elem(0)
      # closing --- of frontmatter
      [first_dashes, second_dashes] =
        :binary.matches(result, "---\n") |> Enum.take(2) |> Enum.map(&elem(&1, 0))

      assert second_dashes > first_dashes
      assert block_pos > second_dashes
      assert heading_pos > block_pos
    end

    test "inserts before first heading when no frontmatter", %{block: block} do
      content = """
      # /test-cmd

      Body content.
      """

      result = Validator.inject_block(content, block)

      # Block precedes heading
      block_pos = :binary.match(result, @block_begin) |> elem(0)
      heading_pos = :binary.match(result, "# /test-cmd") |> elem(0)
      assert block_pos < heading_pos
    end

    test "is idempotent: re-injection does not duplicate", %{block: block} do
      content = "# /test-cmd\n\nBody."
      once = Validator.inject_block(content, block)
      twice = Validator.inject_block(once, block)

      # Only one BEGIN marker
      occurrences = String.split(twice, @block_begin) |> length() |> Kernel.-(1)
      assert occurrences == 1, "expected exactly one fanout block, got #{occurrences}"
      assert once == twice
    end

    test "prepends when no frontmatter and no heading", %{block: block} do
      content = "Just plain text without structure."
      result = Validator.inject_block(content, block)

      # Block must appear before the plain content
      block_pos = :binary.match(result, @block_begin) |> elem(0)
      content_pos = :binary.match(result, "Just plain text") |> elem(0)
      assert block_pos < content_pos
    end
  end

  describe "golden tests for critical commands" do
    @command_specs [
      {"orchestrate", 4, 8},
      {"archer-supreme", 6, 12},
      {"auto", 4, 8},
      {"fix", 3, 6},
      {"emergency", 5, 10},
      {"agents", 2, 4}
    ]

    for {cmd, min, max} <- @command_specs do
      test "render_block #{cmd} has min=#{min} max=#{max}" do
        block = Validator.render_block(unquote(cmd), unquote(min), unquote(max))

        assert String.contains?(block, "min_agents: #{unquote(min)}")
        assert String.contains?(block, "max_agents: #{unquote(max)}")
        assert String.contains?(block, "/#{unquote(cmd)}")
      end
    end
  end

  describe "regression: live command files contain fanout block" do
    @critical_commands ~w(orchestrate auto archer-supreme fix code test
                          investigate deploy emergency evolve auto-pro
                          auto-ultimate orchestrate-enhanced archer-supreme-dx
                          quality-enforce seadf mcp agents)

    for cmd <- @critical_commands do
      test "/#{cmd} carries the fanout block in .aiad/commands" do
        path =
          [umbrella_root(), ".aiad/commands", "#{unquote(cmd)}.cmd.md"]
          |> Path.join()

        if File.exists?(path) do
          content = File.read!(path)

          assert Validator.has_fanout_block?(content),
                 "Command /#{unquote(cmd)} at #{path} is missing the fanout block. " <>
                   "Run: mix aiad.commands.validate_orchestration --apply"
        end
      end
    end
  end

  defp umbrella_root do
    File.cwd!()
    |> find_umbrella_root()
  end

  defp find_umbrella_root(dir) do
    cond do
      File.exists?(Path.join(dir, ".aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md")) ->
        dir

      dir == "/" ->
        File.cwd!()

      true ->
        find_umbrella_root(Path.dirname(dir))
    end
  end

  defp base_meta do
    %{
      agent: nil,
      agents: false,
      primary_agents: false,
      supporting_agents: false,
      specialist_agents: false,
      coordination: false,
      orchestration_field: false,
      task_in_tools: false,
      category: nil
    }
  end
end

# Stack Mode QA Testing Pattern

**Pattern ID**: `stack-mode-qa` **Version**: 1.0.0 **Domain**: QA and Testing Infrastructure
**Classification**: P0 ABSOLUTE

`pattern-spec yaml id: "stack-mode-qa" version: "1.0.0" type: "quality_assurance" domain: "qa_testing" source_pattern: "stack-based-conversation-mode" propagation: confidence: 0.96 adaptations: - "ExUnit test structure" - "Property-based testing" - "Contract testing" quality_indicators: - "Frame immutability tests" - "Stack operation tests" - "Behavioral rule enforcement tests"`

## Pattern Description

Comprehensive QA testing infrastructure for Stack-Based Conversation Mode, ensuring all behavioral
rules, operations, and invariants are properly tested and verified.

## ExUnit Test Suite

### Frame Immutability Tests

```elixir
defmodule StackMode.FrameImmutabilityTest do
  @moduledoc """
  Tests for frame immutability - P0 ABSOLUTE requirement.
  """
  use ExUnit.Case, async: true

  alias StackMode.Frame

  describe "frame creation" do
    test "creates frame with all required fields" do
      frame = Frame.new(1, "user input", "response", ["assumption1"], ["decision1"])

      assert frame.id == 1
      assert frame.user_input_summary == "user input"
      assert frame.assistant_output_summary == "response"
      assert frame.assumptions == ["assumption1"]
      assert frame.decisions == ["decision1"]
    end

    test "frame is immutable after creation" do
      frame = Frame.new(1, "input", "output", [], [])

      # Attempting to modify should return error
      assert {:error, :immutable} = Frame.update(frame, :user_input_summary, "new input")
      assert {:error, :immutable} = Frame.update(frame, :assumptions, ["new"])
    end

    test "frame ID cannot be changed" do
      frame = Frame.new(1, "input", "output", [], [])
      assert {:error, :immutable} = Frame.update(frame, :id, 999)
    end
  end

  describe "frame equality" do
    test "frames with same content are equal" do
      frame1 = Frame.new(1, "input", "output", ["a"], ["d"])
      frame2 = Frame.new(1, "input", "output", ["a"], ["d"])
      assert frame1 == frame2
    end

    test "frames with different IDs are not equal" do
      frame1 = Frame.new(1, "input", "output", [], [])
      frame2 = Frame.new(2, "input", "output", [], [])
      refute frame1 == frame2
    end
  end
end
```

### Stack Operation Tests

```elixir
defmodule StackMode.StackOperationsTest do
  @moduledoc """
  Tests for stack operations: push, pop, fork, checkpoint, goto.
  """
  use ExUnit.Case, async: true

  alias StackMode.{Stack, Frame}

  setup do
    frames = [
      Frame.new(0, "init", "session started", [], ["session initialized"]),
      Frame.new(1, "first request", "first response", ["a1"], ["d1"]),
      Frame.new(2, "second request", "second response", ["a2"], ["d2"]),
      Frame.new(3, "third request", "third response", ["a3"], ["d3"]),
      Frame.new(4, "fourth request", "fourth response", ["a4"], ["d4"])
    ]

    {:ok, stack: Stack.new(frames)}
  end

  describe "/stack operation" do
    test "returns all frames in order", %{stack: stack} do
      result = Stack.list(stack)
      assert length(result) == 5
      assert Enum.map(result, & &1.id) == [0, 1, 2, 3, 4]
    end

    test "empty stack returns empty list" do
      empty_stack = Stack.new([])
      assert Stack.list(empty_stack) == []
    end
  end

  describe "/frame N operation" do
    test "returns frame by ID", %{stack: stack} do
      {:ok, frame} = Stack.get_frame(stack, 2)
      assert frame.id == 2
      assert frame.user_input_summary == "second request"
    end

    test "returns error for non-existent frame", %{stack: stack} do
      assert {:error, :not_found} = Stack.get_frame(stack, 99)
    end

    test "returns error for negative frame ID", %{stack: stack} do
      assert {:error, :invalid_frame_id} = Stack.get_frame(stack, -1)
    end
  end

  describe "/pop N operation" do
    test "removes last N frames", %{stack: stack} do
      {:ok, new_stack} = Stack.pop(stack, 2)
      result = Stack.list(new_stack)

      assert length(result) == 3
      assert Enum.map(result, & &1.id) == [0, 1, 2]
    end

    test "accessing popped frame returns error", %{stack: stack} do
      {:ok, new_stack} = Stack.pop(stack, 2)

      assert {:error, :not_in_active_stack} = Stack.get_frame(new_stack, 3)
      assert {:error, :not_in_active_stack} = Stack.get_frame(new_stack, 4)
    end

    test "cannot pop more frames than exist", %{stack: stack} do
      assert {:error, :insufficient_frames} = Stack.pop(stack, 10)
    end

    test "pop 0 returns unchanged stack", %{stack: stack} do
      {:ok, new_stack} = Stack.pop(stack, 0)
      assert Stack.list(new_stack) == Stack.list(stack)
    end

    test "reverts state after pop", %{stack: stack} do
      {:ok, new_stack} = Stack.pop(stack, 2)

      # Assumptions and decisions from popped frames should not be accessible
      all_decisions = Stack.all_decisions(new_stack)
      refute "d3" in all_decisions
      refute "d4" in all_decisions
    end
  end

  describe "/fork N operation" do
    test "creates new branch from frame N", %{stack: stack} do
      {:ok, forked} = Stack.fork(stack, 2)
      result = Stack.list(forked)

      assert length(result) == 3
      assert Enum.map(result, & &1.id) == [0, 1, 2]
    end

    test "frames after N are not accessible", %{stack: stack} do
      {:ok, forked} = Stack.fork(stack, 2)

      assert {:error, :not_in_active_stack} = Stack.get_frame(forked, 3)
      assert {:error, :not_in_active_stack} = Stack.get_frame(forked, 4)
    end

    test "fork from frame 0 keeps only initialization", %{stack: stack} do
      {:ok, forked} = Stack.fork(stack, 0)
      result = Stack.list(forked)

      assert length(result) == 1
      assert hd(result).id == 0
    end

    test "fork from non-existent frame returns error", %{stack: stack} do
      assert {:error, :frame_not_found} = Stack.fork(stack, 99)
    end
  end

  describe "/checkpoint operation" do
    test "creates named checkpoint at current state", %{stack: stack} do
      {:ok, stack_with_checkpoint} = Stack.checkpoint(stack, "decision_point")

      checkpoints = Stack.list_checkpoints(stack_with_checkpoint)
      assert "decision_point" in checkpoints
    end

    test "overwrites existing checkpoint with same name", %{stack: stack} do
      {:ok, stack1} = Stack.checkpoint(stack, "point1")
      {:ok, stack2} = Stack.pop(stack1, 2)
      {:ok, stack3} = Stack.checkpoint(stack2, "point1")

      {:ok, restored} = Stack.goto(stack3, "point1")
      assert length(Stack.list(restored)) == 3
    end
  end

  describe "/goto operation" do
    test "restores stack to checkpoint state", %{stack: stack} do
      # Create checkpoint at 5 frames
      {:ok, with_checkpoint} = Stack.checkpoint(stack, "before_changes")

      # Pop 2 frames
      {:ok, modified} = Stack.pop(with_checkpoint, 2)
      assert length(Stack.list(modified)) == 3

      # Restore to checkpoint
      {:ok, restored} = Stack.goto(modified, "before_changes")
      assert length(Stack.list(restored)) == 5
    end

    test "returns error for non-existent checkpoint", %{stack: stack} do
      assert {:error, :checkpoint_not_found} = Stack.goto(stack, "nonexistent")
    end

    test "checkpoint survives operations", %{stack: stack} do
      {:ok, with_checkpoint} = Stack.checkpoint(stack, "original")
      {:ok, forked} = Stack.fork(with_checkpoint, 1)
      {:ok, restored} = Stack.goto(forked, "original")

      assert length(Stack.list(restored)) == 5
    end
  end
end
```

### Behavioral Rule Tests

```elixir
defmodule StackMode.BehavioralRulesTest do
  @moduledoc """
  Tests for behavioral rules - NON-NEGOTIABLE requirements.
  """
  use ExUnit.Case, async: true

  alias StackMode.{Stack, Frame, Context}

  describe "rule 1: frame immutability" do
    test "frames cannot be modified once created" do
      frame = Frame.new(1, "input", "output", [], [])
      assert {:error, :immutable} = Frame.modify(frame, :user_input_summary, "new")
    end
  end

  describe "rule 2: stack-only context" do
    test "active state defined only by current stack" do
      frames = create_test_frames(5)
      stack = Stack.new(frames)
      {:ok, popped} = Stack.pop(stack, 2)

      context = Context.build(popped)

      # Only frames 0-2 should be in context
      assert length(context.assumptions) == 3
      assert context.frame_count == 3
    end

    test "popped frames not included in context" do
      frames = create_test_frames(5)
      stack = Stack.new(frames)
      {:ok, popped} = Stack.pop(stack, 2)

      # Frame 3 and 4 assumptions should not be accessible
      all_assumptions = Stack.all_assumptions(popped)
      refute "assumption_3" in all_assumptions
      refute "assumption_4" in all_assumptions
    end
  end

  describe "rule 3: no cross-branch merging" do
    test "forked branches have independent state" do
      frames = create_test_frames(5)
      stack = Stack.new(frames)

      # Create two branches from frame 2
      {:ok, branch_a} = Stack.fork(stack, 2)
      {:ok, branch_b} = Stack.fork(stack, 2)

      # Add different frames to each branch
      {:ok, branch_a_extended} = Stack.push(branch_a, Frame.new(3, "a_input", "a_output", ["a_assumption"], []))
      {:ok, branch_b_extended} = Stack.push(branch_b, Frame.new(3, "b_input", "b_output", ["b_assumption"], []))

      # Branches should not share new assumptions
      a_assumptions = Stack.all_assumptions(branch_a_extended)
      b_assumptions = Stack.all_assumptions(branch_b_extended)

      assert "a_assumption" in a_assumptions
      refute "b_assumption" in a_assumptions

      assert "b_assumption" in b_assumptions
      refute "a_assumption" in b_assumptions
    end
  end

  describe "rule 4: explicit state dependencies" do
    test "accessing popped frame returns explicit error" do
      frames = create_test_frames(5)
      stack = Stack.new(frames)
      {:ok, popped} = Stack.pop(stack, 2)

      result = Stack.get_frame(popped, 4)

      assert {:error, :not_in_active_stack} = result
    end

    test "error message indicates frame is no longer active" do
      frames = create_test_frames(5)
      stack = Stack.new(frames)
      {:ok, popped} = Stack.pop(stack, 2)

      {:error, reason} = Stack.get_frame(popped, 4)

      assert reason == :not_in_active_stack
    end
  end

  describe "rule 5: reconstruction limits" do
    test "cannot reconstruct state from popped frames" do
      frames = create_test_frames(5)
      stack = Stack.new(frames)

      # Store reference to frame 4's decisions
      {:ok, frame4} = Stack.get_frame(stack, 4)
      original_decisions = frame4.decisions

      # Pop frames
      {:ok, popped} = Stack.pop(stack, 2)

      # Cannot reconstruct frame 4's state
      assert {:error, :not_in_active_stack} = Stack.get_decisions(popped, 4)

      # Even knowing what decisions were, we cannot use them
      context = Context.build(popped)
      refute Enum.any?(context.decisions, &(&1 in original_decisions))
    end
  end

  describe "rule 6: command priority" do
    test "stack commands processed before response generation" do
      # This is a behavioral test for the conversation handler
      # Commands should be detected and processed immediately
      input = "/stack"
      assert {:command, :stack, []} = StackMode.parse_input(input)

      input_with_text = "/pop 2 and then do something"
      assert {:command, :pop, [2]} = StackMode.parse_input(input_with_text)
    end
  end

  # Helper function
  defp create_test_frames(count) do
    Enum.map(0..(count - 1), fn i ->
      Frame.new(
        i,
        "input_#{i}",
        "output_#{i}",
        ["assumption_#{i}"],
        ["decision_#{i}"]
      )
    end)
  end
end
```

### Property-Based Tests

```elixir
defmodule StackMode.PropertyTest do
  @moduledoc """
  Property-based tests for stack mode invariants.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias StackMode.{Stack, Frame}

  # Generators
  defp frame_generator do
    gen all(
          id <- positive_integer(),
          input <- string(:alphanumeric, min_length: 1, max_length: 50),
          output <- string(:alphanumeric, min_length: 1, max_length: 100),
          assumptions <- list_of(string(:alphanumeric, max_length: 20), max_length: 5),
          decisions <- list_of(string(:alphanumeric, max_length: 20), max_length: 5)
        ) do
      Frame.new(id, input, output, assumptions, decisions)
    end
  end

  defp valid_stack_generator do
    gen all(frames <- list_of(frame_generator(), min_length: 1, max_length: 20)) do
      # Ensure unique, sorted IDs
      frames
      |> Enum.uniq_by(& &1.id)
      |> Enum.sort_by(& &1.id)
      |> Enum.with_index()
      |> Enum.map(fn {frame, idx} -> %{frame | id: idx} end)
      |> Stack.new()
    end
  end

  describe "stack invariants" do
    property "frame IDs are always sorted" do
      check all(stack <- valid_stack_generator()) do
        ids = stack |> Stack.list() |> Enum.map(& &1.id)
        assert ids == Enum.sort(ids)
      end
    end

    property "frame IDs are always unique" do
      check all(stack <- valid_stack_generator()) do
        ids = stack |> Stack.list() |> Enum.map(& &1.id)
        assert length(ids) == length(Enum.uniq(ids))
      end
    end

    property "pop reduces stack by exactly N" do
      check all(
              stack <- valid_stack_generator(),
              n <- integer(0..20)
            ) do
        original_length = length(Stack.list(stack))

        if n <= original_length do
          {:ok, popped} = Stack.pop(stack, n)
          assert length(Stack.list(popped)) == original_length - n
        else
          assert {:error, :insufficient_frames} = Stack.pop(stack, n)
        end
      end
    end

    property "fork keeps only frames with ID <= N" do
      check all(stack <- valid_stack_generator()) do
        frames = Stack.list(stack)

        if length(frames) > 0 do
          fork_point = Enum.random(Enum.map(frames, & &1.id))
          {:ok, forked} = Stack.fork(stack, fork_point)

          forked_ids = forked |> Stack.list() |> Enum.map(& &1.id)
          assert Enum.all?(forked_ids, &(&1 <= fork_point))
        end
      end
    end

    property "checkpoint and goto are inverse operations" do
      check all(stack <- valid_stack_generator()) do
        original_frames = Stack.list(stack)
        {:ok, with_checkpoint} = Stack.checkpoint(stack, "test_checkpoint")

        # Modify stack
        {:ok, modified} =
          if length(original_frames) > 1 do
            Stack.pop(with_checkpoint, 1)
          else
            {:ok, with_checkpoint}
          end

        # Restore
        {:ok, restored} = Stack.goto(modified, "test_checkpoint")

        assert Stack.list(restored) == original_frames
      end
    end
  end

  describe "immutability properties" do
    property "frames cannot be modified" do
      check all(frame <- frame_generator()) do
        original_input = frame.user_input_summary

        # Attempt modification
        result = Frame.update(frame, :user_input_summary, "modified")

        assert {:error, :immutable} = result
        assert frame.user_input_summary == original_input
      end
    end
  end
end
```

## Contract Testing

```elixir
defmodule StackMode.ContractTest do
  @moduledoc """
  Contract tests ensuring Stack Mode API compliance.
  """
  use ExUnit.Case, async: true

  @behaviour_module StackMode.Behaviour

  describe "API contract" do
    test "Stack.new/1 returns valid stack" do
      frames = [Frame.new(0, "init", "ready", [], [])]
      stack = Stack.new(frames)

      assert %Stack{} = stack
      assert is_list(Stack.list(stack))
    end

    test "Stack.pop/2 signature" do
      stack = create_stack(5)
      result = Stack.pop(stack, 2)

      assert match?({:ok, %Stack{}}, result) or match?({:error, _}, result)
    end

    test "Stack.fork/2 signature" do
      stack = create_stack(5)
      result = Stack.fork(stack, 2)

      assert match?({:ok, %Stack{}}, result) or match?({:error, _}, result)
    end

    test "Stack.checkpoint/2 signature" do
      stack = create_stack(5)
      result = Stack.checkpoint(stack, "name")

      assert match?({:ok, %Stack{}}, result)
    end

    test "Stack.goto/2 signature" do
      stack = create_stack(5)
      {:ok, with_cp} = Stack.checkpoint(stack, "test")
      result = Stack.goto(with_cp, "test")

      assert match?({:ok, %Stack{}}, result) or match?({:error, _}, result)
    end
  end

  defp create_stack(count) do
    frames = Enum.map(0..(count - 1), &Frame.new(&1, "input", "output", [], []))
    Stack.new(frames)
  end
end
```

## Quality Gates

| Gate | Test Coverage | Enforcement | |------|---------------|-------------| | **Frame
Immutability** | 100% | HARD | | **Stack Operations** | 100% | HARD | | **Behavioral Rules** | 100%
| HARD | | **Property Invariants** | 95% | HARD | | **Contract Compliance** | 100% | HARD |

---

**Domain**: QA and Testing Infrastructure **Confidence**: 0.96 **Status**: Propagation Complete

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# Stack Mode Prolog Pattern

**Pattern ID**: `stack-mode-prolog` **Version**: 1.0.0 **Domain**: Prolog Knowledge Base Integration
**Classification**: P0 ABSOLUTE

`pattern-spec yaml id: "stack-mode-prolog" version: "1.0.0" type: "knowledge_representation" domain: "prolog" source_pattern: "stack-based-conversation-mode" propagation: confidence: 0.95 adaptations: - "Prolog term representation" - "First-argument indexing" - "Backtracking alignment" quality_indicators: - "Immutable frame assertions" - "Stack state queries" - "Frame relationship tracking"`

## Pattern Description

This pattern integrates Stack-Based Conversation Mode with the Prismatic Logic Prolog knowledge
base, providing logical reasoning capabilities for frame management, backtracking, and decision
auditing.

## Prolog Term Representation

### Frame Structure

```prolog
% Frame definition
% frame(FrameId, UserInputSummary, AssistantOutputSummary, Assumptions, Decisions)
:- dynamic frame/5.

% Active stack tracking
:- dynamic active_frame/1.
:- dynamic checkpoint/2.

% Example facts
frame(0, "Session initialization", "Platform loaded", [], ["Session started"]).
frame(1, "User requests commit", "Created 3 atomic commits",
      ["Files are modified", "Git is available"],
      ["Use conventional commits", "Create atomic commits"]).
```

### Frame Operations

```prolog
% Create new frame
create_frame(FrameId, UserInput, Output, Assumptions, Decisions) :-
    \+ frame(FrameId, _, _, _, _),  % Ensure uniqueness
    assertz(frame(FrameId, UserInput, Output, Assumptions, Decisions)),
    assertz(active_frame(FrameId)).

% Get current stack
current_stack(Stack) :-
    findall(F, active_frame(F), UnsortedStack),
    sort(UnsortedStack, Stack).

% Get frame by ID
get_frame(FrameId, frame(FrameId, User, Output, Assumptions, Decisions)) :-
    frame(FrameId, User, Output, Assumptions, Decisions),
    active_frame(FrameId).

% Stack depth
stack_depth(Depth) :-
    current_stack(Stack),
    length(Stack, Depth).
```

### Stack Control Operations

```prolog
% Pop N frames from stack
pop_frames(N) :-
    N > 0,
    current_stack(Stack),
    length(Stack, Len),
    Len >= N,
    length(ToRemove, N),
    append(NewStack, ToRemove, Stack),
    retract_frames(ToRemove),
    !.
pop_frames(_) :-
    write('Error: Cannot pop more frames than exist'), nl, fail.

% Helper to retract multiple frames
retract_frames([]).
retract_frames([FrameId|Rest]) :-
    retract(active_frame(FrameId)),
    retract_frames(Rest).

% Fork from frame N (remove all frames after N)
fork_from(N) :-
    current_stack(Stack),
    include(frame_lte(N), Stack, NewStack),
    retractall(active_frame(_)),
    forall(member(F, NewStack), assertz(active_frame(F))).

frame_lte(N, FrameId) :- FrameId =< N.

% Create checkpoint
create_checkpoint(Name) :-
    current_stack(Stack),
    retractall(checkpoint(Name, _)),
    assertz(checkpoint(Name, Stack)).

% Restore checkpoint
goto_checkpoint(Name) :-
    checkpoint(Name, Stack),
    retractall(active_frame(_)),
    forall(member(F, Stack), assertz(active_frame(F))).
```

### Query Patterns

```prolog
% Get all assumptions in current stack
all_assumptions(Assumptions) :-
    current_stack(Stack),
    findall(A, (
        member(FrameId, Stack),
        frame(FrameId, _, _, FrameAssumptions, _),
        member(A, FrameAssumptions)
    ), Assumptions).

% Get all decisions in current stack
all_decisions(Decisions) :-
    current_stack(Stack),
    findall(D, (
        member(FrameId, Stack),
        frame(FrameId, _, _, _, FrameDecisions),
        member(D, FrameDecisions)
    ), Decisions).

% Check if frame is in active stack
in_active_stack(FrameId) :-
    active_frame(FrameId).

% Verify stack integrity
verify_stack_integrity :-
    current_stack(Stack),
    is_sorted(Stack),
    forall(member(F, Stack), frame(F, _, _, _, _)).
```

### Backtracking Integration

```prolog
% Prolog's native backtracking aligns with stack mode
% Multiple solutions represent alternative reasoning paths

% Find all valid continuations from current state
valid_continuations(Continuations) :-
    current_stack(Stack),
    findall(C, possible_continuation(Stack, C), Continuations).

% Explore alternative from frame N
explore_alternative(N, Result) :-
    fork_from(N),
    % Continue with new reasoning path
    process_new_path(Result).
```

## Elixir Integration

```elixir
defmodule PrismaticLogicProlog.StackMode do
  @moduledoc """
  Stack-Based Conversation Mode integration with Prolog knowledge base.
  """

  alias PrismaticLogicProlog.KnowledgeBase

  @doc """
  Asserts a new frame into the knowledge base.
  """
  @spec assert_frame(pid(), map()) :: :ok | {:error, term()}
  def assert_frame(kb, %{id: id, user_input: user, output: output,
                          assumptions: assumptions, decisions: decisions}) do
    fact = {:compound, :frame, [
      {:integer, id},
      {:atom, String.to_atom(user)},
      {:atom, String.to_atom(output)},
      {:list, Enum.map(assumptions, &{:atom, String.to_atom(&1)})},
      {:list, Enum.map(decisions, &{:atom, String.to_atom(&1)})}
    ]}

    KnowledgeBase.assert_fact(kb, fact)
  end

  @doc """
  Queries the current stack state.
  """
  @spec get_stack(pid()) :: {:ok, list()} | {:error, term()}
  def get_stack(kb) do
    goal = {:compound, :current_stack, [{:var, "Stack"}]}

    case KnowledgeBase.query(kb, goal) do
      {:ok, stream} ->
        case Enum.take(stream, 1) do
          [%{"Stack" => stack}] -> {:ok, stack}
          [] -> {:ok, []}
        end
      error -> error
    end
  end

  @doc """
  Pops N frames from the stack.
  """
  @spec pop(pid(), non_neg_integer()) :: :ok | {:error, term()}
  def pop(kb, n) when n > 0 do
    goal = {:compound, :pop_frames, [{:integer, n}]}

    case KnowledgeBase.query(kb, goal) do
      {:ok, stream} ->
        case Enum.take(stream, 1) do
          [_] -> :ok
          [] -> {:error, :pop_failed}
        end
      error -> error
    end
  end

  @doc """
  Creates a checkpoint at current state.
  """
  @spec checkpoint(pid(), String.t()) :: :ok
  def checkpoint(kb, name) do
    goal = {:compound, :create_checkpoint, [{:atom, String.to_atom(name)}]}
    KnowledgeBase.query(kb, goal)
    :ok
  end

  @doc """
  Restores to a named checkpoint.
  """
  @spec goto(pid(), String.t()) :: :ok | {:error, :checkpoint_not_found}
  def goto(kb, name) do
    goal = {:compound, :goto_checkpoint, [{:atom, String.to_atom(name)}]}

    case KnowledgeBase.query(kb, goal) do
      {:ok, stream} ->
        case Enum.take(stream, 1) do
          [_] -> :ok
          [] -> {:error, :checkpoint_not_found}
        end
      error -> error
    end
  end
end
```

## Quality Gates

| Gate | Criterion | Enforcement | |------|-----------|-------------| | **Frame Uniqueness** | No
duplicate frame IDs | HARD | | **Stack Ordering** | Frames sorted by ID | HARD | | **Immutability**
| No modification after assertion | HARD | | **Active State** | Only active frames queryable | HARD
|

## Propagation Triggers

- Frame creation event - Stack modification event - Checkpoint creation/restoration - Quality gate
violation

---

**Domain**: Prolog Knowledge Base **Confidence**: 0.95 **Status**: Propagation Complete

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

defmodule PrismaticClaude.SessionContext.IRGenerator.NodeTypes do
  @moduledoc """
  Session-specific IR node types for representing Claude Code session events.

  Maps session context elements to IR.Node kinds and operations, enabling
  session contexts to be represented as executable IR graphs that can be
  analyzed, visualized, and potentially replayed through the PVM.

  ## Session Node Types

  - `:session_start` - Session initialization (timestamp, agent, mission)
  - `:session_end` - Session completion (status, deliverables)
  - `:objective` - Mission objective or task goal
  - `:action` - Action taken during session (code change, command execution)
  - `:decision` - Strategic or technical decision made
  - `:file_change` - File creation, modification, or deletion
  - `:ticket_create` - # NMND_IMPLEMENTATION_REQUIRED: /PLAT ticket creation
  - `:ticket_complete` - # NMND_IMPLEMENTATION_REQUIRED: /PLAT ticket completion
  - `:quality_check` - Quality gate validation (compilation, tests, credo)
  - `:git_commit` - Git commit operation
  - `:git_push` - Git push operation
  - `:squad_deploy` - Multi-agent squad deployment
  - `:benchmark` - Performance benchmark execution
  - `:test_run` - Test suite execution

  ## IR.Node Kind Mapping

  Session node types map to standard IR.Node kinds:

  - `session_start`, `session_end` → `:input` (external trigger)
  - `objective` → `:input` (external requirement)
  - `action`, `file_change` → `:transform` (state transformation)
  - `decision` → `:decision` (conditional branching)
  - `quality_check`, `test_run`, `benchmark` → `:transform` (validation)
  - `git_commit`, `git_push` → `:side_effect` (external mutation)
  - `ticket_create`, `ticket_complete` → `:side_effect` (external tracking)
  - `squad_deploy` → `:aggregate` (multi-agent coordination)
  """

  @type session_node_type ::
          :session_start
          | :session_end
          | :objective
          | :action
          | :decision
          | :file_change
          | :ticket_create
          | :ticket_complete
          | :quality_check
          | :git_commit
          | :git_push
          | :squad_deploy
          | :benchmark
          | :test_run

  @type ir_kind :: :input | :transform | :side_effect | :decision | :aggregate

  @doc """
  Map session node type to IR.Node kind.

  ## Examples

      iex> NodeTypes.to_ir_kind(:session_start)
      :input

      iex> NodeTypes.to_ir_kind(:file_change)
      :transform

      iex> NodeTypes.to_ir_kind(:git_commit)
      :side_effect

      iex> NodeTypes.to_ir_kind(:decision)
      :decision
  """
  @spec to_ir_kind(session_node_type()) :: ir_kind()
  def to_ir_kind(:session_start), do: :input
  def to_ir_kind(:session_end), do: :input
  def to_ir_kind(:objective), do: :input
  def to_ir_kind(:action), do: :transform
  def to_ir_kind(:decision), do: :decision
  def to_ir_kind(:file_change), do: :transform
  def to_ir_kind(:ticket_create), do: :side_effect
  def to_ir_kind(:ticket_complete), do: :side_effect
  def to_ir_kind(:quality_check), do: :transform
  def to_ir_kind(:git_commit), do: :side_effect
  def to_ir_kind(:git_push), do: :side_effect
  def to_ir_kind(:squad_deploy), do: :aggregate
  def to_ir_kind(:benchmark), do: :transform
  def to_ir_kind(:test_run), do: :transform

  @doc """
  Get operation name for session node type.

  ## Examples

      iex> NodeTypes.to_operation(:session_start)
      "session_context.start"

      iex> NodeTypes.to_operation(:file_change)
      "session_context.file_change"

      iex> NodeTypes.to_operation(:git_commit)
      "session_context.git_commit"
  """
  @spec to_operation(session_node_type()) :: String.t()
  def to_operation(node_type) do
    "session_context.#{Atom.to_string(node_type)}"
  end

  @doc """
  Get default constraints for session node type.

  ## Examples

      iex> NodeTypes.default_constraints(:session_start)
      %{required: true, max_retries: 0, timeout_ms: 1000, idempotent: true}

      iex> NodeTypes.default_constraints(:git_push)
      %{required: false, max_retries: 3, timeout_ms: 30000, idempotent: false}
  """
  @spec default_constraints(session_node_type()) :: map()
  def default_constraints(:session_start) do
    %{required: true, max_retries: 0, timeout_ms: 1000, idempotent: true}
  end

  def default_constraints(:session_end) do
    %{required: true, max_retries: 0, timeout_ms: 1000, idempotent: true}
  end

  def default_constraints(:objective) do
    %{required: true, max_retries: 0, timeout_ms: 1000, idempotent: true}
  end

  def default_constraints(:action) do
    %{required: true, max_retries: 0, timeout_ms: 5000, idempotent: false}
  end

  def default_constraints(:decision) do
    %{required: true, max_retries: 0, timeout_ms: 1000, idempotent: true}
  end

  def default_constraints(:file_change) do
    %{required: true, max_retries: 0, timeout_ms: 5000, idempotent: false}
  end

  def default_constraints(:ticket_create) do
    %{required: true, max_retries: 3, timeout_ms: 10_000, idempotent: true}
  end

  def default_constraints(:ticket_complete) do
    %{required: true, max_retries: 3, timeout_ms: 10_000, idempotent: true}
  end

  def default_constraints(:quality_check) do
    %{required: true, max_retries: 1, timeout_ms: 60_000, idempotent: true}
  end

  def default_constraints(:git_commit) do
    %{required: true, max_retries: 3, timeout_ms: 15_000, idempotent: false}
  end

  def default_constraints(:git_push) do
    %{required: false, max_retries: 3, timeout_ms: 30_000, idempotent: false}
  end

  def default_constraints(:squad_deploy) do
    %{required: true, max_retries: 0, timeout_ms: 3_600_000, idempotent: false}
  end

  def default_constraints(:benchmark) do
    %{required: false, max_retries: 2, timeout_ms: 120_000, idempotent: true}
  end

  def default_constraints(:test_run) do
    %{required: true, max_retries: 2, timeout_ms: 300_000, idempotent: true}
  end

  @doc """
  Get default tags for session node type.

  ## Examples

      iex> NodeTypes.default_tags(:session_start)
      ["session:context", "phase:init"]

      iex> NodeTypes.default_tags(:git_commit)
      ["session:context", "git:commit", "side_effect:vcs"]
  """
  @spec default_tags(session_node_type()) :: [String.t()]
  def default_tags(:session_start), do: ["session:context", "phase:init"]
  def default_tags(:session_end), do: ["session:context", "phase:complete"]
  def default_tags(:objective), do: ["session:context", "mission:objective"]
  def default_tags(:action), do: ["session:context", "execution:action"]
  def default_tags(:decision), do: ["session:context", "strategy:decision"]
  def default_tags(:file_change), do: ["session:context", "artifact:file"]
  def default_tags(:ticket_create), do: ["session:context", "tracking:ticket", "side_effect:todo"]
  def default_tags(:ticket_complete), do: ["session:context", "tracking:ticket", "side_effect:todo"]
  def default_tags(:quality_check), do: ["session:context", "validation:quality"]
  def default_tags(:git_commit), do: ["session:context", "git:commit", "side_effect:vcs"]
  def default_tags(:git_push), do: ["session:context", "git:push", "side_effect:vcs"]
  def default_tags(:squad_deploy), do: ["session:context", "multi_agent:squad"]
  def default_tags(:benchmark), do: ["session:context", "validation:performance"]
  def default_tags(:test_run), do: ["session:context", "validation:testing"]

  @doc """
  Check if node type is a source node (no dependencies).

  ## Examples

      iex> NodeTypes.source_node?(:session_start)
      true

      iex> NodeTypes.source_node?(:file_change)
      false
  """
  @spec source_node?(session_node_type()) :: boolean()
  def source_node?(:session_start), do: true
  def source_node?(:objective), do: true
  def source_node?(_), do: false

  @doc """
  Check if node type is a sink node (no downstream consumers).

  ## Examples

      iex> NodeTypes.sink_node?(:session_end)
      true

      iex> NodeTypes.sink_node?(:git_push)
      true

      iex> NodeTypes.sink_node?(:action)
      false
  """
  @spec sink_node?(session_node_type()) :: boolean()
  def sink_node?(:session_end), do: true
  def sink_node?(:git_push), do: true
  def sink_node?(_), do: false

  @doc """
  List all session node types.

  ## Examples

      iex> NodeTypes.all()
      [:session_start, :session_end, :objective, ...]
  """
  @spec all() :: [session_node_type()]
  def all do
    [
      :session_start,
      :session_end,
      :objective,
      :action,
      :decision,
      :file_change,
      :ticket_create,
      :ticket_complete,
      :quality_check,
      :git_commit,
      :git_push,
      :squad_deploy,
      :benchmark,
      :test_run
    ]
  end
end

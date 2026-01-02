defmodule PrismaticClaude.SessionContext.IRGenerator do
  @moduledoc """
  Generate IR (Intermediate Representation) graphs from session context files.

  Converts Claude Code session context markdown files into structured IR.Case
  graphs that can be:
  - Analyzed for patterns and insights
  - Visualized as execution flows
  - Compiled to PVM (Prismatic Virtual Machine) bytecode
  - Used for session replay and restoration

  ## Process Flow

  1. **Parse** - Extract structured sections from markdown (via Compressor.Parser)
  2. **Generate IR** - Convert sections to IR.Case with nodes and edges
  3. **Validate** - Ensure graph is valid DAG (via IR.Validator)
  4. **Optimize** - Apply graph optimizations (optional)

  ## IR Graph Structure

  Session contexts become IR graphs with:

  - **Nodes**: Session events (actions, decisions, file changes, etc.)
  - **Edges**: Relationships (sequence, dependency, impact, validation)
  - **Metadata**: Session info (date, agent, mission, status)
  - **Outputs**: Session deliverables and artifacts

  ## Usage

      # From session markdown file
      iex> markdown = File.read!(".claude/session-context/2025-11-17-session.md")
      iex> {:ok, ir_case} = IRGenerator.from_markdown(markdown)
      iex> ir_case.pilot_scenario
      "session_context_2025_11_17"
      iex> length(ir_case.nodes)
      15
      iex> length(ir_case.edges)
      14

      # From compressed summary
      iex> {:ok, summary, _meta} = Compressor.compress(markdown)
      iex> {:ok, ir_case} = IRGenerator.from_summary(summary)
      iex> ir_case.case_id
      "session-ir-2025-11-17-001"

      # Validate generated IR
      iex> {:ok, ir_case} = IRGenerator.from_markdown(markdown)
      iex> IR.Case.validate(ir_case)
      :ok

  ## Integration with PVM

  Generated IR.Case structures are compatible with the PVM compiler:

      # Compile to PVM bytecode
      iex> {:ok, ir_case} = IRGenerator.from_markdown(markdown)
      iex> {:ok, program} = PVM.Compiler.compile(ir_case)
      iex> {:ok, runtime} = PVM.Runtime.new(program)
      iex> {:ok, result} = PVM.Runtime.execute(runtime)

  ## Session-Specific IR Features

  - **Session lifecycle**: `session_start` → actions → `session_end`
  - **Multi-agent coordination**: Squad deployment nodes with aggregation
  - **Quality gates**: Validation nodes for compilation, tests, credo
  - **Git integration**: Commit and push nodes with side effects
  - **Ticket tracking**: TODO/PLAT ticket creation and completion
  """

  alias PrismaticClaude.SessionContext.Compressor.Parser
  alias PrismaticClaude.SessionContext.IRGenerator.GraphBuilder

  require Logger

  @type ir_generation_result :: {:ok, IR.Case.t()} | {:error, term()}

  @type generation_options :: [
          case_id: String.t(),
          pilot_scenario: String.t(),
          author: :llm | :human,
          source: String.t(),
          tags: [String.t()],
          validate: boolean()
        ]

  @default_opts [
    author: :llm,
    validate: true
  ]

  @doc """
  Generate IR.Case from session markdown file.

  ## Parameters

  - `markdown` - Raw session markdown content
  - `opts` - Generation options (see `t:generation_options/0`)

  ## Returns

  - `{:ok, ir_case}` - Successfully generated IR graph
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> markdown = File.read!(".claude/session-context/2025-11-17-session.md")
      iex> {:ok, ir_case} = IRGenerator.from_markdown(markdown)
      iex> ir_case.version
      "1.0.0"
      iex> ir_case.nodes != []
      true

      iex> {:ok, ir_case} = IRGenerator.from_markdown(markdown, case_id: "custom-001")
      iex> ir_case.case_id
      "custom-001"
  """
  @spec from_markdown(String.t(), generation_options()) :: ir_generation_result()
  def from_markdown(markdown, opts \\ []) when is_binary(markdown) do
    opts = Keyword.merge(@default_opts, opts)

    with {:ok, sections} <- Parser.parse(markdown),
         {:ok, ir_case} <- generate_ir(sections, opts),
         :ok <- maybe_validate(ir_case, opts) do
      Logger.info("Generated IR case: #{ir_case.case_id} (#{length(ir_case.nodes)} nodes)")
      {:ok, ir_case}
    else
      {:error, reason} = error ->
        Logger.error("IR generation failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Alias for `from_markdown/2` to match expected API.
  """
  @spec generate_from_markdown(String.t()) :: ir_generation_result()
  @doc """
  Executes generate from markdown.

    iex> PrismaticClaude.SessionContext.IRGenerator.generate_from_markdown(arg_1)
    result

    iex> PrismaticClaude.SessionContext.IRGenerator.generate_from_markdown(arg_2)
    result

    iex> PrismaticClaude.SessionContext.IRGenerator.generate_from_markdown(arg_3)
    result
  """
  def generate_from_markdown(markdown) when is_binary(markdown) do
    from_markdown(markdown, [])
  end

  @doc """
  Generate IR.Case from compressed session summary.

  Compressed summaries contain all critical facts (decisions, files, tickets)
  while reducing verbose actions and context. This enables efficient IR
  generation from long-running sessions.

  ## Parameters

  - `summary` - Compressed session markdown
  - `opts` - Generation options (see `t:generation_options/0`)

  ## Returns

  - `{:ok, ir_case}` - Successfully generated IR graph
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> {:ok, summary, _meta} = Compressor.compress(original_markdown)
      iex> {:ok, ir_case} = IRGenerator.from_summary(summary)
      iex> ir_case.nodes != []
      true
  """
  @spec from_summary(String.t(), generation_options()) :: ir_generation_result()
  def from_summary(summary, opts \\ []) when is_binary(summary) do
    # Compressed summaries are still valid markdown, parse the same way
    from_markdown(summary, opts)
  end

  @doc """
  Generate IR.Case from parsed session sections.

  Low-level API for direct IR generation from structured session data.

  ## Parameters

  - `sections` - Parsed session sections (from Parser.parse/1)
  - `opts` - Generation options (see `t:generation_options/0`)

  ## Returns

  - `{:ok, ir_case}` - Successfully generated IR graph
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> sections = %{"objective" => "Test", "actions" => ["Action 1"]}
      iex> {:ok, ir_case} = IRGenerator.from_sections(sections)
      iex> ir_case.nodes != []
      true
  """
  @spec from_sections(map(), generation_options()) :: ir_generation_result()
  def from_sections(sections, opts \\ []) when is_map(sections) do
    opts = Keyword.merge(@default_opts, opts)

    with {:ok, ir_case} <- generate_ir(sections, opts),
         :ok <- maybe_validate(ir_case, opts) do
      {:ok, ir_case}
    end
  end

  @doc """
  Generate IR.Case from session file path.

  Convenience function for loading and generating IR from a file.

  ## Parameters

  - `file_path` - Path to session markdown file
  - `opts` - Generation options (see `t:generation_options/0`)

  ## Returns

  - `{:ok, ir_case}` - Successfully generated IR graph
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> {:ok, ir_case} = IRGenerator.from_file(".claude/session-context/2025-11-17-session.md")
      iex> ir_case.case_id
      "session-ir-2025-11-17-001"
  """
  @spec from_file(String.t(), generation_options()) :: ir_generation_result()
  def from_file(file_path, opts \\ []) when is_binary(file_path) do
    # Auto-detect source from file path
    opts = Keyword.put_new(opts, :source, file_path)

    case File.read(file_path) do
      {:ok, markdown} ->
        from_markdown(markdown, opts)

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  @doc """
  Batch generate IR cases from multiple session files.

  ## Parameters

  - `file_paths` - List of session markdown file paths
  - `opts` - Generation options (see `t:generation_options/0`)

  ## Returns

  - `{:ok, ir_cases}` - Successfully generated IR graphs
  - `{:error, failures}` - Partial or complete failure

  ## Examples

      iex> files = [
      ...>   ".claude/session-context/2025-11-17-session1.md",
      ...>   ".claude/session-context/2025-11-17-session2.md"
      ...> ]
      iex> {:ok, ir_cases} = IRGenerator.batch_generate(files)
      iex> length(ir_cases)
      2
  """
  @spec batch_generate([String.t()], generation_options()) ::
          {:ok, [IR.Case.t()]} | {:error, [term()]}
  def batch_generate(file_paths, opts \\ []) when is_list(file_paths) do
    results =
      Enum.map(file_paths, fn path ->
        {path, from_file(path, opts)}
      end)

    failures = Enum.filter(results, fn {_path, result} -> match?({:error, _}, result) end)

    if Enum.empty?(failures) do
      ir_cases = Enum.map(results, fn {_path, {:ok, ir_case}} -> ir_case end)
      {:ok, ir_cases}
    else
      {:error, failures}
    end
  end

  # Private Functions

  @spec generate_ir(map(), generation_options()) :: ir_generation_result()
  defp generate_ir(sections, opts) do
    with {:ok, nodes, edges} <- GraphBuilder.build(sections),
         {:ok, outputs} <- extract_outputs(sections, nodes) do
      ir_case = IR.Case.new(
        case_id: Keyword.get(opts, :case_id, generate_case_id(sections)),
        version: "1.0.0",
        pilot_scenario: Keyword.get(opts, :pilot_scenario, generate_scenario(sections)),
        metadata: build_metadata(sections, opts),
        nodes: nodes,
        edges: edges,
        outputs: outputs
      )

      {:ok, ir_case}
    end
  end

  @spec extract_outputs(map(), [IR.Node.t()]) :: {:ok, [map()]} | {:error, term()}
  defp extract_outputs(_sections, nodes) do
    # Session outputs are deliverables from the session_end node
    session_end = Enum.find(nodes, fn n -> n.id == "session_end" end)

    outputs =
      if session_end do
        deliverables = get_in(session_end.params, [:deliverables]) || []

        deliverables
        |> Enum.with_index()
        |> Enum.map(fn {deliverable, idx} ->
          %{
            from: "session_end",
            artifact: "deliverable_#{idx + 1}",
            as: deliverable
          }
        end)
      else
        []
      end

    {:ok, outputs}
  end

  @spec build_metadata(map(), generation_options()) :: map()
  defp build_metadata(sections, opts) do
    %{
      author: Keyword.get(opts, :author, :llm),
      source: Keyword.get(opts, :source, "session_context"),
      tags: Keyword.get(opts, :tags, []) ++ generate_tags(sections),
      session_date: Map.get(sections, "date"),
      agent: Map.get(sections, "agent"),
      mission: Map.get(sections, "mission"),
      status: Map.get(sections, "status")
    }
  end

  @spec generate_case_id(map()) :: String.t()
  defp generate_case_id(sections) do
    date_str =
      case Map.get(sections, "date") do
        nil -> DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_date() |> Date.to_string()
        date -> date
      end

    # Generate deterministic content-addressable ID based on content hash
    content_data = %{
      date: Map.get(sections, "date"),
      mission: Map.get(sections, "mission"),
      agent: Map.get(sections, "agent"),
      status: Map.get(sections, "status"),
      # Include key sections for content-based hashing
      achievements: Map.get(sections, "achievements", []),
      deliverables: Map.get(sections, "deliverables", []),
      files_modified: Map.get(sections, "files_modified", [])
    }

    content_hash =
      content_data
      |> :erlang.term_to_binary()
      |> :crypto.hash(:sha256)
      |> Base.encode16(case: :lower)
      |> String.slice(0..7)  # Use first 8 characters for brevity

    "session-ir-#{date_str}-#{content_hash}"
  end

  @spec generate_scenario(map()) :: String.t()
  defp generate_scenario(sections) do
    date_str =
      case Map.get(sections, "date") do
        nil -> "unknown"
        date -> String.replace(date, "-", "_")
      end

    mission =
      case Map.get(sections, "mission") do
        nil -> "session"
        m -> m |> String.downcase() |> String.replace(~r/[^a-z0-9_]/, "_")
      end

    "session_context_#{date_str}_#{mission}"
  end

  @spec generate_tags(map()) :: [String.t()]
  defp generate_tags(sections) do
    tags = ["session:context"]

    tags =
      if Map.get(sections, "agent") do
        ["agent:#{String.downcase(Map.get(sections, "agent"))}" | tags]
      else
        tags
      end

    tags =
      if Map.get(sections, "classification") do
        ["classification:#{String.downcase(Map.get(sections, "classification"))}" | tags]
      else
        tags
      end

    tags
  end

  @spec maybe_validate(IR.Case.t(), generation_options()) :: :ok | {:error, term()}
  defp maybe_validate(ir_case, opts) do
    if Keyword.get(opts, :validate, true) do
      IR.Case.validate(ir_case)
    else
      :ok
    end
  end
end

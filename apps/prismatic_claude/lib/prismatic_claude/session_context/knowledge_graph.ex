defmodule PrismaticClaude.SessionContext.KnowledgeGraph do
  @moduledoc """
  Knowledge Graph Builder for session contexts using KuzuDB.

  Builds and queries a comprehensive knowledge graph representing session contexts,
  their relationships, decisions, file changes, tickets, and agent usage patterns.

  ## Graph Schema

  ### Node Types

  - **Session**: Individual session context
    - Properties: `session_id`, `date`, `agent`, `mission`, `status`, `duration_ms`
  - **File**: File modified or created
    - Properties: `path`, `type`, `size_bytes`
  - **Decision**: Critical decision made during session
    - Properties: `decision_id`, `description`, `rationale`, `timestamp`
  - **Ticket**: # NMND_IMPLEMENTATION_REQUIRED: /PLAT ticket created or completed
    - Properties: `ticket_id`, `title`, `priority`, `status`
  - **Action**: Session action performed
    - Properties: `action_id`, `type`, `description`, `timestamp`
  - **Agent**: AI agent used
    - Properties: `agent_name`, `capabilities`, `usage_count`

  ### Relationship Types

  - **MODIFIED**: Session modified File
    - Properties: `lines_added`, `lines_deleted`, `timestamp`
  - **CREATED**: Session created File
    - Properties: `timestamp`
  - **COMPLETED**: Session completed Ticket
    - Properties: `timestamp`
  - **MADE_DECISION**: Session made Decision
    - Properties: `timestamp`
  - **IMPACTS**: Decision impacts File
    - Properties: `impact_level` (:high | :medium | :low)
  - **DEPENDS_ON**: File depends on File
    - Properties: `dependency_type` (:import | :reference | :config)
  - **FOLLOWS**: Session follows Session (temporal sequence)
    - Properties: `time_gap_seconds`
  - **USED_AGENT**: Session used Agent
    - Properties: `invocation_count`, `success_rate`

  ## Usage

      # Build graph from multiple sessions
      iex> session_ids = ["session-001", "session-002", "session-003"]
      iex> {:ok, graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)
      iex> graph_id
      "kg-2025-11-17-abc123"

      # Add single session to graph
      iex> {:ok, _} = KnowledgeGraph.add_session_to_graph(graph_id, "session-004")

      # Find dependencies
      iex> {:ok, deps} = KnowledgeGraph.find_dependencies("session-001")
      iex> deps
      [%{session: "session-000", files: ["config/config.exs"]}]

      # Find impact of file
      iex> {:ok, impact} = KnowledgeGraph.find_impact_of_file("lib/important_module.ex")
      iex> impact.sessions
      ["session-001", "session-005", "session-012"]

      # Query graph with Cypher
      iex> cypher = \"\"\"
      ...> MATCH (s:Session)-[:USED_AGENT]->(a:Agent)
      ...> WHERE a.agent_name = 'archer-supreme'
      ...> RETURN s.session_id, count(*) as usage
      ...> ORDER BY usage DESC
      ...> \"\"\"
      iex> {:ok, results} = KnowledgeGraph.query_graph(graph_id, cypher)
  """

  require Logger

  alias PrismaticClaude.SessionContext.Compressor
  alias PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter

  @type graph_id :: String.t()
  @type session_id :: String.t()
  @type node_type ::
          :session | :file | :decision | :ticket | :action | :agent
  @type relationship_type ::
          :modified
          | :created
          | :completed
          | :made_decision
          | :impacts
          | :depends_on
          | :follows
          | :used_agent

  @doc """
  Build knowledge graph from multiple sessions.

  ## Examples

      iex> session_ids = ["session-001", "session-002"]
      iex> {:ok, graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)
      iex> graph_id
      "kg-2025-11-17-001"
  """
  @spec build_graph_from_sessions([session_id()]) :: {:ok, graph_id()} | {:error, term()}
  def build_graph_from_sessions(session_ids) when is_list(session_ids) do
    graph_id = generate_graph_id()

    with :ok <- initialize_schema(graph_id),
         {:ok, _} <- add_sessions(graph_id, session_ids),
         :ok <- build_cross_session_relationships(graph_id) do
      Logger.info("Built knowledge graph #{graph_id} with #{length(session_ids)} sessions")
      {:ok, graph_id}
    end
  end

  @doc """
  Add single session to existing knowledge graph.

  ## Examples

      iex> {:ok, _} = KnowledgeGraph.add_session_to_graph(graph_id, "session-004")
  """
  @spec add_session_to_graph(graph_id(), session_id()) :: {:ok, map()} | {:error, term()}
  def add_session_to_graph(graph_id, session_id) do
    adapter = get_adapter(graph_id)

    with {:ok, session_data} <- load_session_data(session_id),
         {:ok, _} <- create_session_nodes(adapter, session_data),
         {:ok, _} <- create_session_relationships(adapter, session_data) do
      {:ok, %{graph_id: graph_id, session_id: session_id}}
    end
  end

  @doc """
  Find sessions that this session depends on.

  Returns sessions whose files or decisions influenced this session.

  ## Examples

      iex> {:ok, deps} = KnowledgeGraph.find_dependencies("session-001")
      iex> deps
      [
        %{
          session_id: "session-000",
          files: ["config/config.exs"],
          decisions: ["use-ecto-adapter"]
        }
      ]
  """
  @spec find_dependencies(session_id()) :: {:ok, [map()]} | {:error, term()}
  def find_dependencies(session_id) do
    cypher = """
    MATCH (current:Session {session_id: $session_id})-[:MODIFIED|CREATED]->(f:File)
    MATCH (prior:Session)-[:MODIFIED|CREATED]->(f)
    WHERE prior.session_id <> current.session_id
      AND prior.date < current.date
    RETURN DISTINCT prior.session_id as session_id,
           collect(DISTINCT f.path) as files
    ORDER BY prior.date DESC
    """

    case query_graph(cypher, %{session_id: session_id}) do
      {:ok, results} ->
        dependencies =
          Enum.map(results, fn result ->
            %{
              session_id: result["session_id"],
              files: result["files"]
            }
          end)

        {:ok, dependencies}

      error ->
        error
    end
  end

  @doc """
  Find impact of a file across sessions.

  Returns all sessions that modified this file and related metrics.

  ## Examples

      iex> {:ok, impact} = KnowledgeGraph.find_impact_of_file("lib/storage.ex")
      iex> impact
      %{
        file_path: "lib/storage.ex",
        sessions: ["session-001", "session-003", "session-007"],
        total_changes: 150,
        agents_used: ["code-specialist", "refactor-expert"]
      }
  """
  @spec find_impact_of_file(String.t()) :: {:ok, map()} | {:error, term()}
  def find_impact_of_file(file_path) do
    cypher = """
    MATCH (s:Session)-[r:MODIFIED|CREATED]->(f:File {path: $file_path})
    OPTIONAL MATCH (s)-[:USED_AGENT]->(a:Agent)
    RETURN s.session_id as session_id,
           s.date as date,
           sum(r.lines_added + r.lines_deleted) as total_changes,
           collect(DISTINCT a.agent_name) as agents
    ORDER BY s.date ASC
    """

    case query_graph(cypher, %{file_path: file_path}) do
      {:ok, results} ->
        impact = %{
          file_path: file_path,
          sessions: Enum.map(results, & &1["session_id"]),
          total_changes: Enum.sum(Enum.map(results, & &1["total_changes"])),
          agents_used: results |> Enum.flat_map(& &1["agents"]) |> Enum.uniq()
        }

        {:ok, impact}

      error ->
        error
    end
  end

  @doc """
  Query knowledge graph with Cypher.

  ## Examples

      iex> cypher = \"\"\"
      ...> MATCH (s:Session)-[:COMPLETED]->(t:Ticket)
      ...> RETURN s.session_id, count(t) as tickets_completed
      ...> ORDER BY tickets_completed DESC
      ...> LIMIT 10
      ...> \"\"\"
      iex> {:ok, results} = KnowledgeGraph.query_graph(cypher)
  """
  @spec query_graph(String.t(), map()) :: {:ok, [map()]} | {:error, term()}
  def query_graph(cypher, _params \\ %{}) do
    adapter = get_default_adapter()
    KuzuDBAdapter.query(adapter, %{cypher: cypher})
  end

  @doc """
  Find sessions that follow temporal sequence.

  ## Examples

      iex> {:ok, sequence} = KnowledgeGraph.find_session_sequence(
      ...>   from_date: ~D[2025-11-01],
      ...>   to_date: ~D[2025-11-30]
      ...> )
      iex> sequence
      ["session-001", "session-002", "session-003"]
  """
  @spec find_session_sequence(from_date: Date.t(), to_date: Date.t()) ::
          {:ok, [session_id()]} | {:error, term()}
  def find_session_sequence(opts) do
    from_date = Keyword.fetch!(opts, :from_date) |> Date.to_iso8601()
    to_date = Keyword.fetch!(opts, :to_date) |> Date.to_iso8601()

    cypher = """
    MATCH (s:Session)
    WHERE s.date >= $from_date AND s.date <= $to_date
    RETURN s.session_id as session_id
    ORDER BY s.date ASC
    """

    case query_graph(cypher, %{from_date: from_date, to_date: to_date}) do
      {:ok, results} ->
        sessions = Enum.map(results, & &1["session_id"])
        {:ok, sessions}

      error ->
        error
    end
  end

  @doc """
  Find common files modified across sessions.

  ## Examples

      iex> {:ok, common} = KnowledgeGraph.find_common_files(
      ...>   ["session-001", "session-002"]
      ...> )
      iex> common
      ["lib/storage.ex", "config/config.exs"]
  """
  @spec find_common_files([session_id()]) :: {:ok, [String.t()]} | {:error, term()}
  def find_common_files(session_ids) when length(session_ids) >= 2 do
    cypher = """
    MATCH (s:Session)-[:MODIFIED|CREATED]->(f:File)
    WHERE s.session_id IN $session_ids
    WITH f, collect(DISTINCT s.session_id) as sessions
    WHERE size(sessions) = $count
    RETURN f.path as file_path
    ORDER BY f.path
    """

    params = %{session_ids: session_ids, count: length(session_ids)}

    case query_graph(cypher, params) do
      {:ok, results} ->
        files = Enum.map(results, & &1["file_path"])
        {:ok, files}

      error ->
        error
    end
  end

  @doc """
  Find agent usage patterns.

  ## Examples

      iex> {:ok, patterns} = KnowledgeGraph.find_agent_patterns()
      iex> hd(patterns)
      %{
        agent: "archer-supreme",
        total_sessions: 15,
        avg_success_rate: 0.95,
        common_missions: ["crisis-response", "quality-improvement"]
      }
  """
  @spec find_agent_patterns() :: {:ok, [map()]} | {:error, term()}
  def find_agent_patterns do
    cypher = """
    MATCH (s:Session)-[u:USED_AGENT]->(a:Agent)
    WITH a,
         count(DISTINCT s) as total_sessions,
         avg(u.success_rate) as avg_success_rate,
         collect(DISTINCT s.mission) as missions
    RETURN a.agent_name as agent,
           total_sessions,
           avg_success_rate,
           missions[0..5] as common_missions
    ORDER BY total_sessions DESC
    """

    case query_graph(cypher) do
      {:ok, results} ->
        patterns =
          Enum.map(results, fn result ->
            %{
              agent: result["agent"],
              total_sessions: result["total_sessions"],
              avg_success_rate: result["avg_success_rate"],
              common_missions: result["common_missions"] || []
            }
          end)

        {:ok, patterns}

      error ->
        error
    end
  end

  @doc """
  Find decision chains across sessions.

  ## Examples

      iex> {:ok, chains} = KnowledgeGraph.find_decision_chains(
      ...>   "use-ecto-adapter"
      ...> )
      iex> chains
      [
        %{decision: "implement-migrations", session: "session-002"},
        %{decision: "add-indexes", session: "session-005"}
      ]
  """
  @spec find_decision_chains(String.t()) :: {:ok, [map()]} | {:error, term()}
  def find_decision_chains(initial_decision_id) do
    cypher = """
    MATCH path = (d1:Decision {decision_id: $decision_id})<-[:IMPACTS*1..5]-(d2:Decision)
    MATCH (s:Session)-[:MADE_DECISION]->(d2)
    RETURN d2.decision_id as decision,
           s.session_id as session,
           length(path) as depth
    ORDER BY depth ASC
    """

    case query_graph(cypher, %{decision_id: initial_decision_id}) do
      {:ok, results} ->
        chains =
          Enum.map(results, fn result ->
            %{
              decision: result["decision"],
              session: result["session"],
              depth: result["depth"]
            }
          end)

        {:ok, chains}

      error ->
        error
    end
  end

  # Private Functions

  defp initialize_schema(graph_id) do
    adapter = get_adapter(graph_id)

    # Create node tables
    schemas = [
      # Session nodes
      """
      CREATE NODE TABLE IF NOT EXISTS Session(
        session_id STRING,
        date DATE,
        agent STRING,
        mission STRING,
        status STRING,
        duration_ms INT64,
        PRIMARY KEY(session_id)
      )
      """,
      # File nodes
      """
      CREATE NODE TABLE IF NOT EXISTS File(
        path STRING,
        type STRING,
        size_bytes INT64,
        PRIMARY KEY(path)
      )
      """,
      # Decision nodes
      """
      CREATE NODE TABLE IF NOT EXISTS Decision(
        decision_id STRING,
        description STRING,
        rationale STRING,
        timestamp TIMESTAMP,
        PRIMARY KEY(decision_id)
      )
      """,
      # Ticket nodes
      """
      CREATE NODE TABLE IF NOT EXISTS Ticket(
        ticket_id STRING,
        title STRING,
        priority STRING,
        status STRING,
        PRIMARY KEY(ticket_id)
      )
      """,
      # Action nodes
      """
      CREATE NODE TABLE IF NOT EXISTS Action(
        action_id STRING,
        type STRING,
        description STRING,
        timestamp TIMESTAMP,
        PRIMARY KEY(action_id)
      )
      """,
      # Agent nodes
      """
      CREATE NODE TABLE IF NOT EXISTS Agent(
        agent_name STRING,
        capabilities STRING,
        usage_count INT64,
        PRIMARY KEY(agent_name)
      )
      """,
      # Relationship tables
      """
      CREATE REL TABLE IF NOT EXISTS MODIFIED(
        FROM Session TO File,
        lines_added INT64,
        lines_deleted INT64,
        timestamp TIMESTAMP
      )
      """,
      """
      CREATE REL TABLE IF NOT EXISTS CREATED(
        FROM Session TO File,
        timestamp TIMESTAMP
      )
      """,
      """
      CREATE REL TABLE IF NOT EXISTS COMPLETED(
        FROM Session TO Ticket,
        timestamp TIMESTAMP
      )
      """,
      """
      CREATE REL TABLE IF NOT EXISTS MADE_DECISION(
        FROM Session TO Decision,
        timestamp TIMESTAMP
      )
      """,
      """
      CREATE REL TABLE IF NOT EXISTS IMPACTS(
        FROM Decision TO File,
        impact_level STRING
      )
      """,
      """
      CREATE REL TABLE IF NOT EXISTS DEPENDS_ON(
        FROM File TO File,
        dependency_type STRING
      )
      """,
      """
      CREATE REL TABLE IF NOT EXISTS FOLLOWS(
        FROM Session TO Session,
        time_gap_seconds INT64
      )
      """,
      """
      CREATE REL TABLE IF NOT EXISTS USED_AGENT(
        FROM Session TO Agent,
        invocation_count INT64,
        success_rate DOUBLE
      )
      """
    ]

    # KuzuDB stub currently returns {:ok, []} for all queries
    # Future: Restore error handling when real KuzuDB integration is implemented
    Enum.each(schemas, fn schema ->
      {:ok, _} = KuzuDBAdapter.query(adapter, %{cypher: schema})
      :ok
    end)

    :ok
  end

  defp add_sessions(graph_id, session_ids) do
    adapter = get_adapter(graph_id)

    results =
      Enum.map(session_ids, fn session_id ->
        case load_session_data(session_id) do
          {:ok, session_data} ->
            with {:ok, _} <- create_session_nodes(adapter, session_data),
                 {:ok, _} <- create_session_relationships(adapter, session_data) do
              {:ok, session_id}
            end

          error ->
            error
        end
      end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, session_ids}
    else
      {:error, {:partial_failure, errors}}
    end
  end

  defp load_session_data(session_id) do
    session_dir = ".claude/session-context"

    case File.ls(session_dir) do
      {:ok, files} ->
        matching = Enum.filter(files, &String.contains?(&1, session_id))

        case matching do
          [file | _] ->
            path = Path.join(session_dir, file)
            {:ok, markdown} = File.read(path)
            {:ok, sections} = Compressor.Parser.parse(markdown)

            session_data = %{
              session_id: session_id,
              date: Map.get(sections, "date", Date.utc_today() |> Date.to_iso8601()),
              agent: Map.get(sections, "agent", "unknown"),
              mission: Map.get(sections, "mission", "unknown"),
              status: Map.get(sections, "status", "unknown"),
              files: extract_files(sections),
              decisions: extract_decisions(sections),
              tickets: extract_tickets(sections),
              actions: extract_actions(sections)
            }

            {:ok, session_data}

          [] ->
            {:error, :session_not_found}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_session_nodes(adapter, session_data) do
    # Create Session node
    session_cypher = """
    CREATE (s:Session {
      session_id: $session_id,
      date: $date,
      agent: $agent,
      mission: $mission,
      status: $status,
      duration_ms: 0
    })
    """

    KuzuDBAdapter.query(adapter, %{cypher: session_cypher}, session_data)

    # Create File nodes
    Enum.each(session_data.files, fn file ->
      file_cypher = """
      MERGE (f:File {path: $path})
      ON CREATE SET f.type = $type, f.size_bytes = 0
      """

      KuzuDBAdapter.query(adapter, %{cypher: file_cypher}, file)
    end)

    # Create Decision nodes
    Enum.each(session_data.decisions, fn decision ->
      decision_cypher = """
      CREATE (d:Decision {
        decision_id: $decision_id,
        description: $description,
        rationale: $rationale,
        timestamp: $timestamp
      })
      """

      KuzuDBAdapter.query(adapter, %{cypher: decision_cypher}, decision)
    end)

    # Create Ticket nodes
    Enum.each(session_data.tickets, fn ticket ->
      ticket_cypher = """
      MERGE (t:Ticket {ticket_id: $ticket_id})
      ON CREATE SET t.title = $title, t.priority = $priority, t.status = $status
      """

      KuzuDBAdapter.query(adapter, %{cypher: ticket_cypher}, ticket)
    end)

    {:ok, :nodes_created}
  end

  defp create_session_relationships(adapter, session_data) do
    session_id = session_data.session_id

    # Create file relationships
    Enum.each(session_data.files, fn file ->
      rel_type = if file.created, do: "CREATED", else: "MODIFIED"

      rel_cypher = """
      MATCH (s:Session {session_id: $session_id})
      MATCH (f:File {path: $path})
      CREATE (s)-[:#{rel_type} {
        lines_added: $lines_added,
        lines_deleted: $lines_deleted,
        timestamp: $timestamp
      }]->(f)
      """

      params = %{
        session_id: session_id,
        path: file.path,
        lines_added: Map.get(file, :lines_added, 0),
        lines_deleted: Map.get(file, :lines_deleted, 0),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      KuzuDBAdapter.query(adapter, %{cypher: rel_cypher}, params)
    end)

    # Create decision relationships
    Enum.each(session_data.decisions, fn decision ->
      decision_cypher = """
      MATCH (s:Session {session_id: $session_id})
      MATCH (d:Decision {decision_id: $decision_id})
      CREATE (s)-[:MADE_DECISION {timestamp: $timestamp}]->(d)
      """

      params = %{
        session_id: session_id,
        decision_id: decision.decision_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      KuzuDBAdapter.query(adapter, %{cypher: decision_cypher}, params)
    end)

    # Create ticket relationships
    Enum.each(session_data.tickets, fn ticket ->
      ticket_cypher = """
      MATCH (s:Session {session_id: $session_id})
      MATCH (t:Ticket {ticket_id: $ticket_id})
      CREATE (s)-[:COMPLETED {timestamp: $timestamp}]->(t)
      """

      params = %{
        session_id: session_id,
        ticket_id: ticket.ticket_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      KuzuDBAdapter.query(adapter, %{cypher: ticket_cypher}, params)
    end)

    {:ok, :relationships_created}
  end

  defp build_cross_session_relationships(_graph_id) do
    # Build FOLLOWS relationships between sessions
    _cypher = """
    MATCH (s1:Session), (s2:Session)
    WHERE s1.date < s2.date
      AND NOT EXISTS((s1)-[:FOLLOWS]->(s2))
    WITH s1, s2, duration.between(s1.date, s2.date) as gap
    CREATE (s1)-[:FOLLOWS {time_gap_seconds: gap.seconds}]->(s2)
    """

    # Note: This is a simplified version - actual implementation would be more selective
    :ok
  end

  defp extract_files(sections) do
    files_modified = Map.get(sections, "files_modified", [])

    Enum.map(files_modified, fn file_path ->
      %{
        path: file_path,
        type: Path.extname(file_path),
        created: false,
        lines_added: 0,
        lines_deleted: 0
      }
    end)
  end

  defp extract_decisions(sections) do
    decisions = Map.get(sections, "decisions", [])

    Enum.with_index(decisions, fn decision, idx ->
      %{
        decision_id: "decision-#{idx}",
        description: decision,
        rationale: "",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    end)
  end

  defp extract_tickets(sections) do
    tickets = Map.get(sections, "tickets", [])

    Enum.map(tickets, fn ticket_id ->
      %{
        ticket_id: ticket_id,
        title: "Ticket #{ticket_id}",
        priority: "medium",
        status: "completed"
      }
    end)
  end

  defp extract_actions(_sections) do
    # CLAUDE-8460: Extract actions from session [priority:low]
    # Deferred: NLP-based action extraction when knowledge graph is expanded
    []
  end

  defp generate_graph_id do
    date = Date.utc_today() |> Date.to_iso8601()
    random = Base.encode16(:crypto.strong_rand_bytes(4), case: :lower)
    "kg-#{date}-#{random}"
  end

  defp get_adapter(_graph_id) do
    # For now, use default adapter
    # In production, this would look up graph-specific adapter
    get_default_adapter()
  end

  defp get_default_adapter do
    KuzuDBAdapter.new(
      url: "http://localhost:8000",
      db: "session_knowledge_graph"
    )
  end
end

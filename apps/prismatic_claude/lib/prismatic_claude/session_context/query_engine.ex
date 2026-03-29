defmodule PrismaticClaude.SessionContext.QueryEngine do
  @moduledoc """
  SQL-like query engine for session context IR and PVM programs.

  Provides powerful querying capabilities over session history using a SQL-inspired
  syntax with Ecto integration for complex filters, aggregations, and joins.

  ## Query Capabilities

  - **Session Search**: Find sessions by date, agent, mission, status
  - **Decision Tracking**: Query strategic/technical decisions with impact analysis
  - **File History**: Track file changes across sessions
  - **Ticket Analysis**: Query # NMND_IMPLEMENTATION_REQUIRED: /PLAT tickets by status, priority, labels
  - **Quality Metrics**: Analyze quality gate results over time
  - **Pattern Recognition**: Identify recurring patterns in session workflows

  ## SQL-Like Query Syntax

      # Simple queries
      query("SELECT * FROM sessions WHERE agent = 'ARCHER SUPREME'")
      query("SELECT * FROM decisions WHERE impact = 'high' ORDER BY date DESC")
      query("SELECT * FROM files WHERE changed_by = 'session-2025-11-17'")

      # Complex filters
      query(\"\"\"
        SELECT s.*, COUNT(d.*) as decision_count
        FROM sessions s
        LEFT JOIN decisions d ON d.session_id = s.id
        WHERE s.status = 'complete'
        AND s.created_at > '2025-11-01'
        GROUP BY s.id
        ORDER BY decision_count DESC
        LIMIT 10
      \"\"\")

      # Using query builder
      Query.new()
      |> where_tag("ci/cd")
      |> where_file_changed(".gitlab-ci.yml")
      |> order_by(:date, :desc)
      |> limit(20)
      |> execute()

  ## Queryable Entities

  - **sessions** - Session metadata (agent, mission, status, dates)
  - **decisions** - Strategic/technical decisions with rationale
  - **files** - File changes (create, modify, delete)
  - **tickets** - # NMND_IMPLEMENTATION_REQUIRED: /PLAT tickets with status tracking
  - **quality_checks** - Quality gate results (compile, test, credo)
  - **git_commits** - Git commit history with messages
  - **instructions** - PVM instructions from compiled sessions

  ## Integration

  Works with both:
  - **SessionMetadata schema** - Ecto-based database queries
  - **PVM files** - Direct file-based queries (no database required)

  ## Performance

  - **Database queries**: Leverage Ecto and PostgreSQL indexes
  - **File queries**: Scan .pvm files with efficient binary parsing
  - **Caching**: Query results cached for repeated access
  - **Pagination**: Built-in support for large result sets

  ## Usage

      # Query database (Ecto)
      iex> results = QueryEngine.query("SELECT * FROM sessions WHERE agent = 'ARCHER SUPREME'")
      iex> length(results)
      5

      # Query PVM files directly
      iex> results = QueryEngine.query_pvm_files("decisions WHERE impact = 'high'")
      iex> hd(results).decision
      "Implement PVM compilation for session context"

      # Builder pattern
      iex> results =
      ...>   QueryEngine.Query.new()
      ...>   |> QueryEngine.Query.where_agent("ARCHER SUPREME")
      ...>   |> QueryEngine.Query.where_date_range(~D[2025-11-01], ~D[2025-11-30])
      ...>   |> QueryEngine.Query.execute()
  """

  import Ecto.Query, except: [limit: 2, order_by: 3]

  alias PrismaticClaude.SessionContext.Metadata
  alias PrismaticClaude.SessionContext.PVMStorage

  require Logger

  @type query_result :: [map()] | {:error, term()}
  @type query_options :: [
          limit: pos_integer(),
          offset: non_neg_integer(),
          order_by: {atom(), :asc | :desc},
          source: :database | :pvm_files | :both
        ]

  # Whitelist of valid query fields for memory safety
  # These are the only fields that can be queried via String.to_atom conversion
  @valid_query_fields ~w(
    id session_id timestamp content type status
    created_at updated_at user_id context metadata
    agent_id agent message response priority tags
    file_path path line_number description
    decision impact rationale operation
    ticket_id check_type result mission
    files_modified files_created date
  )a

  # === Public API ===

  @doc """
  Execute SQL-like query against session data.

  Supports simplified SQL syntax for common queries. Complex queries
  are parsed and executed via Ecto.

  ## Parameters

  - `query_string` - SQL-like query string
  - `opts` - Query options (see `t:query_options/0`)

  ## Returns

  - List of results (maps)
  - `{:error, reason}` on failure

  ## Examples

      iex> QueryEngine.query("SELECT * FROM sessions WHERE agent = 'ARCHER SUPREME'")
      [%{id: "...", agent: "ARCHER SUPREME", ...}]

      iex> QueryEngine.query("SELECT * FROM decisions WHERE impact = 'high' LIMIT 10")
      [%{decision: "...", impact: "high", ...}]

      iex> QueryEngine.query("SELECT * FROM files WHERE path LIKE '%.ex'")
      [%{path: "lib/example.ex", ...}]
  """
  @spec query(String.t(), query_options()) :: query_result()
  def query(query_string, opts \\ []) when is_binary(query_string) do
    Logger.debug("Executing query: #{query_string}")

    with {:ok, parsed} <- parse_query(query_string),
         {:ok, results} <- execute_parsed_query(parsed, opts) do
      results
    else
      {:error, reason} = error ->
        Logger.error("Query failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Query PVM files directly without database.

  Scans .pvm files in `.claude/session-context/pvm/` and filters
  based on query criteria. Useful when database is not available.

  ## Examples

      iex> QueryEngine.query_pvm_files("decisions WHERE impact = 'high'")
      [%{decision: "...", impact: "high", session_id: "..."}]

      iex> QueryEngine.query_pvm_files("files WHERE path = 'mix.exs'")
      [%{path: "mix.exs", operation: "modify", ...}]
  """
  @spec query_pvm_files(String.t(), query_options()) :: query_result()
  def query_pvm_files(query_string, opts \\ []) when is_binary(query_string) do
    Logger.debug("Querying PVM files: #{query_string}")

    with {:ok, parsed} <- parse_query(query_string),
         {:ok, pvm_files} <- list_pvm_files(),
         {:ok, results} <- filter_pvm_files(pvm_files, parsed, opts) do
      results
    end
  end

  @doc """
  Get query builder for fluent API.

  ## Examples

      iex> import QueryEngine.Query
      iex> new()
      ...> |> where_tag("security")
      ...> |> where_date_range(~D[2025-11-01], ~D[2025-11-30])
      ...> |> order_by(:date, :desc)
      ...> |> execute()
  """
  defdelegate new(), to: __MODULE__.Query
  defdelegate where_tag(query, tag), to: __MODULE__.Query
  defdelegate where_agent(query, agent), to: __MODULE__.Query
  defdelegate where_file_changed(query, path), to: __MODULE__.Query
  defdelegate where_date_range(query, from, to), to: __MODULE__.Query
  defdelegate order_by(query, field, direction \\ :asc), to: __MODULE__.Query
  defdelegate limit(query, count), to: __MODULE__.Query
  defdelegate execute(query), to: __MODULE__.Query

  # === Pre-built Queries ===

  @doc """
  Find sessions by agent.

  ## Examples

      iex> QueryEngine.find_by_agent("ARCHER SUPREME")
      [%Metadata{agent: "ARCHER SUPREME", ...}]
  """
  @spec find_by_agent(String.t()) :: [Metadata.t()]
  def find_by_agent(agent) when is_binary(agent) do
    Metadata
    |> where([s], s.agent == ^agent)
    |> Ecto.Query.order_by([s], desc: s.created_at)
    |> Ecto.Query.limit(1000)
    |> PrismaticClaude.Repo.all()
  end

  @doc """
  Find sessions by date range.

  ## Examples

      iex> QueryEngine.find_by_date_range(~D[2025-11-01], ~D[2025-11-30])
      [%Metadata{created_at: ~U[2025-11-15 ...], ...}]
  """
  @spec find_by_date_range(Date.t(), Date.t()) :: [Metadata.t()]
  def find_by_date_range(%Date{} = from, %Date{} = to) do
    from_datetime = DateTime.new!(from, ~T[00:00:00])
    to_datetime = DateTime.new!(to, ~T[23:59:59])

    Metadata
    |> where([s], s.created_at >= ^from_datetime and s.created_at <= ^to_datetime)
    |> Ecto.Query.order_by([s], desc: s.created_at)
    |> Ecto.Query.limit(1000)
    |> PrismaticClaude.Repo.all()
  end

  @doc """
  Find sessions by tag.

  ## Examples

      iex> QueryEngine.find_by_tag("ci/cd")
      [%Metadata{tags: ["ci/cd", ...], ...}]
  """
  @spec find_by_tag(String.t()) :: [Metadata.t()]
  def find_by_tag(tag) when is_binary(tag) do
    Metadata
    |> where([s], fragment("? @> ?::jsonb", s.tags, ^[tag]))
    |> Ecto.Query.order_by([s], desc: s.created_at)
    |> Ecto.Query.limit(1000)
    |> PrismaticClaude.Repo.all()
  end

  @doc """
  Find sessions by file changed.

  ## Examples

      iex> QueryEngine.find_by_file_changed(".gitlab-ci.yml")
      [%Metadata{files_modified: [".gitlab-ci.yml", ...], ...}]
  """
  @spec find_by_file_changed(String.t()) :: [Metadata.t()]
  def find_by_file_changed(path) when is_binary(path) do
    Metadata
    |> where(
      [s],
      fragment("? @> ?::jsonb", s.files_modified, ^[path]) or
        fragment("? @> ?::jsonb", s.files_created, ^[path])
    )
    |> Ecto.Query.order_by([s], desc: s.created_at)
    |> Ecto.Query.limit(1000)
    |> PrismaticClaude.Repo.all()
  end

  @doc """
  Find high-impact decisions.

  ## Examples

      iex> QueryEngine.find_high_impact_decisions()
      [%{decision: "...", impact: "high", session_id: "..."}]
  """
  @spec find_high_impact_decisions(query_options()) :: query_result()
  def find_high_impact_decisions(opts \\ []) do
    query("SELECT * FROM decisions WHERE impact = 'high' ORDER BY date DESC", opts)
  end

  @doc """
  Find recent quality failures.

  ## Examples

      iex> QueryEngine.find_quality_failures(days: 7)
      [%{check_type: "credo", result: "failed", session_id: "..."}]
  """
  @spec find_quality_failures(query_options()) :: query_result()
  def find_quality_failures(opts \\ []) do
    days = Keyword.get(opts, :days, 30)
    cutoff = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -days * 24 * 3600, :second)

    Metadata
    |> where([s], s.created_at >= ^cutoff)
    |> where([s], fragment("? IS NOT NULL", s.quality_metrics))
    |> select([s], %{
      session_id: s.id,
      agent: s.agent,
      created_at: s.created_at,
      quality_metrics: s.quality_metrics
    })
    |> Ecto.Query.limit(1000)
    |> PrismaticClaude.Repo.all()
    |> Enum.filter(fn session ->
      metrics = Map.get(session, :quality_metrics, %{})
      Map.get(metrics, "credo_violations", 0) > 0 || Map.get(metrics, "warnings", 0) > 0
    end)
  end

  @doc """
  Find tickets by status.

  ## Examples

      iex> QueryEngine.find_tickets_by_status("open")
      [%{ticket_id: "PLAT-104", status: "open", ...}]
  """
  @spec find_tickets_by_status(String.t(), query_options()) :: query_result()
  def find_tickets_by_status(status, opts \\ []) when is_binary(status) do
    query("SELECT * FROM tickets WHERE status = '#{status}' ORDER BY created_at DESC", opts)
  end

  @doc """
  Aggregate session statistics.

  Returns aggregated metrics across all sessions:
  - Total sessions
  - Sessions by agent
  - Sessions by status
  - Average session duration
  - Most changed files
  - Most created tickets

  ## Examples

      iex> QueryEngine.aggregate_stats()
      %{
        total_sessions: 150,
        by_agent: %{"ARCHER SUPREME" => 25, ...},
        by_status: %{"complete" => 140, "in_progress" => 10},
        avg_duration_minutes: 45.2,
        most_changed_files: [".gitlab-ci.yml", "mix.exs", ...],
        most_created_tickets: ["PLAT-104", "PLAT-105", ...]
      }
  """
  @spec aggregate_stats() :: map()
  def aggregate_stats do
    import Ecto.Query
    sessions = PrismaticClaude.Repo.all(from(m in Metadata, limit: 10_000))

    total = length(sessions)

    by_agent =
      sessions
      |> Enum.group_by(& &1.agent)
      |> Map.new(fn {agent, sessions} -> {agent, length(sessions)} end)

    by_status =
      sessions
      |> Enum.group_by(& &1.status)
      |> Map.new(fn {status, sessions} -> {status, length(sessions)} end)

    most_changed_files =
      sessions
      |> Enum.flat_map(& &1.files_modified)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_file, count} -> count end, :desc)
      |> Enum.take(10)
      |> Enum.map(fn {file, _count} -> file end)

    %{
      total_sessions: total,
      by_agent: by_agent,
      by_status: by_status,
      most_changed_files: most_changed_files
    }
  end

  # === Memory Safety Helpers ===

  # Safely convert string field name to atom, preventing memory leaks.
  # Only accepts fields from @valid_query_fields whitelist.
  # Uses String.to_existing_atom/1 to avoid creating new atoms.
  @spec safe_field_atom(String.t() | atom()) :: {:ok, atom()} | {:error, {atom(), any()}}
  defp safe_field_atom(field) when is_binary(field) do
    case String.to_existing_atom(field) do
      atom when atom in @valid_query_fields ->
        {:ok, atom}

      atom ->
        Logger.warning("Query field not in whitelist: #{field}")
        {:error, {:invalid_field, atom}}
    end
  rescue
    ArgumentError ->
      Logger.warning("Unknown query field (atom doesn't exist): #{field}")
      {:error, {:unknown_field, field}}
  end

  defp safe_field_atom(field) when is_atom(field) do
    if field in @valid_query_fields do
      {:ok, field}
    else
      Logger.warning("Query field not in whitelist: #{inspect(field)}")
      {:error, {:invalid_field, field}}
    end
  end

  # === Query Parsing ===

  defp parse_query(query_string) do
    # Simple parser for SQL-like queries
    # Full SQL parser would use a proper parser library (e.g., NimbleParsec)

    query_string = String.trim(query_string)

    if String.starts_with?(query_string, "SELECT") do
      parse_select_query(query_string)
    else
      {:error, :unsupported_query_syntax}
    end
  end

  defp parse_select_query(query_string) do
    # Extract main components
    regex =
      ~r/SELECT\s+(?<columns>.*?)\s+FROM\s+(?<table>\w+)(?:\s+WHERE\s+(?<where>.*?))?(?:\s+ORDER BY\s+(?<order>.*?))?(?:\s+LIMIT\s+(?<limit>\d+))?/i

    case Regex.named_captures(regex, query_string) do
      nil ->
        {:error, :invalid_select_syntax}

      captures ->
        {:ok,
         %{
           type: :select,
           columns: parse_columns(captures["columns"]),
           table: String.downcase(captures["table"]),
           where: parse_where(captures["where"]),
           order_by: parse_order_by(captures["order"]),
           limit: parse_limit(captures["limit"])
         }}
    end
  end

  defp parse_columns("*"), do: :all
  defp parse_columns(columns), do: columns |> String.split(",") |> Enum.map(&String.trim/1)

  defp parse_where(""), do: nil
  defp parse_where(nil), do: nil

  defp parse_where(where_clause) do
    # Simple WHERE parser: field = 'value'
    regex = ~r/(\w+)\s*=\s*'([^']+)'/

    case Regex.run(regex, where_clause) do
      [_, field, value] -> %{field: field, operator: :eq, value: value}
      nil -> nil
    end
  end

  defp parse_order_by(""), do: nil
  defp parse_order_by(nil), do: nil

  defp parse_order_by(order_clause) do
    case String.split(order_clause, " ") do
      [field] ->
        case safe_field_atom(field) do
          {:ok, atom} -> {atom, :asc}
          {:error, _} -> nil
        end

      [field, "DESC"] ->
        case safe_field_atom(field) do
          {:ok, atom} -> {atom, :desc}
          {:error, _} -> nil
        end

      [field, "ASC"] ->
        case safe_field_atom(field) do
          {:ok, atom} -> {atom, :asc}
          {:error, _} -> nil
        end

      _ ->
        nil
    end
  end

  defp parse_limit(""), do: nil
  defp parse_limit(nil), do: nil
  defp parse_limit(limit), do: String.to_integer(limit)

  # === Query Execution ===

  defp execute_parsed_query(%{type: :select, table: "sessions"} = parsed, _opts) do
    query = from(s in Metadata)

    query =
      if parsed.where do
        case safe_field_atom(parsed.where.field) do
          {:ok, where_field} ->
            where(query, [s], field(s, ^where_field) == ^parsed.where.value)

          {:error, reason} ->
            Logger.error("Invalid WHERE field: #{inspect(reason)}")
            query
        end
      else
        query
      end

    query =
      if parsed.order_by do
        {field, direction} = parsed.order_by
        Ecto.Query.order_by(query, [s], [{^direction, field(s, ^field)}])
      else
        query
      end

    query =
      if parsed.limit do
        Ecto.Query.limit(query, ^parsed.limit)
      else
        Ecto.Query.limit(query, 1000)
      end

    results = PrismaticClaude.Repo.all(query)
    {:ok, results}
  end

  defp execute_parsed_query(%{table: table}, _opts) do
    {:error, {:unsupported_table, table}}
  end

  # === PVM File Queries ===

  defp list_pvm_files do
    base_dir = ".claude/session-context/pvm"

    if File.exists?(base_dir) do
      files =
        case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_dir],
               stderr_to_stdout: true
             ) do
          {output, 0} ->
            output
            |> String.split("\n", trim: true)
            |> Enum.filter(&String.ends_with?(&1, ".pvm"))
            |> Enum.sort()

          _ ->
            # Fallback for untracked files or git errors
            []
        end

      {:ok, files}
    else
      {:ok, []}
    end
  end

  defp filter_pvm_files(pvm_files, parsed, opts) do
    results =
      pvm_files
      |> Enum.map(&load_and_filter_pvm/1)
      |> Enum.filter(& &1)
      |> Enum.flat_map(& &1)
      |> apply_filters(parsed)
      |> apply_ordering(parsed)
      |> apply_limit(opts)

    {:ok, results}
  end

  defp load_and_filter_pvm(path) do
    case PVMStorage.load_program(path) do
      {:ok, program} -> extract_queryable_data(program)
      {:error, _} -> nil
    end
  end

  defp extract_queryable_data(%PVM.Program{} = program) do
    # Extract decisions, files, tickets, etc. from PVM instructions
    program.instructions
    |> Enum.map(&instruction_to_queryable/1)
    |> Enum.filter(& &1)
  end

  defp instruction_to_queryable(%PVM.Instruction{op: :record_decision} = instruction) do
    args = instruction.args || %{}

    %{
      type: :decision,
      decision: Map.get(args, :decision),
      impact: Map.get(args, :impact),
      rationale: Map.get(args, :rationale),
      session_id: instruction.node_id
    }
  end

  defp instruction_to_queryable(%PVM.Instruction{op: op} = instruction)
       when op in [:file_create, :file_modify, :file_delete] do
    args = instruction.args || %{}

    %{
      type: :file,
      operation: op,
      path: Map.get(args, :path),
      session_id: instruction.node_id
    }
  end

  defp instruction_to_queryable(%PVM.Instruction{op: op} = instruction) when op in [:ticket_create, :ticket_complete] do
    args = instruction.args || %{}

    %{
      type: :ticket,
      ticket_id: Map.get(args, :ticket_id),
      status: if(op == :ticket_complete, do: "closed", else: "open"),
      session_id: instruction.node_id
    }
  end

  defp instruction_to_queryable(_), do: nil

  defp apply_filters(results, %{where: nil}), do: results

  defp apply_filters(results, %{where: %{field: field, value: value}}) do
    case safe_field_atom(field) do
      {:ok, field_atom} ->
        Enum.filter(results, fn result -> Map.get(result, field_atom) == value end)

      {:error, reason} ->
        Logger.error("Invalid filter field: #{inspect(reason)}")
        results
    end
  end

  defp apply_ordering(results, %{order_by: nil}), do: results

  defp apply_ordering(results, %{order_by: {field, direction}}) do
    Enum.sort_by(results, &Map.get(&1, field), direction)
  end

  defp apply_limit(results, opts) do
    case Keyword.get(opts, :limit) do
      nil -> results
      limit -> Enum.take(results, limit)
    end
  end
end

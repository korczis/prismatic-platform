defmodule PrismaticDd.Case.Store do
  @moduledoc """
  GenServer for case persistence.

  Storage strategy:
  - ETS table for fast reads
  - File-based JSON for durability (one file per case)
  - Directory structure: data/cases/{case_id}/case.json
  - Each case directory also contains:
    - README.md - Case overview
    - AGENTS.md - AI agent notes
    - CLAUDE.md - Session context
  """

  use GenServer

  alias PrismaticDd.Case

  require Logger

  @ets_table :prismatic_dd_cases

  # Client API

  @doc """
  Starts the case store.
  """
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets a case by ID.
  """
  @spec get(String.t()) :: {:ok, Case.t()} | {:error, :not_found}
  def get(id) do
    case :ets.lookup(@ets_table, id) do
      [{^id, case_data}] ->
        {:ok, case_data}

      [] ->
        # Try fuzzy match (lookup by slug suffix)
        # Scan ETS table for ID ending with "-#{id}"
        match =
          :ets.tab2list(@ets_table)
          |> Enum.find(fn {key, _data} -> String.ends_with?(key, "-#{id}") end)

        case match do
          {_key, case_data} -> {:ok, case_data}
          nil -> {:error, :not_found}
        end
    end
  end

  @doc """
  Lists all cases, optionally filtered by status.
  """
  @spec list(status :: atom() | nil) :: [Case.t()]
  def list(status \\ nil) do
    :ets.tab2list(@ets_table)
    |> Enum.map(fn {_id, case_data} -> case_data end)
    |> then(fn cases ->
      if status, do: Enum.filter(cases, &(&1.status == status)), else: cases
    end)
    |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})
  end

  @doc """
  Saves a case (create or update).
  """
  @spec save(Case.t()) :: {:ok, Case.t()} | {:error, term()}
  def save(%Case{} = case_data) do
    GenServer.call(__MODULE__, {:save, case_data})
  end

  @doc """
  Deletes a case by ID.
  """
  @spec delete(String.t()) :: :ok | {:error, :not_found}
  def delete(id) do
    GenServer.call(__MODULE__, {:delete, id})
  end

  @doc """
  Searches cases by name (case-insensitive partial match).
  """
  @spec search(String.t()) :: [Case.t()]
  def search(query) do
    query_lower = String.downcase(query)

    list()
    |> Enum.filter(fn case_data ->
      String.contains?(String.downcase(case_data.name), query_lower)
    end)
  end

  @doc """
  Gets the README.md content for a case.
  """
  @spec get_readme(String.t()) :: {:ok, String.t()} | {:error, term()}
  def get_readme(case_id) do
    path = Path.join(case_dir(case_id), "README.md")
    File.read(path)
  end

  @doc """
  Updates the README.md content for a case.
  """
  @spec put_readme(String.t(), String.t()) :: :ok | {:error, term()}
  def put_readme(case_id, content) do
    GenServer.call(__MODULE__, {:put_readme, case_id, content})
  end

  @doc """
  Gets the AGENTS.md content for a case.
  """
  @spec get_agents_md(String.t()) :: {:ok, String.t()} | {:error, term()}
  def get_agents_md(case_id) do
    path = Path.join(case_dir(case_id), "AGENTS.md")
    File.read(path)
  end

  @doc """
  Updates the AGENTS.md content for a case.
  """
  @spec put_agents_md(String.t(), String.t()) :: :ok | {:error, term()}
  def put_agents_md(case_id, content) do
    GenServer.call(__MODULE__, {:put_agents_md, case_id, content})
  end

  @doc """
  Gets the CLAUDE.md content for a case.
  """
  @spec get_claude_md(String.t()) :: {:ok, String.t()} | {:error, term()}
  def get_claude_md(case_id) do
    path = Path.join(case_dir(case_id), "CLAUDE.md")
    File.read(path)
  end

  @doc """
  Updates the CLAUDE.md content for a case.
  """
  @spec put_claude_md(String.t(), String.t()) :: :ok | {:error, term()}
  def put_claude_md(case_id, content) do
    GenServer.call(__MODULE__, {:put_claude_md, case_id, content})
  end

  @doc """
  Reloads all cases from disk into ETS table.
  """
  @spec reload() :: :ok
  def reload() do
    GenServer.call(__MODULE__, :reload)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    # Create ETS table
    :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])

    # Defer loading to handle_continue to avoid blocking startup
    # and to allow handling cases where Prismatic.Repo is not yet started
    {:ok, %{}, {:continue, :load_cases}}
  end

  @impl true
  def handle_continue(:load_cases, state) do
    attempt_load_cases()
    {:noreply, state}
  end

  @impl true
  def handle_info(:retry_load_cases, state) do
    attempt_load_cases()
    {:noreply, state}
  end

  @impl true
  def handle_call({:save, case_data}, _from, state) do
    # Update timestamp
    case_data = %{case_data | updated_at: DateTime.utc_now() |> DateTime.truncate(:second)}

    # Write to ETS
    :ets.insert(@ets_table, {case_data.id, case_data})

    # Persist to disk
    case persist_to_disk(case_data) do
      :ok ->
        # Write-through to PostgreSQL if enabled
        write_through_case(case_data)
        {:reply, {:ok, case_data}, state}

      {:error, reason} ->
        Logger.error("[CaseStore] Failed to persist case #{case_data.id}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:delete, id}, _from, state) do
    case :ets.lookup(@ets_table, id) do
      [{^id, _case_data}] ->
        :ets.delete(@ets_table, id)
        delete_from_disk(id)
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:put_readme, case_id, content}, _from, state) do
    result = write_case_file(case_id, "README.md", content)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:put_agents_md, case_id, content}, _from, state) do
    result = write_case_file(case_id, "AGENTS.md", content)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:put_claude_md, case_id, content}, _from, state) do
    result = write_case_file(case_id, "CLAUDE.md", content)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:reload, _from, state) do
    # Clear existing ETS data
    :ets.delete_all_objects(@ets_table)

    # Reload cases
    attempt_load_cases()

    {:reply, :ok, state}
  end

  # Private functions

  defp cases_dir do
    Path.join(PrismaticDd.Application.data_dir(), "cases")
  end

  defp case_dir(case_id) do
    Path.join(cases_dir(), case_id)
  end

  defp case_json_path(case_id) do
    Path.join(case_dir(case_id), "case.json")
  end

  defp persist_to_disk(%Case{} = case_data) do
    dir = case_dir(case_data.id)
    path = case_json_path(case_data.id)

    with :ok <- File.mkdir_p(dir),
         json <- Jason.encode!(Case.to_map(case_data), pretty: true),
         :ok <- File.write(path, json),
         :ok <- ensure_default_files(case_data) do
      :ok
    end
  end

  defp ensure_default_files(%Case{} = case_data) do
    dir = case_dir(case_data.id)

    # Create README.md if it doesn't exist
    readme_path = Path.join(dir, "README.md")

    unless File.exists?(readme_path) do
      readme_content = """
      # #{case_data.name}

      #{case_data.description}

      ## Status
      - **Status**: #{Case.status_label(case_data.status)}
      - **Risk Level**: #{Case.risk_label(case_data.risk_level)}

      ## Entities
      #{Enum.map(case_data.entity_ids, &"- #{&1}") |> Enum.join("\n")}

      ## Notes
      #{case_data.notes}

      ---
      *Created: #{DateTime.to_iso8601(case_data.created_at)}*
      """

      File.write(readme_path, readme_content)
    end

    # Create AGENTS.md if it doesn't exist
    agents_path = Path.join(dir, "AGENTS.md")

    unless File.exists?(agents_path) do
      agents_content = """
      # Agent Notes - #{case_data.name}

      This file contains notes and findings from AI agents working on this case.

      ## Investigation Notes

      *No notes yet.*

      ## Findings

      *No findings yet.*
      """

      File.write(agents_path, agents_content)
    end

    # Create CLAUDE.md if it doesn't exist
    claude_path = Path.join(dir, "CLAUDE.md")

    unless File.exists?(claude_path) do
      claude_content = """
      # Case Context - #{case_data.name}

      ## Case Overview
      - **ID**: #{case_data.id}
      - **Name**: #{case_data.name}
      - **Status**: #{Case.status_label(case_data.status)}
      - **Risk**: #{Case.risk_label(case_data.risk_level)}

      ## Investigation Scope

      #{case_data.description}

      ## Key Entities

      #{Enum.map(case_data.entity_ids, &"- `#{&1}`") |> Enum.join("\n")}

      ## Session History

      *No sessions recorded yet.*
      """

      File.write(claude_path, claude_content)
    end

    :ok
  end

  defp delete_from_disk(case_id) do
    dir = case_dir(case_id)

    case File.rm_rf(dir) do
      {:ok, _} -> :ok
      {:error, reason, _} -> {:error, reason}
    end
  end

  defp write_case_file(case_id, filename, content) do
    dir = case_dir(case_id)
    path = Path.join(dir, filename)

    with :ok <- File.mkdir_p(dir),
         :ok <- File.write(path, content) do
      :ok
    end
  end

  defp attempt_load_cases do
    alias PrismaticDd.Persistence.WriteThrough

    if WriteThrough.enabled?() do
      # Check if Repo is available as it might be in an app starting later
      if Process.whereis(Prismatic.Repo) do
        try do
          do_load_from_postgres()
        rescue
          e ->
            Logger.error("[CaseStore] Error loading from PostgreSQL: #{inspect(e)}")
            Logger.info("[CaseStore] Falling back to disk load due to DB error")
            load_all_from_disk()
        end
      else
        Logger.info("[CaseStore] Prismatic.Repo not ready. Retrying case load in 1s...")
        Process.send_after(self(), :retry_load_cases, 1000)
      end
    else
      load_all_from_disk()
    end
  end

  defp do_load_from_postgres do
    alias PrismaticDd.Persistence.WriteThrough

    case WriteThrough.load_all_cases() do
      [] ->
        # If DB is empty, try loading from disk and migrate
        Logger.info("[CaseStore] PostgreSQL is empty, loading from disk...")
        load_all_from_disk()
        migrate_to_postgres()

      sql_cases ->
        Logger.info("[CaseStore] Loaded #{length(sql_cases)} cases from PostgreSQL")
        Enum.each(sql_cases, fn case_data ->
          :ets.insert(@ets_table, {case_data.id, case_data})
        end)
    end
  end

  defp load_all_from_disk do
    dir = cases_dir()

    if File.dir?(dir) do
      dir
      |> File.ls!()
      |> Enum.each(fn case_id ->
        json_path = case_json_path(case_id)

        if File.exists?(json_path) do
          load_case_file(json_path)
        end
      end)
    else
      File.mkdir_p!(dir)
    end
  end

  defp migrate_to_postgres do
    alias PrismaticDd.Persistence.WriteThrough

    list()
    |> Enum.each(fn case_data ->
      case WriteThrough.upsert_case(case_data) do
        {:ok, _record} -> :ok
        {:error, reason} -> Logger.warning("[CaseStore] Failed to migrate case #{case_data.id}: #{inspect(reason)}")
      end
    end)
  end

  defp load_case_file(path) do
    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            case_data = Case.from_map(data)
            :ets.insert(@ets_table, {case_data.id, case_data})

          {:error, reason} ->
            Logger.warning("[CaseStore] Failed to parse #{path}: #{inspect(reason)}")
        end

      {:error, reason} ->
        Logger.warning("[CaseStore] Failed to read #{path}: #{inspect(reason)}")
    end
  end

  defp write_through_case(case_data) do
    alias PrismaticDd.Persistence.WriteThrough

    if WriteThrough.enabled?() do
      case WriteThrough.upsert_case(case_data) do
        {:ok, _record} -> :ok
        {:error, reason} -> Logger.warning("[CaseStore] PostgreSQL write-through failed: #{inspect(reason)}")
        :disabled -> :ok
      end
    end
  end
end

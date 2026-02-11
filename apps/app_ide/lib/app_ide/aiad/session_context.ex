defmodule AppIde.AIAD.SessionContext do
  @moduledoc """
  Manages Claude session context files.

  Provides load, save, and listing capabilities for session context files
  stored in `.claude/session-context/`. Supports auto-save intervals and
  context restoration from previous sessions.

  ## Session Context Format

  Session context files are markdown documents containing:
  - Session objectives and outcomes
  - Actions taken and files modified
  - Key decisions and rationale
  - Next steps and recommendations
  - Timestamp and duration information

  ## Usage

      # List recent sessions
      AppIde.AIAD.SessionContext.list_recent(10)

      # Load a specific session
      {:ok, content} = AppIde.AIAD.SessionContext.load("2026-02-11-session")

      # Save current session context
      AppIde.AIAD.SessionContext.save("feature-work", content)

      # Get the latest session
      {:ok, session} = AppIde.AIAD.SessionContext.latest()
  """

  require Logger

  @session_context_dir ".claude/session-context"

  @type session_info :: %{
          name: String.t(),
          path: String.t(),
          size: non_neg_integer(),
          modified_at: NaiveDateTime.t() | nil,
          preview: String.t()
        }

  # -------------------------------------------------------------------------
  # Public API
  # -------------------------------------------------------------------------

  @doc """
  Lists all session context files, sorted by modification time (newest first).
  """
  @spec list_all(String.t()) :: [session_info()]
  def list_all(project_root \\ default_project_root()) do
    dir = Path.join(project_root, @session_context_dir)

    if File.dir?(dir) do
      dir
      |> Path.join("*.md")
      |> Path.wildcard()
      |> Enum.map(&build_session_info/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.modified_at, {:desc, NaiveDateTime})
    else
      []
    end
  end

  @doc """
  Lists the N most recent session context files.
  """
  @spec list_recent(non_neg_integer(), String.t()) :: [session_info()]
  def list_recent(count \\ 10, project_root \\ default_project_root()) do
    list_all(project_root) |> Enum.take(count)
  end

  @doc """
  Loads the content of a session context file.
  """
  @spec load(String.t(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def load(session_name, project_root \\ default_project_root()) do
    file_path = resolve_session_path(session_name, project_root)

    case File.read(file_path) do
      {:ok, content} -> {:ok, content}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Saves content as a session context file.

  Uses the naming convention: `YYYY-MM-DD-{description}-session.md`
  """
  @spec save(String.t(), String.t(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def save(description, content, project_root \\ default_project_root()) do
    dir = Path.join(project_root, @session_context_dir)
    File.mkdir_p!(dir)

    date = Date.utc_today() |> Calendar.strftime("%Y-%m-%d")
    sanitized = sanitize_filename(description)
    filename = "#{date}-#{sanitized}-session.md"
    file_path = Path.join(dir, filename)

    case File.write(file_path, content) do
      :ok ->
        Logger.info("[AppIde.AIAD.SessionContext] Saved session: #{filename}")
        {:ok, file_path}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Returns the latest session context file.
  """
  @spec latest(String.t()) :: {:ok, session_info()} | {:error, :no_sessions}
  def latest(project_root \\ default_project_root()) do
    case list_recent(1, project_root) do
      [session | _] -> {:ok, session}
      [] -> {:error, :no_sessions}
    end
  end

  @doc """
  Searches session context files by content.
  """
  @spec search(String.t(), String.t()) :: [session_info()]
  def search(query, project_root \\ default_project_root()) do
    query_lower = String.downcase(query)

    list_all(project_root)
    |> Enum.filter(fn session ->
      name_match = String.contains?(String.downcase(session.name), query_lower)
      preview_match = String.contains?(String.downcase(session.preview), query_lower)
      name_match or preview_match
    end)
  end

  # -------------------------------------------------------------------------
  # Private functions
  # -------------------------------------------------------------------------

  defp build_session_info(file_path) do
    case File.stat(file_path) do
      {:ok, stat} ->
        content_preview =
          case File.read(file_path) do
            {:ok, content} -> String.slice(content, 0, 500)
            _ -> ""
          end

        %{
          name: Path.basename(file_path, ".md"),
          path: file_path,
          size: stat.size,
          modified_at: stat.mtime |> NaiveDateTime.from_erl!(),
          preview: content_preview
        }

      {:error, _reason} ->
        nil
    end
  end

  defp resolve_session_path(session_name, project_root) do
    dir = Path.join(project_root, @session_context_dir)

    cond do
      File.exists?(session_name) ->
        session_name

      File.exists?(Path.join(dir, session_name)) ->
        Path.join(dir, session_name)

      File.exists?(Path.join(dir, "#{session_name}.md")) ->
        Path.join(dir, "#{session_name}.md")

      true ->
        Path.join(dir, "#{session_name}.md")
    end
  end

  defp sanitize_filename(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\-]/, "-")
    |> String.replace(~r/-{2,}/, "-")
    |> String.trim("-")
    |> String.slice(0, 80)
  end

  defp default_project_root do
    Application.get_env(:app_ide, :aiad_project_root, File.cwd!())
  end
end

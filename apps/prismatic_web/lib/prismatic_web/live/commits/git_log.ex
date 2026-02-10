defmodule PrismaticWeb.Live.Commits.GitLog do
  @moduledoc """
  Git log data access for the commit browser.

  Provides structured access to git history via `System.cmd/3`,
  returning well-typed maps for commit listing, detail, and diff views.
  """

  @repo_path Application.compile_env(:prismatic_web, :repo_path, File.cwd!())

  @type commit_summary :: %{
          sha: String.t(),
          short_sha: String.t(),
          subject: String.t(),
          author: String.t(),
          date: String.t(),
          date_relative: String.t()
        }

  @type file_stat :: %{
          path: String.t(),
          status: String.t(),
          insertions: non_neg_integer(),
          deletions: non_neg_integer()
        }

  @type commit_detail :: %{
          sha: String.t(),
          short_sha: String.t(),
          subject: String.t(),
          body: String.t(),
          author: String.t(),
          author_email: String.t(),
          date: String.t(),
          date_relative: String.t(),
          parents: [String.t()],
          stats: %{
            files_changed: non_neg_integer(),
            insertions: non_neg_integer(),
            deletions: non_neg_integer()
          },
          files: [file_stat()]
        }

  @doc """
  Lists commits with pagination support.

  ## Options

    * `:page` - page number (default: 1)
    * `:per_page` - commits per page (default: 50)
    * `:search` - filter commits by message substring (default: nil)

  Returns `{:ok, commits, total_count}` or `{:error, reason}`.
  """
  @spec list_commits(keyword()) :: {:ok, [commit_summary()], non_neg_integer()} | {:error, String.t()}
  def list_commits(opts \\ []) do
    page = Keyword.get(opts, :page, 1)
    per_page = Keyword.get(opts, :per_page, 50)
    search = Keyword.get(opts, :search, nil)
    offset = (page - 1) * per_page

    {total, _} = total_commit_count(search)

    args =
      ["log", "--format=%H|%h|%s|%an|%aI|%ar"] ++
        search_args(search) ++
        ["-n", to_string(per_page), "--skip", to_string(offset)]

    case git_cmd(args) do
      {:ok, output} ->
        commits =
          output
          |> String.split("\n", trim: true)
          |> Enum.map(&parse_commit_line/1)
          |> Enum.reject(&is_nil/1)

        {:ok, commits, total}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Returns full commit details for a given SHA.
  """
  @spec get_commit(String.t()) :: {:ok, commit_detail()} | {:error, String.t()}
  def get_commit(sha) do
    sanitized = sanitize_ref(sha)

    format = "%H|%h|%s|%an|%ae|%aI|%ar|%P"

    with {:ok, meta_output} <- git_cmd(["show", "-s", "--format=#{format}", sanitized]),
         {:ok, stat_output} <- git_cmd(["show", "--stat", "--format=", sanitized]),
         {:ok, numstat_output} <- git_cmd(["show", "--numstat", "--format=", sanitized]),
         {:ok, body_output} <- git_cmd(["log", "-1", "--format=%b", sanitized]) do
      meta_line = meta_output |> String.split("\n", trim: true) |> List.first("")
      {files, stats} = parse_numstat(numstat_output, stat_output)

      commit = parse_commit_detail(meta_line, body_output, files, stats)
      {:ok, commit}
    end
  end

  @doc """
  Returns the raw unified diff for a commit.
  """
  @spec get_diff(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def get_diff(sha) do
    sanitized = sanitize_ref(sha)
    git_cmd(["diff", "#{sanitized}^..#{sanitized}"])
  end

  @doc """
  Returns the raw diff for a specific file within a commit.
  """
  @spec get_file_diff(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def get_file_diff(sha, file_path) do
    sanitized = sanitize_ref(sha)
    git_cmd(["diff", "#{sanitized}^..#{sanitized}", "--", file_path])
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  defp git_cmd(args) do
    case System.cmd("git", args, cd: @repo_path, stderr_to_stdout: true) do
      {output, 0} ->
        {:ok, String.trim(output)}

      {error, _code} ->
        {:error, String.trim(error)}
    end
  end

  defp total_commit_count(search) do
    args = ["rev-list", "--count", "HEAD"] ++ search_args(search)

    case git_cmd(args) do
      {:ok, count_str} ->
        {String.to_integer(String.trim(count_str)), 0}

      {:error, _} ->
        {0, 1}
    end
  end

  defp search_args(nil), do: []
  defp search_args(""), do: []
  defp search_args(term), do: ["--grep=#{term}", "--regexp-ignore-case"]

  defp sanitize_ref(ref) do
    ref
    |> String.trim()
    |> String.replace(~r/[^a-zA-Z0-9_\-\/\.]/, "")
    |> String.slice(0, 64)
  end

  defp parse_commit_line(line) do
    case String.split(line, "|", parts: 6) do
      [sha, short_sha, subject, author, date, date_relative] ->
        %{
          sha: sha,
          short_sha: short_sha,
          subject: subject,
          author: author,
          date: date,
          date_relative: date_relative
        }

      _ ->
        nil
    end
  end

  defp parse_commit_detail(meta_line, body, files, stats) do
    case String.split(meta_line, "|", parts: 8) do
      [sha, short_sha, subject, author, email, date, date_relative, parents_str] ->
        parents =
          parents_str
          |> String.split(" ", trim: true)

        %{
          sha: sha,
          short_sha: short_sha,
          subject: subject,
          body: String.trim(body),
          author: author,
          author_email: email,
          date: date,
          date_relative: date_relative,
          parents: parents,
          stats: stats,
          files: files
        }

      _ ->
        %{
          sha: "",
          short_sha: "",
          subject: "Unknown commit",
          body: "",
          author: "Unknown",
          author_email: "",
          date: "",
          date_relative: "",
          parents: [],
          stats: stats,
          files: files
        }
    end
  end

  defp parse_numstat(numstat_output, stat_output) do
    files =
      numstat_output
      |> String.split("\n", trim: true)
      |> Enum.map(fn line ->
        case String.split(line, "\t", parts: 3) do
          [ins, del, path] ->
            status = infer_status(ins, del, path, stat_output)

            %{
              path: path,
              status: status,
              insertions: parse_int(ins),
              deletions: parse_int(del)
            }

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    total_ins = files |> Enum.map(& &1.insertions) |> Enum.sum()
    total_del = files |> Enum.map(& &1.deletions) |> Enum.sum()

    stats = %{
      files_changed: length(files),
      insertions: total_ins,
      deletions: total_del
    }

    {files, stats}
  end

  defp infer_status(ins, del, _path, _stat_output) do
    cond do
      del == "0" and ins != "0" -> "A"
      ins == "0" and del != "0" -> "D"
      true -> "M"
    end
  end

  defp parse_int("-"), do: 0

  defp parse_int(str) do
    case Integer.parse(str) do
      {n, _} -> n
      :error -> 0
    end
  end
end

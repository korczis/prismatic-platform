# DOCS:NO_DOCTEST_OK - Writes and reads the on-disk GitLab identity cache; covered by test/prismatic/milestones/gitlab/cache_test.exs
defmodule Prismatic.Milestones.GitLab.Cache do
  @moduledoc """
  The projection cache: GitLab identities produced by a sync, stored next to
  the spec as `<key>.gitlab.json`.

  This file is a cache, never a source of truth. Reconciliation always
  re-derives every identity from GitLab (marker first, exact title only for
  unmarked issues) and never reads this file; its only consumer is
  `mix milestone.inspect` without `--remote`, which uses it to show `#iid`
  references offline. Deleting it is always safe.
  """

  @typedoc "Cached identities."
  @type t :: %{
          spec: String.t(),
          revision: pos_integer(),
          project: String.t() | nil,
          milestone: map() | nil,
          issues: %{String.t() => map()},
          synced_at: String.t() | nil
        }

  @doc "Builds a cache map from a reconciled state."
  @spec build(
          String.t(),
          pos_integer(),
          String.t() | nil,
          map() | nil,
          %{String.t() => map()},
          DateTime.t()
        ) :: t()
  def build(spec_key, revision, project, milestone, issues, now) do
    %{
      spec: spec_key,
      revision: revision,
      project: project,
      milestone: milestone && Map.take(milestone, [:id, :iid, :title, :web_url]),
      issues:
        Map.new(issues, fn {key, issue} -> {key, Map.take(issue, [:id, :iid, :web_url])} end),
      synced_at: DateTime.to_iso8601(now)
    }
  end

  @doc "Writes the cache as pretty JSON; returns the path."
  @spec write(Path.t(), t()) :: {:ok, Path.t()} | {:error, File.posix()}
  def write(path, cache) do
    with :ok <- File.mkdir_p(Path.dirname(path)),
         :ok <- File.write(path, Jason.encode!(cache, pretty: true) <> "\n") do
      {:ok, path}
    end
  end

  @doc """
  Reads a cache file. A missing or malformed file is `{:ok, nil}` — the
  cache is advisory.
  """
  @spec read(Path.t()) :: {:ok, t() | nil}
  def read(path) do
    with {:ok, content} <- File.read(path),
         {:ok, decoded} when is_map(decoded) <- Jason.decode(content) do
      {:ok, normalize(decoded)}
    else
      _other -> {:ok, nil}
    end
  end

  @doc "Known `key => iid` pairs from a cache (or `%{}` for `nil`)."
  @spec iids(t() | nil) :: %{String.t() => pos_integer()}
  def iids(nil), do: %{}

  def iids(%{issues: issues}) do
    issues
    |> Enum.flat_map(fn
      {key, %{iid: iid}} when is_integer(iid) -> [{key, iid}]
      _other -> []
    end)
    |> Map.new()
  end

  defp normalize(decoded) do
    %{
      spec: decoded["spec"],
      revision: decoded["revision"] || 1,
      project: decoded["project"],
      milestone: decoded["milestone"] && atomize(decoded["milestone"]),
      issues: Map.new(decoded["issues"] || %{}, fn {key, issue} -> {key, atomize(issue)} end),
      synced_at: decoded["synced_at"]
    }
  end

  defp atomize(map) when is_map(map) do
    Enum.reduce(["id", "iid", "title", "web_url"], %{}, fn field, acc ->
      case Map.fetch(map, field) do
        {:ok, value} -> Map.put(acc, String.to_existing_atom(field), value)
        :error -> acc
      end
    end)
  end
end

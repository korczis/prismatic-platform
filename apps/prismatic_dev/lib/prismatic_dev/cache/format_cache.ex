defmodule Prismatic.Dev.Cache.FormatCache do
  @moduledoc """
  Removes `mix format`'s subdirectory cache from a build directory (#2072).

  At an umbrella root, `mix format` caches the evaluated `apps/*`
  formatters in `<build_dir>/.mix/cached_dot_formatter`. Mix 1.19 stores the
  subdirectories as **absolute** paths (`format.ex:541-545`) and reuses the
  file whenever it is not older than the formatter sources it lists
  (`format.ex:495-499`); it never compares the current directory. A file that
  was written by another checkout therefore makes `mix format
  --check-formatted` check that checkout's files and skip this one's:
  a false block on the sibling's unformatted code, or a false pass on our own.

  A build restored with `mix dev.cache restore` is copied verbatim, without
  `Prismatic.Dev.Seed.Relocate`, so a cache written at the producer's path
  arrives intact. Deleting it is always safe: Mix rebuilds it on the next
  `mix format`, at the cost of re-evaluating the subdirectory formatters.
  """

  @file_name "cached_dot_formatter"

  @typedoc "Why the cache could not be removed."
  @type error :: {:format_cache_purge_failed, Path.t(), File.posix()}

  @doc """
  The cache file Mix keeps for a root project whose build directory is `build_dir`.

  ## Examples

      iex> Prismatic.Dev.Cache.FormatCache.path("/r/_build/dev")
      "/r/_build/dev/.mix/cached_dot_formatter"
  """
  @spec path(Path.t()) :: Path.t()
  def path(build_dir), do: Path.join([build_dir, ".mix", @file_name])

  @doc """
  Delete the cache under `build_dir`.

  Returns `{:ok, :removed}`, `{:ok, :absent}` when there was none, or a
  typed error naming the file when it exists and cannot be removed.
  """
  @spec purge(Path.t()) :: {:ok, :removed | :absent} | {:error, error()}
  def purge(build_dir) do
    target = path(build_dir)

    case File.rm(target) do
      :ok -> {:ok, :removed}
      {:error, :enoent} -> {:ok, :absent}
      {:error, reason} -> {:error, {:format_cache_purge_failed, target, reason}}
    end
  end
end

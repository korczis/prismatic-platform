defmodule Prismatic.Dev.Bench.Fixture do
  @moduledoc """
  Deterministic, reversible edits for benchmark scenarios.

  `apply_edit/2` appends one no-op comment line carrying a unique marker to a file
  and remembers the exact original bytes; `revert/1` restores those bytes.
  Reverting by content restore (never `git checkout`) means the fixture works
  on dirty trees and never touches files it did not edit. `with_fixture/3`
  wraps a function so the revert runs even when the function raises or exits.

  The comment syntax follows the file extension: `#` for `.ex`/`.exs`,
  `<!-- -->` for `.heex`/`.html`/`.eex`.
  """

  @enforce_keys [:path, :original, :marker]
  defstruct [:path, :original, :marker, :line]

  @typedoc "Applied fixture handle."
  @type t :: %__MODULE__{
          path: String.t(),
          original: binary(),
          marker: String.t(),
          line: String.t()
        }

  @doc """
  A fresh marker: `bench-<label>-<hex token>`.
  """
  @spec marker(String.t()) :: String.t()
  def marker(label) when is_binary(label) do
    token = :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
    "bench-#{label}-#{token}"
  end

  @doc """
  The comment line appended for `path` carrying `marker`, including the
  leading newline guard and trailing newline.

  ## Examples

      iex> Prismatic.Dev.Bench.Fixture.comment_line("lib/a.ex", "bench-C-abc")
      "# bench-C-abc\\n"
      iex> Prismatic.Dev.Bench.Fixture.comment_line("x/app.html.heex", "bench-F-abc")
      "<!-- bench-F-abc -->\\n"
  """
  @spec comment_line(String.t(), String.t()) :: String.t()
  def comment_line(path, marker) do
    case Path.extname(path) do
      ext when ext in [".heex", ".eex", ".leex", ".html"] -> "<!-- #{marker} -->\n"
      _ -> "# #{marker}\n"
    end
  end

  @doc """
  Append the marker comment to `path`. Returns the handle needed by
  `revert/1`. Fails when the file is missing or unreadable.
  """
  @spec apply_edit(String.t(), String.t()) :: {:ok, t()} | {:error, String.t()}
  def apply_edit(path, marker) when is_binary(path) and is_binary(marker) do
    with {:ok, original} <- read(path),
         line = comment_line(path, marker),
         :ok <- write(path, [original, newline_guard(original), line]) do
      {:ok, %__MODULE__{path: path, original: original, marker: marker, line: line}}
    end
  end

  @doc """
  Restore the original bytes recorded in the handle.
  """
  @spec revert(t()) :: :ok | {:error, String.t()}
  def revert(%__MODULE__{path: path, original: original}), do: write(path, original)

  @doc """
  `true` when the file currently ends with the fixture line.
  """
  @spec applied?(t()) :: boolean()
  def applied?(%__MODULE__{path: path, line: line}) do
    case File.read(path) do
      {:ok, body} -> String.ends_with?(body, line)
      {:error, _} -> false
    end
  end

  @doc """
  Apply, run `fun.(handle)`, revert — the revert runs in an `after` clause so
  a raise or exit inside `fun` still leaves the file restored. Returns
  `{:ok, fun_result}` or the apply error.
  """
  @spec with_fixture(String.t(), String.t(), (t() -> result)) ::
          {:ok, result} | {:error, String.t()}
        when result: term()
  def with_fixture(path, marker, fun) when is_function(fun, 1) do
    case apply_edit(path, marker) do
      {:ok, handle} ->
        try do
          {:ok, fun.(handle)}
        after
          revert(handle)
        end

      {:error, _} = error ->
        error
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp newline_guard(""), do: ""
  defp newline_guard(original), do: if(String.ends_with?(original, "\n"), do: "", else: "\n")

  defp read(path) do
    case File.read(path) do
      {:ok, body} -> {:ok, body}
      {:error, posix} -> {:error, "cannot read fixture #{path}: #{inspect(posix)}"}
    end
  end

  defp write(path, iodata) do
    case File.write(path, iodata) do
      :ok -> :ok
      {:error, posix} -> {:error, "cannot write fixture #{path}: #{inspect(posix)}"}
    end
  end
end

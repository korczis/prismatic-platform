# DOCS:EXEMPT - Internal build-tooling support module, no public API surface
# KNOW:INTERNAL - Documentation-portal build plumbing, no domain concept
defmodule Prismatic.Docs.PortalBuild do
  @moduledoc """
  Orchestrates a full ExDoc documentation-portal build: generate into a
  staging directory via ExDoc's own `mix docs` task, validate the staged
  output (`Prismatic.Docs.PortalOutput.validate/1`), stamp it with build
  metadata, then atomically swap it into place as `doc/` — the directory
  `PrismaticWeb.Plugs.ExDocStatic` serves.

  ## Why a staging directory + swap, instead of letting `mix docs` write straight into `doc/`

  ExDoc's own `mix docs` task (configured in the umbrella root `mix.exs` via
  `docs_config/0`, `output: "doc"`) already writes directly into `doc/` at
  the project root, which is exactly the directory `ExDocStatic` reads from
  — no relocation or copy step is needed for *where* the files land.

  What is missing from plain `mix docs` is atomicity: it does not clean its
  output directory before writing, so a failed or interrupted run (bad extra
  markdown, a crashed formatter, a full disk, ...) can leave `doc/` in a
  half-written state that `ExDocStatic` would happily serve as if it were
  complete. To avoid that, `build/0`:

    1. generates into a fresh `doc.tmp/` staging directory (via ExDoc's
       `--output` CLI switch, which the `mix docs` task documents as having
       higher precedence than the `mix.exs` `docs:` config),
    2. validates the staged output,
    3. writes `doc.tmp/build_metadata.json` with version/git provenance,
    4. only then swaps `doc.tmp/` into place as `doc/`, by renaming the
       previous `doc/` out of the way to `doc.stale/`, renaming `doc.tmp/`
       to `doc/`, and finally removing `doc.stale/`.

  The rename pair is not a single atomic syscall — there is no portable
  directory-swap primitive — but both renames are same-filesystem metadata
  operations, so the window in which `doc/` does not exist is minimal, and
  during that window `ExDocStatic` simply falls back to its "not generated"
  redirect rather than ever serving partial content. On failure at any step,
  the previous `doc/` (if any) is left completely untouched.

  ## Reuse across Mix tasks

  This module is deliberately free of `System.halt/1` calls, so it can be
  shared by:

    * `Mix.Tasks.Prismatic.Docs.Build` — calls `build/0` once and halts with
      the exit code matching the result.
    * `Mix.Tasks.Prismatic.Docs.Open` — calls `build/0` in-process (not via
      `Mix.Task.run/2`) when a (re)build is needed, and must keep running
      afterwards to open a browser; going through
      `Mix.Tasks.Prismatic.Docs.Build` as a sub-task would halt the VM
      before that could happen.
  """

  alias Prismatic.Docs.PortalOutput

  @type build_result :: %{
          dir: String.t(),
          version: String.t(),
          git_sha: String.t(),
          git_ref: String.t()
        }

  @type build_error ::
          {:validation, [String.t()]}
          | {:exception, String.t()}

  @doc """
  Generates, validates, and atomically publishes the documentation portal.

  Always leaves the filesystem in a consistent state: either the previous
  `doc/` (on any failure) or a fully-validated new `doc/` (on success).
  Staging (`doc.tmp/`) and swap-backup (`doc.stale/`) directories are always
  cleaned up before returning.
  """
  @spec build() :: {:ok, build_result()} | {:error, build_error()}
  def build do
    root = File.cwd!()
    final_dir = Path.join(root, "doc")
    tmp_dir = Path.join(root, "doc.tmp")
    stale_dir = Path.join(root, "doc.stale")

    version = to_string(Mix.Project.config()[:version] || "unknown")
    git_sha = git(["rev-parse", "HEAD"])
    git_ref = git(["rev-parse", "--abbrev-ref", "HEAD"])

    File.rm_rf!(tmp_dir)
    File.rm_rf!(stale_dir)

    Mix.Task.rerun("docs", ["--output", tmp_dir])

    case PortalOutput.validate(tmp_dir) do
      {:ok, _meta} ->
        write_metadata!(tmp_dir, version, git_sha, git_ref)
        swap!(final_dir, tmp_dir, stale_dir)
        File.rm_rf!(stale_dir)

        {:ok, %{dir: final_dir, version: version, git_sha: git_sha, git_ref: git_ref}}

      {:error, missing} ->
        File.rm_rf!(tmp_dir)
        {:error, {:validation, missing}}
    end
  rescue
    e -> {:error, {:exception, Exception.message(e)}}
  end

  @doc """
  The local URL the documentation portal is expected to be reachable at,
  derived from `PHX_HOST` / `PORT` env vars (defaulting to
  `localhost`/`4000`, matching Phoenix's own dev defaults).
  """
  @spec browser_url() :: String.t()
  def browser_url do
    host = System.get_env("PHX_HOST", "localhost")
    port = System.get_env("PORT", "4000")
    "http://#{host}:#{port}/docs/"
  end

  @doc "Shortens a full git SHA to its conventional 7-char form."
  @spec short_sha(String.t()) :: String.t()
  def short_sha("unknown"), do: "unknown"
  def short_sha(sha) when is_binary(sha), do: String.slice(sha, 0, 7)

  @spec swap!(String.t(), String.t(), String.t()) :: :ok
  defp swap!(final_dir, tmp_dir, stale_dir) do
    if File.dir?(final_dir) do
      case File.rename(final_dir, stale_dir) do
        :ok ->
          :ok

        {:error, reason} ->
          raise "failed to move existing #{final_dir} aside to #{stale_dir}: #{inspect(reason)}"
      end
    end

    case File.rename(tmp_dir, final_dir) do
      :ok ->
        :ok

      {:error, :exdev} ->
        # Cross-device staging dir (e.g. doc.tmp/ on a different mount than
        # the project root) — fall back to copy+remove, same idiom as
        # PrismaticPowerGraph.AtomicWriter.move_file/3.
        File.cp_r!(tmp_dir, final_dir)
        File.rm_rf!(tmp_dir)
        :ok

      {:error, reason} ->
        raise "failed to move #{tmp_dir} into place at #{final_dir}: #{inspect(reason)}"
    end
  end

  @spec write_metadata!(String.t(), String.t(), String.t(), String.t()) :: :ok
  defp write_metadata!(dir, version, git_sha, git_ref) do
    metadata = %{
      version: version,
      git_sha: git_sha,
      git_ref: git_ref,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      source: "ex_doc"
    }

    dir
    |> Path.join("build_metadata.json")
    |> File.write!(Jason.encode!(metadata, pretty: true))
  end

  @spec git([String.t()]) :: String.t()
  defp git(args) do
    case System.cmd("git", args, stderr_to_stdout: true) do
      {output, 0} -> String.trim(output)
      {_output, _exit_code} -> "unknown"
    end
  rescue
    _ -> "unknown"
  end
end

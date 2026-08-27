defmodule Prismatic.Dev.Validation.Trees do
  @moduledoc """
  Git plumbing behind result reuse: tree identities, blob identities and
  dirtiness probes — every call scrubbed with
  `Prismatic.Dev.Validation.GitEnv` so an inherited `GIT_DIR` /
  `GIT_INDEX_FILE` can never redirect a lookup (#1929 leak class).

  Identities are content identities, never timestamps: `git write-tree` on
  the index, `HEAD^{tree}`, `git merge-tree --write-tree` for the merge
  result, `<tree>:<path>` for a subtree, `git ls-files -s` / `git hash-object`
  for blobs. Touching a file's mtime changes none of them.
  """

  alias Prismatic.Dev.Validation.GitEnv

  @null_sha String.duplicate("0", 40)

  @typedoc "40-hex git object id."
  @type oid :: String.t()

  @doc "Run git in `repo_root`; `{:ok, trimmed_stdout}` or `{:error, message}`."
  @spec git(String.t(), [String.t()]) :: {:ok, String.t()} | {:error, String.t()}
  def git(repo_root, args) do
    case System.cmd("git", args, cd: repo_root, env: GitEnv.scrubbed(), stderr_to_stdout: true) do
      {out, 0} ->
        {:ok, String.trim_trailing(out, "\n")}

      {out, code} ->
        {:error,
         IO.iodata_to_binary([
           "git ",
           Enum.join(args, " "),
           " failed (",
           Integer.to_string(code),
           "): ",
           String.slice(String.trim(out), 0, 500)
         ])}
    end
  rescue
    e in ErlangError -> {:error, IO.iodata_to_binary(["git unavailable: ", Exception.message(e)])}
  end

  @doc "Tree id of the index (`git write-tree`) — the content a commit would record."
  @spec index_tree(String.t()) :: {:ok, oid()} | {:error, String.t()}
  def index_tree(repo_root), do: git(repo_root, ["write-tree"])

  @doc "Tree id of `HEAD`; `{:ok, nil}` in an unborn repository."
  @spec head_tree(String.t()) :: {:ok, oid() | nil} | {:error, String.t()}
  def head_tree(repo_root) do
    case git(repo_root, ["rev-parse", "--verify", "-q", "HEAD^{tree}"]) do
      {:ok, oid} -> {:ok, oid}
      {:error, _unborn} -> {:ok, nil}
    end
  end

  @doc "Commit id of `HEAD`; `{:ok, nil}` in an unborn repository."
  @spec head_sha(String.t()) :: {:ok, oid() | nil} | {:error, String.t()}
  def head_sha(repo_root) do
    case git(repo_root, ["rev-parse", "--verify", "-q", "HEAD"]) do
      {:ok, oid} -> {:ok, oid}
      {:error, _unborn} -> {:ok, nil}
    end
  end

  @doc "Resolve any revision to a commit id."
  @spec resolve(String.t(), String.t()) :: {:ok, oid()} | {:error, String.t()}
  def resolve(repo_root, rev) do
    git(repo_root, ["rev-parse", "--verify", "-q", IO.iodata_to_binary([rev, "^{commit}"])])
  end

  @doc "Tree id of a revision (`<rev>^{tree}`)."
  @spec tree_of(String.t(), String.t()) :: {:ok, oid()} | {:error, String.t()}
  def tree_of(repo_root, rev) do
    git(repo_root, ["rev-parse", "--verify", "-q", IO.iodata_to_binary([rev, "^{tree}"])])
  end

  @doc """
  Tree id of the merge result of `base_ref` and `HEAD`
  (`git merge-tree --write-tree`). Conflicts are an error: a conflicted merge
  has no single tree to validate.
  """
  @spec merge_tree(String.t(), String.t()) :: {:ok, oid()} | {:error, String.t()}
  def merge_tree(repo_root, base_ref) do
    args = ["merge-tree", "--write-tree", base_ref, "HEAD"]

    # stderr stays merged into stdout (a bad ref exits 1 with its only
    # detail on stderr — dropping it would silently lose that message on
    # the conflict/error branches below). What changed is the success path:
    # it no longer trusts "the first line" blindly. `--write-tree` prints
    # exactly one line (the OID) on a clean success; anything else — a
    # warning ahead of it, a format change in a future git version — now
    # fails the OID-shape check below and surfaces as an explicit error
    # instead of a corrupted tree identity silently propagating into a
    # fingerprint.
    case System.cmd("git", args, cd: repo_root, env: GitEnv.scrubbed(), stderr_to_stdout: true) do
      {out, 0} ->
        candidate = out |> String.split("\n", trim: true) |> List.first("") |> String.trim()

        if oid?(candidate) do
          {:ok, candidate}
        else
          {:error,
           IO.iodata_to_binary([
             "git merge-tree --write-tree succeeded but printed no valid tree oid: ",
             String.slice(out, 0, 500)
           ])}
        end

      {out, 1} ->
        {:error,
         IO.iodata_to_binary([
           "merge of ",
           base_ref,
           " and HEAD has conflicts: ",
           String.slice(String.trim(out), 0, 500)
         ])}

      {out, code} ->
        {:error,
         IO.iodata_to_binary([
           "git merge-tree failed (",
           Integer.to_string(code),
           "): ",
           String.slice(String.trim(out), 0, 500)
         ])}
    end
  rescue
    e in ErlangError -> {:error, IO.iodata_to_binary(["git unavailable: ", Exception.message(e)])}
  end

  @doc """
  Tree id of `path` inside `tree`; `{:ok, nil}` when the path is absent from
  that tree (absence is an identity too — it must differ from any content).
  """
  @spec subtree(String.t(), oid(), String.t()) :: {:ok, oid() | nil} | {:error, String.t()}
  def subtree(repo_root, tree, path) do
    case git(repo_root, ["rev-parse", "--verify", "-q", IO.iodata_to_binary([tree, ":", path])]) do
      {:ok, oid} -> {:ok, oid}
      {:error, _absent} -> {:ok, nil}
    end
  end

  @doc """
  Blob ids of `paths` as recorded in `tree`: `%{path => oid}`; paths absent
  from the tree map to `nil`.
  """
  @spec blobs_in_tree(String.t(), oid(), [String.t()]) ::
          {:ok, %{optional(String.t()) => oid() | nil}} | {:error, String.t()}
  def blobs_in_tree(_repo_root, _tree, []), do: {:ok, %{}}

  def blobs_in_tree(repo_root, tree, paths) do
    with {:ok, out} <- git(repo_root, ["ls-tree", "-r", "-z", tree, "--" | paths]) do
      found =
        out
        |> String.split(<<0>>, trim: true)
        |> Enum.reduce(%{}, fn line, acc ->
          case String.split(line, "\t", parts: 2) do
            [meta, path] ->
              case String.split(meta, " ") do
                [_mode, _type, oid] -> Map.put(acc, path, oid)
                _other -> acc
              end

            _other ->
              acc
          end
        end)

      {:ok, Map.new(paths, &{&1, Map.get(found, &1)})}
    end
  end

  @doc """
  Blob ids of `paths` as they are in the working tree (`git hash-object`);
  missing files map to `nil`. Hashing reads content, never mtime.
  """
  @spec blobs_in_worktree(String.t(), [String.t()]) :: %{optional(String.t()) => oid() | nil}
  def blobs_in_worktree(repo_root, paths) do
    Map.new(paths, fn path ->
      full = Path.join(repo_root, path)

      oid =
        if File.regular?(full) do
          case git(repo_root, ["hash-object", "--", path]) do
            {:ok, oid} -> oid
            {:error, _} -> nil
          end
        else
          nil
        end

      {path, oid}
    end)
  end

  @doc """
  Tracked files with unstaged modifications or deletions (`git status
  --porcelain`, second column `M`/`D`/`T`). Untracked files are not included:
  they are not part of any tree identity (same decision as
  `Prismatic.Dev.Fingerprint.source_tree/1`).
  """
  @spec unstaged_tracked_changes(String.t()) :: {:ok, [String.t()]} | {:error, String.t()}
  def unstaged_tracked_changes(repo_root) do
    with {:ok, out} <-
           git(repo_root, ["status", "--porcelain", "--untracked-files=no", "-z", "--no-renames"]) do
      files =
        out
        |> String.split(<<0>>, trim: true)
        |> Enum.flat_map(fn
          <<_x, y, " ", path::binary>> when y in [?M, ?D, ?T] -> [path]
          _other -> []
        end)

      {:ok, Enum.sort(files)}
    end
  end

  @doc """
  sha256 of `git diff HEAD` (all tracked changes, staged or not), optionally
  limited to `paths`; `nil` when there is no difference.
  """
  @spec working_diff_hash(String.t(), [String.t()]) ::
          {:ok, String.t() | nil} | {:error, String.t()}
  def working_diff_hash(repo_root, paths \\ []) do
    args = ["diff", "HEAD", "--no-ext-diff", "--no-color", "--binary"]
    args = if paths == [], do: args, else: args ++ ["--" | paths]

    case git(repo_root, args) do
      {:ok, ""} -> {:ok, nil}
      {:ok, patch} -> {:ok, sha256(patch)}
      {:error, _} = error -> error
    end
  end

  @doc "Changed paths between two trees (`--diff-filter=ACMR`, NUL-safe, sorted)."
  @spec changed_between(String.t(), oid(), oid()) :: {:ok, [String.t()]} | {:error, String.t()}
  def changed_between(repo_root, from_tree, to_tree) do
    with {:ok, out} <-
           git(repo_root, ["diff", "--name-only", "--diff-filter=ACMR", "-z", from_tree, to_tree]) do
      {:ok, out |> String.split(<<0>>, trim: true) |> Enum.sort()}
    end
  end

  @doc "The all-zero sha git uses for a non-existent remote ref."
  @spec null_sha() :: oid()
  def null_sha, do: @null_sha

  @doc "sha256 hex of iodata."
  @spec sha256(iodata()) :: String.t()
  def sha256(data), do: :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)

  # ── internals ──────────────────────────────────────────────────────────────

  @oid_pattern ~r/^[a-f0-9]{40}$/

  defp oid?(value), do: is_binary(value) and Regex.match?(@oid_pattern, value)
end

defmodule Prismatic.Dev.Validation.NodeFingerprint do
  @moduledoc """
  The result-identity key of one validation node: a 64-hex sha256 over the
  node id, its `impl_version`, and a digest per declared `fingerprint_input`
  (vocabulary in `Prismatic.Dev.Validation.Node`).

  Inputs are resolved once per run into a `t:context/0` — git tree ids, blob
  ids, the build fingerprint — and every node key is then a pure function of
  that context, so `--plan --explain` can show which input moved without
  re-running git per node.

  Resolution rules by scope mode:

    * `:staged` — the exact tree is `git write-tree` of the index; changed
      files are keyed by their **index** blob ids; app subtrees come from the
      index tree.
    * `{:base, sha}` / `{:merge, sha}` — the exact tree is `HEAD^{tree}`
      combined with the sha256 of `git diff HEAD` when dirty (the same identity
      `Prismatic.Dev.Fingerprint.source_tree/1` uses); changed files are keyed
      by their working-tree blob ids; `:merge_tree` is
      `git merge-tree --write-tree <base> HEAD` in merge mode and absent
      otherwise.

  In every mode, unstaged modifications of tracked files are recorded in the
  context (`unstaged`) so `Prismatic.Dev.Validation.Reuse` can refuse HITs for
  nodes that read the working tree: a node whose `fingerprint_inputs` is
  narrower than `:source_tree`/`:repository` (e.g. `:changed_files` alone)
  digests only the files it already believes changed, so a dirty tracked file
  outside that set can leave the node's key matching a stale cached record.
  `:staged` mode diffs the index against the worktree; working modes diff
  `HEAD` against the worktree — same `Trees.unstaged_tracked_changes/1` check,
  read against the tree each mode actually keys against.

  `:affected_apps` digests `[app, subtree_id]` pairs for every affected app;
  an **empty** affected set digests the whole `apps/` subtree instead, so a
  docs-only change never collides with a state in which application code
  differs.

  Timestamps never enter a key: renaming a file changes its path (and thus the
  digest), editing it changes its blob id, touching its mtime changes nothing.
  """

  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.Validation.{Node, Scope, Trees}

  @enforce_keys [:mode, :fingerprint]
  defstruct mode: nil,
            tree: nil,
            dirty_hash: nil,
            head_sha: nil,
            base_sha: nil,
            merge_tree: nil,
            changed_blobs: %{},
            app_trees: %{},
            unstaged: [],
            fingerprint: nil

  @typedoc "Resolved per-run inputs shared by every node key."
  @type context :: %__MODULE__{
          mode: Scope.mode(),
          tree: String.t() | nil,
          dirty_hash: String.t() | nil,
          head_sha: String.t() | nil,
          base_sha: String.t() | nil,
          merge_tree: String.t() | nil,
          changed_blobs: %{optional(String.t()) => String.t() | nil},
          app_trees: %{optional(String.t()) => String.t() | nil},
          unstaged: [String.t()],
          fingerprint: Fingerprint.t()
        }

  @typedoc "Per-input digests of one node, plus named detail for explanations."
  @type components :: %{
          required(:inputs) => %{optional(Node.fingerprint_input()) => String.t()},
          required(:files) => %{optional(String.t()) => String.t() | nil},
          required(:apps) => %{optional(String.t()) => String.t() | nil}
        }

  @doc """
  Resolve the shared context for `scope` in `repo_root` using an already
  computed build fingerprint `fp`.
  """
  @spec context(Scope.t(), Fingerprint.t(), String.t()) ::
          {:ok, context()} | {:error, String.t()}
  def context(%Scope{} = scope, %Fingerprint{} = fp, repo_root) do
    with {:ok, head_sha} <- Trees.head_sha(repo_root),
         {:ok, head_tree} <- Trees.head_tree(repo_root),
         {:ok, tree, dirty_hash, unstaged} <- exact_tree(scope.mode, repo_root, head_tree),
         {:ok, base_sha} <- base_sha(scope.mode, repo_root),
         {:ok, merge_tree} <- merge_tree(scope.mode, repo_root),
         {:ok, changed_blobs} <- changed_blobs(scope, repo_root, tree),
         {:ok, app_trees} <- app_trees(scope, repo_root, tree) do
      {:ok,
       %__MODULE__{
         mode: scope.mode,
         tree: tree,
         dirty_hash: dirty_hash,
         head_sha: head_sha,
         base_sha: base_sha,
         merge_tree: merge_tree,
         changed_blobs: changed_blobs,
         app_trees: app_trees,
         unstaged: unstaged,
         fingerprint: fp
       }}
    end
  end

  @doc """
  The node's key for `scope` in `repo_root` (convenience over `context/3` +
  `compute/2`; resolves git state for this single call).
  """
  @spec compute(Node.t(), Scope.t(), Fingerprint.t(), String.t()) ::
          {:ok, String.t()} | {:error, String.t()}
  def compute(%Node{} = node, %Scope{} = scope, %Fingerprint{} = fp, repo_root) do
    with {:ok, ctx} <- context(scope, fp, repo_root) do
      {:ok, compute(node, ctx)}
    end
  end

  @doc """
  The node's 64-hex key from a resolved context. Pure.

  ## Examples

      iex> alias Prismatic.Dev.Validation.{Node, NodeFingerprint}
      iex> fp = Prismatic.Dev.Fingerprint.from_components(%{mix_env: :dev})
      iex> ctx = %NodeFingerprint{mode: :none, fingerprint: fp, tree: "t1"}
      iex> node = %Node{id: :n, description: "d", profile: :fast,
      ...>   command: {:mix, ["help"]}, class: :blocking, fingerprint_inputs: [:source_tree]}
      iex> key = NodeFingerprint.compute(node, ctx)
      iex> String.length(key) == 64 and key == NodeFingerprint.compute(node, ctx)
      true
      iex> key != NodeFingerprint.compute(node, %{ctx | tree: "t2"})
      true
  """
  @spec compute(Node.t(), context()) :: String.t()
  def compute(%Node{} = node, %__MODULE__{} = ctx) do
    %{inputs: inputs} = components(node, ctx)

    %{
      algorithm: 1,
      node: node.id,
      impl_version: node.impl_version,
      inputs: inputs
    }
    |> Fingerprint.canonical()
    |> Trees.sha256()
  end

  @doc """
  Per-input digests for `node` plus the named detail (`files`, `apps`) that
  lets a miss explanation name the exact path or app that moved.
  """
  @spec components(Node.t(), context()) :: components()
  def components(%Node{} = node, %__MODULE__{} = ctx) do
    inputs = Map.new(node.fingerprint_inputs, &{&1, digest(&1, ctx)})

    %{
      inputs: inputs,
      files: if(:changed_files in node.fingerprint_inputs, do: ctx.changed_blobs, else: %{}),
      apps: if(:affected_apps in node.fingerprint_inputs, do: ctx.app_trees, else: %{})
    }
  end

  @doc """
  True when `node` reads the working tree while the key describes the index —
  i.e. it declares a tree-shaped input and the context is `:staged`.
  """
  @spec reads_working_tree?(Node.t()) :: boolean()
  def reads_working_tree?(%Node{fingerprint_inputs: inputs}) do
    Enum.any?(inputs, &(&1 in [:source_tree, :repository, :affected_apps, :changed_files]))
  end

  # ── digests ────────────────────────────────────────────────────────────────

  defp digest(:toolchain, ctx), do: component_digest(ctx, :toolchain)
  defp digest(:dependencies, ctx), do: component_digest(ctx, :dependencies)
  defp digest(:compile_config, ctx), do: component_digest(ctx, :compile_config)
  defp digest(:project, ctx), do: component_digest(ctx, :project)
  defp digest(:source_tree, ctx), do: hash_term({ctx.tree, ctx.dirty_hash})
  defp digest(:repository, ctx), do: hash_term({ctx.tree, ctx.dirty_hash})
  defp digest(:merge_tree, ctx), do: hash_term(ctx.merge_tree)
  defp digest(:base_sha, ctx), do: hash_term(ctx.base_sha)
  defp digest(:changed_files, ctx), do: hash_term(Enum.sort(ctx.changed_blobs))
  defp digest(:affected_apps, ctx), do: hash_term(Enum.sort(ctx.app_trees))

  defp component_digest(%__MODULE__{fingerprint: fp}, name) do
    hash_term(Map.get(fp.components, name))
  end

  defp hash_term(term), do: term |> Fingerprint.canonical() |> Trees.sha256()

  # ── context resolution ─────────────────────────────────────────────────────

  defp exact_tree(:staged, repo_root, _head_tree) do
    with {:ok, tree} <- Trees.index_tree(repo_root),
         {:ok, unstaged} <- Trees.unstaged_tracked_changes(repo_root) do
      {:ok, tree, nil, unstaged}
    end
  end

  defp exact_tree(_working_mode, repo_root, head_tree) do
    with {:ok, dirty} <- Trees.working_diff_hash(repo_root),
         {:ok, unstaged} <- Trees.unstaged_tracked_changes(repo_root) do
      {:ok, head_tree, dirty, unstaged}
    end
  end

  defp base_sha({:base, rev}, repo_root), do: Trees.resolve(repo_root, rev)
  defp base_sha({:merge, rev}, repo_root), do: Trees.resolve(repo_root, rev)
  defp base_sha(_mode, _repo_root), do: {:ok, nil}

  defp merge_tree({:merge, rev}, repo_root), do: Trees.merge_tree(repo_root, rev)
  defp merge_tree(_mode, _repo_root), do: {:ok, nil}

  defp changed_blobs(%Scope{mode: :staged, changed_files: files}, repo_root, tree)
       when is_binary(tree) do
    Trees.blobs_in_tree(repo_root, tree, files)
  end

  defp changed_blobs(%Scope{changed_files: files}, repo_root, _tree) do
    {:ok, Trees.blobs_in_worktree(repo_root, files)}
  end

  defp app_trees(%Scope{mode: mode, affected_apps: []}, repo_root, tree) do
    with {:ok, oid} <- subtree_identity(repo_root, tree, "apps", mode) do
      {:ok, %{"*" => oid}}
    end
  end

  defp app_trees(%Scope{mode: mode, affected_apps: apps}, repo_root, tree) do
    Enum.reduce_while(apps, {:ok, %{}}, fn app, {:ok, acc} ->
      path = Path.join("apps", app)

      case subtree_identity(repo_root, tree, path, mode) do
        {:ok, oid} -> {:cont, {:ok, Map.put(acc, app, oid)}}
        {:error, _} = error -> {:halt, error}
      end
    end)
  end

  # Subtree identity: the tree id under `tree`. In working modes the diff of
  # that path against HEAD is folded in so an uncommitted edit inside an app
  # is visible; in staged mode the index tree already carries staged edits.
  # Unstaged edits on tracked files (either mode) are handled separately by
  # the HIT-refusal rule via `ctx.unstaged`, not by this digest.
  #
  # `working_diff_hash/2` is `git diff HEAD`, which — like every identity in
  # this module — never sees untracked files (same deliberate boundary
  # `Trees.unstaged_tracked_changes/1` documents for the refusal rule): a
  # new, never-added file under an affected app does not move this digest.
  # That is out of scope for reuse identity by design, not a gap — a file
  # git does not know about is not part of any tree this cache keys nodes
  # against, staged or working.
  defp subtree_identity(_repo_root, nil, _path, _mode), do: {:ok, nil}

  defp subtree_identity(repo_root, tree, path, :staged), do: Trees.subtree(repo_root, tree, path)

  defp subtree_identity(repo_root, tree, path, _working_mode) do
    with {:ok, oid} <- Trees.subtree(repo_root, tree, path),
         {:ok, diff} <- Trees.working_diff_hash(repo_root, [path]) do
      {:ok, hash_term({oid, diff})}
    end
  end
end

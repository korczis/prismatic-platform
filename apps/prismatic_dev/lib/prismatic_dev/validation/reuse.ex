defmodule Prismatic.Dev.Validation.Reuse do
  @moduledoc """
  Validation-result reuse: the decision procedure that lets `git commit` and
  `git push` skip nodes whose inputs are unchanged since a recent run
  (EPIC 7 §30–§33).

  For every *selected* node of a plan the procedure yields exactly one of

    * `{:hit, record, reason}` — a `:pass` record exists under the node's
      current key (`Prismatic.Dev.Validation.NodeFingerprint`), its producer
      trust level satisfies the level the execution context requires, and no
      refusal rule applies; the executor marks the node `:reused` and does
      not run it;
    * `{:cached_failure, record, reason}` — a `:fail` record exists under the
      current key; it never satisfies anything, the node runs, and the reason
      carries the reproduction command;
    * `{:run, reason}` — no usable record; the reason names what moved
      (`input file changed: apps/x/lib/y.ex`, `toolchain changed`, …) or why
      lookups were not attempted.

  ## Trust required per execution context

  | `--context`  | required level      | level recorded after a node PASS |
  |--------------|---------------------|----------------------------------|
  | `developer`  | `LOCAL_UNVERIFIED`  | `LOCAL_VALIDATED`                |
  | `precommit`  | `LOCAL_VALIDATED`   | `LOCAL_VALIDATED`                |
  | `prepush`    | `LOCAL_VALIDATED`   | `LOCAL_VALIDATED`                |
  | `merge`      | `LOCAL_VALIDATED`¹  | `LOCAL_VALIDATED`                |
  | `local-ci`   | `LOCAL_VALIDATED`   | `LOCAL_VALIDATED`                |
  | `ci`, `gitlab-ci` | `CI_VALIDATED` | `CI_VALIDATED`                  |
  | `release`    | `RELEASE_VALIDATED` | `RELEASE_VALIDATED`              |

  ¹ computed on the **merge tree** (`git merge-tree --write-tree <base> HEAD`)
  for `:merge_tree`-keyed nodes, never on the branch tree.

  A node that passes *is* validated, whatever the context: developer runs
  record `LOCAL_VALIDATED`. `LOCAL_UNVERIFIED` is reserved for plans and dry
  runs, which never write records. Unknown contexts disable lookups (fail
  closed) rather than guessing a level.

  ## Refusal rules (a record exists but is not served)

    * the node's class is `:git_policy` — it validates the commit event, not a
      tree (`Prismatic.Dev.Validation.Node.reusable?/1`);
    * `--no-reuse` was given;
    * tracked files carry **unstaged** modifications (relative to whatever
      tree the active scope mode keys against — the index in `:staged` mode,
      `HEAD` in working modes) while the node reads the working tree — the
      record describes a tree state the node's own key does not fully pin
      down, the node would grade something else (`hit refusal`, design §6);
    * the record's level is below the required level;
    * the record is a failure (diagnostic only, never authority).

  No time-based expiry: identity only (design §6, E47).
  """

  require Logger

  alias Prismatic.Dev.Cache.{ResultCache, Trust}
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.Validation.{Graph, Node, NodeFingerprint, Scope, Trees}

  @contexts %{
    "developer" => {"LOCAL_UNVERIFIED", "LOCAL_VALIDATED"},
    "precommit" => {"LOCAL_VALIDATED", "LOCAL_VALIDATED"},
    "prepush" => {"LOCAL_VALIDATED", "LOCAL_VALIDATED"},
    "merge" => {"LOCAL_VALIDATED", "LOCAL_VALIDATED"},
    "local-ci" => {"LOCAL_VALIDATED", "LOCAL_VALIDATED"},
    "ci" => {"CI_VALIDATED", "CI_VALIDATED"},
    "gitlab-ci" => {"CI_VALIDATED", "CI_VALIDATED"},
    "release" => {"RELEASE_VALIDATED", "RELEASE_VALIDATED"}
  }

  @enforce_keys [:context, :profile, :ctx]
  defstruct context: nil,
            profile: nil,
            ctx: nil,
            enabled?: true,
            required_level: nil,
            producer_level: nil,
            keys: %{},
            decisions: %{}

  @typedoc "Decision for one selected node."
  @type decision ::
          {:hit, ResultCache.t(), String.t()}
          | {:cached_failure, ResultCache.t(), String.t()}
          | {:run, String.t()}

  @typedoc "Resolved reuse state for one run."
  @type t :: %__MODULE__{
          context: String.t(),
          profile: Node.profile(),
          ctx: NodeFingerprint.context(),
          enabled?: boolean(),
          required_level: Trust.level() | nil,
          producer_level: Trust.level() | nil,
          keys: %{optional(atom()) => String.t()},
          decisions: %{optional(atom()) => decision()}
        }

  @doc "The context → `{required_level, producer_level}` table."
  @spec contexts() :: %{optional(String.t()) => {Trust.level(), Trust.level()}}
  def contexts, do: @contexts

  @doc """
  Trust level a context requires of a cached record, or `:unknown`.

  ## Examples

      iex> Prismatic.Dev.Validation.Reuse.required_level("precommit")
      "LOCAL_VALIDATED"
      iex> Prismatic.Dev.Validation.Reuse.required_level("ci")
      "CI_VALIDATED"
      iex> Prismatic.Dev.Validation.Reuse.required_level("bogus")
      :unknown
  """
  @spec required_level(String.t()) :: Trust.level() | :unknown
  def required_level(context) do
    case Map.fetch(@contexts, context) do
      {:ok, {required, _produces}} -> required
      :error -> :unknown
    end
  end

  @doc """
  Trust level recorded for a node that passes under `context`, or `:unknown`.

  ## Examples

      iex> Prismatic.Dev.Validation.Reuse.producer_level("developer")
      "LOCAL_VALIDATED"
      iex> Prismatic.Dev.Validation.Reuse.producer_level("release")
      "RELEASE_VALIDATED"
  """
  @spec producer_level(String.t()) :: Trust.level() | :unknown
  def producer_level(context) do
    case Map.fetch(@contexts, context) do
      {:ok, {_required, produces}} -> produces
      :error -> :unknown
    end
  end

  @doc """
  Tree id of the merge result of `base_ref` and `HEAD` (§32); delegates to
  `Prismatic.Dev.Validation.Trees.merge_tree/2`.
  """
  @spec merge_tree(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def merge_tree(repo_root, base_ref), do: Trees.merge_tree(repo_root, base_ref)

  @doc """
  Plan a profile and decide reuse for every selected node.

  Accepts every option of `Prismatic.Dev.Validation.plan/2` plus `:context`
  (default `"developer"`), `:reuse` (`false` disables lookups) and
  `:fingerprint` (a precomputed `Prismatic.Dev.Fingerprint.t/0`).
  """
  @spec plan(Node.profile(), keyword()) ::
          {:ok, [Graph.plan_entry()], Scope.t(), t()} | {:error, String.t()}
  def plan(profile, opts) do
    with {:ok, entries, scope} <- Prismatic.Dev.Validation.plan(profile, opts),
         {:ok, reuse} <- decide(entries, profile, scope, opts) do
      {:ok, entries, scope, reuse}
    end
  end

  @doc """
  Decide reuse for the selected nodes of an existing plan.
  """
  @spec decide([Graph.plan_entry()], Node.profile(), Scope.t(), keyword()) ::
          {:ok, t()} | {:error, String.t()}
  def decide(entries, profile, %Scope{} = scope, opts) do
    repo_root = Keyword.fetch!(opts, :repo_root)
    context = Keyword.get(opts, :context, "developer")
    # `:fingerprint` used to default to `Fingerprint.compute(repo_root, :dev)`
    # unconditionally — for "ci"/"release" contexts that bakes a :dev
    # toolchain/config fingerprint into every node key regardless of the
    # actual Mix env those contexts run under, so a CI run's cache key could
    # collide with (or refuse to match) a dev run's, neither validated under
    # the same env. `:mix_env` is now a distinct, explicit option so a
    # caller in a non-dev context passes its real env; `Mix.env/0` is the
    # honest fallback (this process's actual compile env) rather than a
    # hardcoded guess. Passing `:fingerprint` directly still bypasses both
    # and is the correct choice whenever the caller already computed one.
    mix_env = Keyword.get_lazy(opts, :mix_env, &Mix.env/0)
    fp = Keyword.get_lazy(opts, :fingerprint, fn -> Fingerprint.compute(repo_root, mix_env) end)

    with {:ok, ctx} <- NodeFingerprint.context(scope, fp, repo_root) do
      base = %__MODULE__{
        context: context,
        profile: profile,
        ctx: ctx,
        enabled?: Keyword.get(opts, :reuse, true) != false,
        required_level: level_or_nil(required_level(context)),
        producer_level: level_or_nil(producer_level(context))
      }

      selected = Graph.selected(entries)
      keys = Map.new(selected, &{&1.id, NodeFingerprint.compute(&1, ctx)})
      reuse = %{base | keys: keys}
      decisions = Map.new(selected, &{&1.id, decide_node(&1, reuse)})
      {:ok, %{reuse | decisions: decisions}}
    end
  end

  @doc "The decision for `node_id`, or `{:run, \"not planned\"}` when absent."
  @spec decision(t(), atom()) :: decision()
  def decision(%__MODULE__{decisions: decisions}, node_id) do
    Map.get(decisions, node_id, {:run, "not planned"})
  end

  @doc "Ids of nodes decided as HIT, in no particular order."
  @spec hit_ids(t()) :: [atom()]
  def hit_ids(%__MODULE__{decisions: decisions}) do
    for {id, {:hit, _record, _reason}} <- decisions, do: id
  end

  @doc """
  Persist the outcome of a node that actually ran. Only `:passed` and
  `:failed` outcomes are recorded (`:pass` / `:fail`); timeouts, advisory
  failures and skips are not identities of the inputs. Git-policy nodes and
  disabled reuse never write. Returns `:ok` in every case — recording is
  acceleration, never authority, so a write failure must not fail the run.
  """
  @spec record(t(), Node.t(), map()) :: :ok
  def record(%__MODULE__{enabled?: false}, _node, _result), do: :ok
  def record(%__MODULE__{producer_level: nil}, _node, _result), do: :ok

  def record(%__MODULE__{} = reuse, %Node{} = node, %{status: status})
      when status in [:passed, :failed] do
    if Node.reusable?(node) do
      components = NodeFingerprint.components(node, reuse.ctx)

      case ResultCache.put(%{
             node: Atom.to_string(node.id),
             node_impl_version: node.impl_version,
             input_fingerprint: Map.fetch!(reuse.keys, node.id),
             producer: %{context: reuse.context, validation_level: reuse.producer_level},
             source_tree: %{
               tree: reuse.ctx.tree || "",
               dirty?: reuse.ctx.dirty_hash != nil,
               dirty_hash: reuse.ctx.dirty_hash
             },
             scope: Map.keys(reuse.ctx.changed_blobs),
             result: if(status == :passed, do: :pass, else: :fail),
             inputs: %{
               inputs: components.inputs,
               files: components.files,
               apps: components.apps,
               profile: Atom.to_string(reuse.profile)
             }
           }) do
        {:ok, _path} ->
          :ok

        {:error, reason} ->
          # Recording is acceleration, never authority (moduledoc above) — a
          # write failure must not fail the run. But a *silent* failure here
          # is invisible: it looks identical to "nothing changed to record"
          # and, left unnoticed, quietly defeats reuse for every future run
          # of this node with no operator-visible signal. Logging is the
          # cheapest fix that preserves fail-open behavior.
          Logger.warning(
            "reuse record write failed for #{node.id} (#{reuse.context}): #{inspect(reason)}"
          )
      end
    end

    :ok
  end

  def record(%__MODULE__{}, _node, _result), do: :ok

  @doc """
  Reproduction command for a cached failure of `node_id` under `profile`.

  ## Examples

      iex> Prismatic.Dev.Validation.Reuse.reproduce_command(:fast, :format_check)
      "mix dev.validate fast --only format_check --no-reuse"
  """
  @spec reproduce_command(Node.profile(), atom()) :: String.t()
  def reproduce_command(profile, node_id) do
    IO.iodata_to_binary([
      "mix dev.validate ",
      Atom.to_string(profile),
      " --only ",
      Atom.to_string(node_id),
      " --no-reuse"
    ])
  end

  # ── decision ───────────────────────────────────────────────────────────────

  defp decide_node(%Node{} = node, %__MODULE__{} = reuse) do
    cond do
      not Node.reusable?(node) ->
        {:run, "git-policy node validates the commit event, never reused"}

      not reuse.enabled? ->
        {:run, "reuse disabled (--no-reuse)"}

      reuse.required_level == nil ->
        {:run,
         IO.iodata_to_binary(["unknown context ", inspect(reuse.context), ": lookups disabled"])}

      true ->
        lookup(node, reuse)
    end
  end

  defp lookup(%Node{} = node, %__MODULE__{} = reuse) do
    key = Map.fetch!(reuse.keys, node.id)
    id = Atom.to_string(node.id)

    case ResultCache.get(id, node.impl_version, key) do
      {:ok, record} ->
        serve_or_refuse(node, record, reuse)

      {:cached_failure, record} ->
        {:cached_failure, record,
         IO.iodata_to_binary([
           "CACHED FAILURE (",
           record.timestamp,
           ", ",
           record.producer.context,
           ") — reproduce: ",
           reproduce_command(reuse.profile, node.id)
         ])}

      :miss ->
        {:run, explain_miss(node, id, reuse)}

      {:corrupt, reason} ->
        {:run, IO.iodata_to_binary(["corrupt cache record ignored: ", inspect(reason)])}
    end
  end

  defp serve_or_refuse(%Node{} = node, %ResultCache{} = record, %__MODULE__{} = reuse) do
    unstaged_conflict? =
      reuse.ctx.unstaged != [] and NodeFingerprint.reads_working_tree?(node)

    cond do
      not ResultCache.satisfies?(record, reuse.required_level) ->
        {:run,
         IO.iodata_to_binary([
           "cached PASS at ",
           record.producer.validation_level,
           " is below required ",
           reuse.required_level,
           " for context ",
           reuse.context
         ])}

      unstaged_conflict? ->
        {:run,
         IO.iodata_to_binary([
           "hit refused: unstaged changes present in tracked files (",
           Enum.join(Enum.take(reuse.ctx.unstaged, 3), ", "),
           if(length(reuse.ctx.unstaged) > 3, do: ", …", else: ""),
           ") — node reads the working tree, record describes ",
           if(reuse.ctx.mode == :staged, do: "the index", else: "HEAD")
         ])}

      true ->
        {:hit, record,
         IO.iodata_to_binary([
           "cached PASS (",
           record.producer.validation_level,
           ", ",
           record.producer.context,
           ", ",
           record.timestamp,
           ")"
         ])}
    end
  end

  # ── miss explanation ───────────────────────────────────────────────────────

  defp explain_miss(%Node{} = node, id, %__MODULE__{} = reuse) do
    case ResultCache.latest(id) do
      :none ->
        "no prior result for this node"

      {:ok, %ResultCache{node_impl_version: previous}} when previous != node.impl_version ->
        IO.iodata_to_binary([
          "node implementation changed (impl_version ",
          previous,
          " → ",
          node.impl_version,
          ")"
        ])

      {:ok, %ResultCache{} = previous} ->
        node
        |> NodeFingerprint.components(reuse.ctx)
        |> changed_since(previous.inputs)
        |> case do
          [] -> "inputs differ from the last recorded result"
          reasons -> Enum.join(reasons, "; ")
        end
    end
  end

  defp changed_since(components, previous_inputs) do
    previous_digests = Map.get(previous_inputs, "inputs", %{})

    components.inputs
    |> Enum.sort()
    |> Enum.flat_map(fn {input, digest} ->
      if Map.get(previous_digests, Atom.to_string(input)) == digest do
        []
      else
        detail(input, components, previous_inputs)
      end
    end)
  end

  defp detail(:changed_files, components, previous_inputs) do
    case map_delta(components.files, Map.get(previous_inputs, "files", %{})) do
      [] -> ["changed-file set differs"]
      paths -> Enum.map(paths, &IO.iodata_to_binary(["input file changed: ", &1]))
    end
  end

  defp detail(:affected_apps, components, previous_inputs) do
    case map_delta(components.apps, Map.get(previous_inputs, "apps", %{})) do
      [] -> ["affected-app set differs"]
      apps -> Enum.map(apps, &IO.iodata_to_binary(["affected app changed: ", &1]))
    end
  end

  defp detail(input, _components, _previous_inputs) do
    [IO.iodata_to_binary([input |> Atom.to_string() |> String.replace("_", " "), " changed"])]
  end

  # Keys whose value differs between the two maps (added, removed or changed).
  defp map_delta(current, previous) do
    current = Map.new(current, fn {k, v} -> {to_string(k), v} end)
    previous = Map.new(previous, fn {k, v} -> {to_string(k), v} end)

    (Map.keys(current) ++ Map.keys(previous))
    |> Enum.uniq()
    |> Enum.sort()
    |> Enum.filter(fn key -> Map.get(current, key) != Map.get(previous, key) end)
  end

  defp level_or_nil(:unknown), do: nil
  defp level_or_nil(level), do: level
end

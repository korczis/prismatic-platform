defmodule Prismatic.Dev.Validation.Node do
  @moduledoc """
  One node of the canonical validation graph.

  A node is the smallest independently executable validation unit. Every node
  carries enough metadata for four consumers:

    * the planner (`Prismatic.Dev.Validation.Graph`) — `profile`, `requires`,
      `applicability`;
    * the executor (`Prismatic.Dev.Validation.Executor`) — `command`, `env`,
      `class`, `timeout_ms`;
    * the evidence layer — `id`, `impl_version`, `fingerprint_inputs` (explicit
      result identity so a later content-addressed cache can reuse node results
      without redesign);
    * the migration ledger — `absorbed_from` records which legacy surface each
      node's semantics came from (see
      `docs/development/tooling-consolidation/canonicalization-matrix.json`).

  Blocking vs advisory follows the platform's existing gate taxonomy: a
  `:blocking` node failure fails the run; an `:advisory` node failure is
  recorded in evidence but does not change the exit status.
  """

  @enforce_keys [:id, :description, :profile, :command, :class]
  defstruct id: nil,
            description: nil,
            profile: nil,
            requires: [],
            applicability: :always,
            command: nil,
            env: %{},
            class: :blocking,
            supersedes: [],
            fingerprint_inputs: [:changed_files, :toolchain],
            absorbed_from: [],
            timeout_ms: 1_800_000,
            impl_version: "1"

  @typedoc "Minimal profile that includes this node (profiles are cumulative)."
  @type profile :: :fast | :standard | :merge | :full

  @typedoc """
  Failure semantics of the node.

    * `:blocking` — a failure fails the run
    * `:advisory` — a failure is recorded but does not change exit status
    * `:git_policy` — validates the commit/push event itself (message format,
      trailers, branch policy), not a source tree; implies `:blocking` failure
      semantics but is never a candidate for result reuse
      (`Prismatic.Dev.Validation.Reuse`) since the same tree can be committed
      under a different, non-reusable event
  """
  @type class :: :blocking | :advisory | :git_policy

  @typedoc """
  How the node is executed.

    * `{:mix, args}` — `mix` at the repository root
    * `{:shell, [executable | args]}` — arbitrary executable at the repository root
    * `{:fun, module, function}` — in-process function `module.function(scope)`
      returning `:ok | {:error, String.t()}`
  """
  @type command :: {:mix, [String.t()]} | {:shell, [String.t()]} | {:fun, module(), atom()}

  @typedoc """
  When the node applies.

    * `:always` — applies to every run of a profile that includes it
    * `{:changed_paths, regex}` — applies only when a changed file matches
    * `:affected_apps` — applies only when the scope resolves ≥ 1 affected app
    * `{:env_absent, var}` — applies only when the environment variable is unset
      (used for re-entrancy guards such as merge-result recursion)
  """
  @type applicability ::
          :always
          | {:changed_paths, Regex.t()}
          | :affected_apps
          | {:env_absent, String.t()}

  @type t :: %__MODULE__{
          id: atom(),
          description: String.t(),
          profile: profile(),
          requires: [atom()],
          applicability: applicability(),
          command: command(),
          env: %{optional(String.t()) => String.t()},
          class: class(),
          supersedes: [atom()],
          fingerprint_inputs: [atom()],
          absorbed_from: [String.t()],
          timeout_ms: pos_integer(),
          impl_version: String.t()
        }

  @profile_rank %{fast: 1, standard: 2, merge: 3, full: 4}

  @doc """
  Numeric rank of a profile; profiles are strictly cumulative
  (`fast ⊂ standard ⊂ merge ⊂ full`).

  ## Examples

      iex> Prismatic.Dev.Validation.Node.profile_rank(:fast)
      1

      iex> Prismatic.Dev.Validation.Node.profile_rank(:full)
      4
  """
  @spec profile_rank(profile()) :: 1..4
  def profile_rank(profile), do: Map.fetch!(@profile_rank, profile)

  @doc """
  All known profiles, in cumulative order.

  ## Examples

      iex> Prismatic.Dev.Validation.Node.profiles()
      [:fast, :standard, :merge, :full]
  """
  @spec profiles() :: [profile()]
  def profiles, do: [:fast, :standard, :merge, :full]

  @doc """
  True when a node belongs to the given (cumulative) profile.

  ## Examples

      iex> node = %Prismatic.Dev.Validation.Node{
      ...>   id: :x, description: "d", profile: :standard,
      ...>   command: {:mix, ["help"]}, class: :blocking
      ...> }
      iex> Prismatic.Dev.Validation.Node.in_profile?(node, :fast)
      false
      iex> Prismatic.Dev.Validation.Node.in_profile?(node, :merge)
      true
  """
  @spec in_profile?(t(), profile()) :: boolean()
  def in_profile?(%__MODULE__{profile: node_profile}, requested) do
    profile_rank(node_profile) <= profile_rank(requested)
  end

  @doc """
  Whether a node's result may be served from `Prismatic.Dev.Validation.Reuse`
  (EPIC 7 §30–§33): every class except `:git_policy`, which validates the
  commit/push event rather than a tree identity and must run on every event.

  ## Examples

      iex> alias Prismatic.Dev.Validation.Node
      iex> Node.reusable?(%Node{id: :x, description: "d", profile: :fast,
      ...>   command: {:mix, ["help"]}, class: :blocking})
      true
      iex> Node.reusable?(%Node{id: :x, description: "d", profile: :fast,
      ...>   command: {:mix, ["help"]}, class: :git_policy})
      false
  """
  @spec reusable?(t()) :: boolean()
  def reusable?(%__MODULE__{class: :git_policy}), do: false
  def reusable?(%__MODULE__{}), do: true
end

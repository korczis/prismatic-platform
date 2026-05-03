defmodule Prismatic.DecisionPipeline.Verdicts do
  @moduledoc """
  Canonical registry of verdict atoms produced by the decision pipeline.

  Adapters use custom `verdict_fn` callbacks that return atoms from this
  registry. Downstream consumers (LiveViews, dashboards, audit logs)
  read the atoms to render labels, route alerts, and gate workflows.

  Registering verdicts here ensures:

    1. **Discoverability** — `all/0` is a single source of truth for the
       UI/audit/dashboard team to enumerate.
    2. **String stability** — `to_string/1` is the canonical atom →
       string converter; if a new verdict is added it MUST be added here
       FIRST so consumers don't see surprise atoms.
    3. **Severity ordering** — `severity/1` ranks verdicts on a 0-100
       scale; this is what dashboards use to color-code rows.

  ## Verdict catalog

  | Verdict                     | Meaning                                                    | Severity |
  |-----------------------------|------------------------------------------------------------|----------|
  | `:proceed`                  | Confidence high enough to proceed without conditions       | 0        |
  | `:proceed_with_conditions`  | Proceed but with monitoring/conditions                     | 25       |
  | `:caution`                  | Concerns raised; manual review recommended                 | 50       |
  | `:escalate`                 | Near a decision boundary (Bifurcation); human review       | 65       |
  | `:halt`                     | Confidence too low; do not proceed                         | 90       |
  | `:halt_due_to_error`        | Pipeline halted due to a stage error                       | 95       |
  | `:insufficient_input`      | No hypothesis to score; supply more inputs                 | 100      |

  ## Adding a verdict

  When introducing a new verdict from a custom `verdict_fn`:

    1. Add the atom to `@all`.
    2. Add a `to_string/1` clause for it.
    3. Add a `severity/1` clause for it.
    4. Update the table in this moduledoc.
    5. Add a `severity_test` and `to_string_test` covering the new atom.
    6. Inform the dashboard team — surprise atoms render as raw inspect
       output until they're handled in the UI.
  """

  @typedoc "All verdict atoms recognized by the canonical pipeline."
  @type t ::
          :proceed
          | :proceed_with_conditions
          | :caution
          | :escalate
          | :halt
          | :halt_due_to_error
          | :insufficient_input

  @all [
    :proceed,
    :proceed_with_conditions,
    :caution,
    :escalate,
    :halt,
    :halt_due_to_error,
    :insufficient_input
  ]

  @doc """
  Return the list of all known verdict atoms.

  ## Examples

      iex> Prismatic.DecisionPipeline.Verdicts.all()
      [:proceed, :proceed_with_conditions, :caution, :escalate, :halt,
       :halt_due_to_error, :insufficient_input]
  """
  @spec all() :: [t()]
  def all, do: @all

  @doc """
  True when the given atom is a registered verdict.

  ## Examples

      iex> Prismatic.DecisionPipeline.Verdicts.known?(:proceed)
      true

      iex> Prismatic.DecisionPipeline.Verdicts.known?(:make_it_so)
      false
  """
  @spec known?(any()) :: boolean()
  def known?(verdict) when verdict in @all, do: true
  def known?(_), do: false

  @doc """
  Convert a verdict atom to its canonical string form.

  Unknown atoms fall through to `Atom.to_string/1`. Non-atom input is
  rendered via `inspect/1` for debugging convenience.

  ## Examples

      iex> Prismatic.DecisionPipeline.Verdicts.to_string(:proceed)
      "proceed"

      iex> Prismatic.DecisionPipeline.Verdicts.to_string(:proceed_with_conditions)
      "proceed_with_conditions"

      iex> Prismatic.DecisionPipeline.Verdicts.to_string(:halt_due_to_error)
      "halt_due_to_error"

      iex> Prismatic.DecisionPipeline.Verdicts.to_string(:custom_unknown)
      "custom_unknown"

      iex> Prismatic.DecisionPipeline.Verdicts.to_string("already a string")
      "\\"already a string\\""
  """
  @spec to_string(any()) :: String.t()
  def to_string(:proceed), do: "proceed"
  def to_string(:proceed_with_conditions), do: "proceed_with_conditions"
  def to_string(:caution), do: "caution"
  def to_string(:escalate), do: "escalate"
  def to_string(:halt), do: "halt"
  def to_string(:halt_due_to_error), do: "halt_due_to_error"
  def to_string(:insufficient_input), do: "insufficient_input"
  def to_string(other) when is_atom(other), do: Atom.to_string(other)
  def to_string(other), do: inspect(other)

  @doc """
  Severity ranking on 0-100. Higher = more concerning.

  Used by dashboards/alerting to sort or color-code decisions.

  ## Examples

      iex> Prismatic.DecisionPipeline.Verdicts.severity(:proceed)
      0

      iex> Prismatic.DecisionPipeline.Verdicts.severity(:halt)
      90

      iex> Prismatic.DecisionPipeline.Verdicts.severity(:custom_unknown)
      50
  """
  @spec severity(any()) :: 0..100
  def severity(:proceed), do: 0
  def severity(:proceed_with_conditions), do: 25
  def severity(:caution), do: 50
  def severity(:escalate), do: 65
  def severity(:halt), do: 90
  def severity(:halt_due_to_error), do: 95
  def severity(:insufficient_input), do: 100
  def severity(_), do: 50
end

# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure value object
defmodule Prismatic.PrismaticUI.Provenance do
  @moduledoc """
  Provenance envelope describing where a widget payload came from.

  Prismatic's epistemic stance: every visible value must be traceable.
  This struct is the canonical answer to "where did this number come
  from, is it real, and how confident am I in it?".

  ## Fields

    * `:source_type`   — :runtime | :telemetry | :mcp | :agent | :graph |
      :quality | :simulation | :demo | :unknown
    * `:source_module` — Elixir module that produced the snapshot
    * `:source_label`  — short human-readable label ("BEAM runtime", "Telemetry pollers")
    * `:real_data?`    — true if data came from a live system, false for fallback
    * `:demo?`         — true for fallback / sample data; forces UI marker
    * `:confidence`    — 0.0..1.0
    * `:evidence_refs` — list of opaque references (e.g. GitLab issue, document id)
    * `:generated_at`  — DateTime when this payload was generated
    * `:warnings`      — list of human-readable caveats
  """

  @enforce_keys [:source_type, :source_label]
  defstruct [
    :source_type,
    :source_module,
    :source_label,
    :generated_at,
    real_data?: false,
    demo?: true,
    confidence: 0.0,
    evidence_refs: [],
    warnings: []
  ]

  @type source_type ::
          :runtime
          | :telemetry
          | :mcp
          | :agent
          | :graph
          | :quality
          | :simulation
          | :evidence
          | :demo
          | :unknown

  @type t :: %__MODULE__{
          source_type: source_type(),
          source_module: module() | nil,
          source_label: String.t(),
          real_data?: boolean(),
          demo?: boolean(),
          confidence: float(),
          evidence_refs: [any()],
          generated_at: DateTime.t() | nil,
          warnings: [String.t()]
        }

  @valid_source_types [
    :runtime,
    :telemetry,
    :mcp,
    :agent,
    :graph,
    :quality,
    :simulation,
    :evidence,
    :demo,
    :unknown
  ]

  @doc """
  Builds a provenance struct. Defaults bias toward "demo" — callers must
  explicitly set `real_data?: true` once a real source is wired.
  """
  @spec new(map() | keyword()) :: t()
  def new(attrs) when is_list(attrs), do: new(Map.new(attrs))

  def new(%{} = attrs) do
    real? = Map.get(attrs, :real_data?, false)
    demo? = Map.get(attrs, :demo?, not real?)

    # Invariant: real_data? and demo? form an exhaustive partition — every
    # Provenance is either real or demo, never both, never neither. The UI
    # only branches on demo?, so a contradictory state (both true) would
    # silently mislabel live data, and an ambiguous state (both false) has
    # no rendering semantics defined.
    cond do
      real? and demo? ->
        raise ArgumentError,
              "Provenance invariant violated: real_data?/demo? cannot both be true (source_label=#{inspect(Map.get(attrs, :source_label))})"

      not real? and not demo? ->
        raise ArgumentError,
              "Provenance invariant violated: real_data?/demo? cannot both be false (source_label=#{inspect(Map.get(attrs, :source_label))})"

      true ->
        :ok
    end

    %__MODULE__{
      source_type: Map.fetch!(attrs, :source_type),
      source_module: Map.get(attrs, :source_module),
      source_label: Map.fetch!(attrs, :source_label),
      real_data?: real?,
      demo?: demo?,
      confidence: Map.get(attrs, :confidence, 0.0),
      evidence_refs: Map.get(attrs, :evidence_refs, []),
      generated_at: Map.get(attrs, :generated_at, DateTime.utc_now()),
      warnings: Map.get(attrs, :warnings, [])
    }
    |> validate!()
  end

  @doc "Convenience constructor for a real (non-demo) provenance entry."
  @spec real(source_type(), String.t(), keyword()) :: t()
  def real(source_type, source_label, opts \\ []) do
    new(
      Keyword.merge(
        [
          source_type: source_type,
          source_label: source_label,
          real_data?: true,
          demo?: false,
          confidence: 0.9
        ],
        opts
      )
    )
  end

  @doc "Convenience constructor for a demo / fallback provenance entry."
  @spec demo(String.t(), keyword()) :: t()
  def demo(source_label, opts \\ []) do
    new(
      Keyword.merge(
        [
          source_type: :demo,
          source_label: source_label,
          real_data?: false,
          demo?: true,
          confidence: 0.0,
          warnings: ["Fallback demo data — adapter not wired or source unavailable."]
        ],
        opts
      )
    )
  end

  @doc "Returns a short uppercase label suitable for UI badges."
  @spec ui_label(t()) :: String.t()
  def ui_label(%__MODULE__{demo?: true}), do: "DEMO FALLBACK"
  def ui_label(%__MODULE__{source_type: :runtime}), do: "RUNTIME"
  def ui_label(%__MODULE__{source_type: :telemetry}), do: "TELEMETRY"
  def ui_label(%__MODULE__{source_type: :mcp}), do: "MCP"
  def ui_label(%__MODULE__{source_type: :agent}), do: "AGENT"
  def ui_label(%__MODULE__{source_type: :graph}), do: "GRAPH"
  def ui_label(%__MODULE__{source_type: :quality}), do: "QUALITY"
  def ui_label(%__MODULE__{source_type: :simulation}), do: "SIMULATION"
  def ui_label(%__MODULE__{source_type: :evidence}), do: "EVIDENCE"
  def ui_label(%__MODULE__{source_type: type}), do: type |> Atom.to_string() |> String.upcase()

  defp validate!(%__MODULE__{source_type: source_type, confidence: confidence} = prov) do
    cond do
      source_type not in @valid_source_types ->
        raise ArgumentError,
              "invalid source_type #{inspect(source_type)}; expected one of #{inspect(@valid_source_types)}"

      not (is_float(confidence) and confidence >= 0.0 and confidence <= 1.0) ->
        raise ArgumentError,
              "confidence must be a float in [0.0, 1.0], got #{inspect(confidence)}"

      true ->
        prov
    end
  end
end

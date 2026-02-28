defmodule PrismaticOsintCore.Hypothesis.Evidence do
  @moduledoc """
  Evidence struct representing data supporting or refuting a hypothesis.

  ## Philosophy

  Every tool output is a WEAK SIGNAL with trust ≈ 0.
  Evidence does NOT prove anything - it only adjusts epistemic state.

  ## DSL Format

  ```
  E{for=H-001,source=httpx,ts=2025-12-16T10:00:00Z}: http_ok(domain#example.com) !parsed
  ```

  ## Parse Status

  - `:raw` - Unprocessed tool output
  - `:parsed` - Successfully parsed and validated
  - `:failed` - Parsing failed, raw data preserved
  """

  alias PrismaticOsintCore.Hypothesis.Types

  @enforce_keys [:id, :hypothesis_id, :source, :raw_data]
  defstruct [
    :id,
    :hypothesis_id,
    :source,
    :raw_data,
    :parsed_data,
    :predicate,
    :created_at,
    parse_status: :raw,
    trust: 0.0,
    supports: nil,
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          id: Types.evidence_id(),
          hypothesis_id: Types.hypothesis_id(),
          source: String.t(),
          raw_data: binary(),
          parsed_data: map() | nil,
          predicate: String.t() | nil,
          created_at: DateTime.t() | nil,
          parse_status: Types.parse_status(),
          trust: Types.trust_level(),
          supports: boolean() | nil,
          metadata: map()
        }

  @doc """
  Create new evidence from tool output.

  ## Parameters

  - `hypothesis_id` - The hypothesis this evidence relates to
  - `source` - Tool name that produced this data (e.g., "httpx", "amass")
  - `raw_data` - Raw tool output

  ## Options

  - `:parsed_data` - Structured parsed data
  - `:predicate` - Evidence predicate (e.g., "http_ok(domain#example.com)")
  - `:supports` - true if evidence supports hypothesis, false if refutes
  - `:trust` - Initial trust level (default 0.0)
  - `:metadata` - Additional context
  """
  @spec new(Types.hypothesis_id(), String.t(), binary(), keyword()) :: t()
  def new(hypothesis_id, source, raw_data, opts \\ []) do
    now = DateTime.utc_now()

    parse_status =
      cond do
        Keyword.get(opts, :parsed_data) != nil -> :parsed
        Keyword.get(opts, :parse_failed, false) -> :failed
        true -> :raw
      end

    %__MODULE__{
      id: generate_id(hypothesis_id, source),
      hypothesis_id: hypothesis_id,
      source: source,
      raw_data: raw_data,
      parsed_data: Keyword.get(opts, :parsed_data),
      predicate: Keyword.get(opts, :predicate),
      created_at: now,
      parse_status: parse_status,
      trust: Keyword.get(opts, :trust, 0.0),
      supports: Keyword.get(opts, :supports),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Create evidence for tool unavailability.

  This is NOT a failure - it's valid negative evidence.
  """
  @spec tool_unavailable(Types.hypothesis_id(), String.t(), String.t(), String.t()) :: t()
  def tool_unavailable(hypothesis_id, tool_name, version, hint) do
    raw_data =
      Jason.encode!(%{
        type: "tool_unavailable",
        tool: tool_name,
        required_version: version,
        hint: hint,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    new(hypothesis_id, tool_name, raw_data,
      predicate: "tool_unavailable(#{tool_name})",
      parsed_data: %{
        type: :tool_unavailable,
        tool: tool_name,
        version: version,
        hint: hint
      },
      supports: nil,
      trust: 1.0,
      metadata: %{signal_type: :tool_unavailable}
    )
  end

  @doc """
  Mark evidence as parsed with structured data.
  """
  @spec mark_parsed(t(), map()) :: t()
  def mark_parsed(%__MODULE__{} = e, parsed_data) do
    %{e | parsed_data: parsed_data, parse_status: :parsed}
  end

  @doc """
  Mark evidence as failed to parse.
  """
  @spec mark_failed(t(), String.t()) :: t()
  def mark_failed(%__MODULE__{} = e, reason) do
    %{e | parse_status: :failed, metadata: Map.put(e.metadata, :parse_error, reason)}
  end

  @doc """
  Set whether evidence supports or refutes the hypothesis.
  """
  @spec set_support(t(), boolean()) :: t()
  def set_support(%__MODULE__{} = e, supports) when is_boolean(supports) do
    %{e | supports: supports}
  end

  @doc """
  Encode evidence to DSL format.
  """
  @spec to_dsl(t()) :: String.t()
  def to_dsl(%__MODULE__{} = e) do
    ts = if e.created_at, do: DateTime.to_iso8601(e.created_at), else: "unknown"
    status = if e.parse_status == :parsed, do: "!parsed", else: "!raw"
    predicate = e.predicate || "unknown"

    "E{for=#{e.hypothesis_id},source=#{e.source},ts=#{ts}}: #{predicate} #{status}"
  end

  # Private

  defp generate_id(hypothesis_id, source) do
    hash =
      :crypto.hash(:sha256, "#{hypothesis_id}:#{source}:#{System.system_time(:nanosecond)}")
      |> Base.encode16(case: :lower)
      |> String.slice(0, 12)

    "E-#{hash}"
  end
end

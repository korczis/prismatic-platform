defmodule Prismatic.Blackboard.Entry do
  @moduledoc """
  Domain struct for a Blackboard entry.

  Type-aware body validation: each entry type has a small schema for `body`
  validated by `validate_body/2`. Status transitions are guarded.
  """

  alias Prismatic.Blackboard.Schemas

  @enforce_keys [:id, :board_id, :type, :status, :body]
  defstruct [
    :id,
    :board_id,
    :type,
    :status,
    :body,
    :confidence,
    :provenance,
    :parent_entry_id,
    :idempotency_key,
    :resolved_at,
    :resolution,
    :inserted_at,
    :updated_at
  ]

  @type entry_type ::
          :claim
          | :evidence
          | :hypothesis
          | :task
          | :decision
          | :conflict
          | :signal
          | :observation
          | :artifact
          | :human_note

  @type entry_status :: :open | :resolved | :superseded | :rejected

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          board_id: Ecto.UUID.t(),
          type: entry_type(),
          status: entry_status(),
          body: map(),
          confidence: float() | nil,
          provenance: map(),
          parent_entry_id: Ecto.UUID.t() | nil,
          idempotency_key: String.t() | nil,
          resolved_at: DateTime.t() | nil,
          resolution: map() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type_atoms %{
    "claim" => :claim,
    "evidence" => :evidence,
    "hypothesis" => :hypothesis,
    "task" => :task,
    "decision" => :decision,
    "conflict" => :conflict,
    "signal" => :signal,
    "observation" => :observation,
    "artifact" => :artifact,
    "human_note" => :human_note
  }

  @type_strings %{
    claim: "claim",
    evidence: "evidence",
    hypothesis: "hypothesis",
    task: "task",
    decision: "decision",
    conflict: "conflict",
    signal: "signal",
    observation: "observation",
    artifact: "artifact",
    human_note: "human_note"
  }

  @status_atoms %{
    "open" => :open,
    "resolved" => :resolved,
    "superseded" => :superseded,
    "rejected" => :rejected
  }

  @status_strings %{
    open: "open",
    resolved: "resolved",
    superseded: "superseded",
    rejected: "rejected"
  }

  @spec from_schema(Schemas.Entry.t()) :: t()
  def from_schema(%Schemas.Entry{} = row) do
    %__MODULE__{
      id: row.id,
      board_id: row.board_id,
      type: Map.fetch!(@type_atoms, row.type),
      status: Map.fetch!(@status_atoms, row.status),
      body: row.body || %{},
      confidence: row.confidence,
      provenance: row.provenance || %{},
      parent_entry_id: row.parent_entry_id,
      idempotency_key: row.idempotency_key,
      resolved_at: row.resolved_at,
      resolution: row.resolution,
      inserted_at: row.inserted_at,
      updated_at: row.updated_at
    }
  end

  @spec type_to_string(entry_type()) :: String.t()
  def type_to_string(t), do: Map.fetch!(@type_strings, t)

  @spec status_to_string(entry_status()) :: String.t()
  def status_to_string(s), do: Map.fetch!(@status_strings, s)

  @spec parse_type(String.t() | atom()) :: {:ok, entry_type()} | {:error, :invalid_type}
  def parse_type(value) when is_atom(value) do
    if Map.has_key?(@type_strings, value), do: {:ok, value}, else: {:error, :invalid_type}
  end

  def parse_type(value) when is_binary(value) do
    case Map.get(@type_atoms, value) do
      nil -> {:error, :invalid_type}
      atom -> {:ok, atom}
    end
  end

  def parse_type(_), do: {:error, :invalid_type}

  @spec parse_status(String.t() | atom()) :: {:ok, entry_status()} | {:error, :invalid_status}
  def parse_status(value) when is_atom(value) do
    if Map.has_key?(@status_strings, value), do: {:ok, value}, else: {:error, :invalid_status}
  end

  def parse_status(value) when is_binary(value) do
    case Map.get(@status_atoms, value) do
      nil -> {:error, :invalid_status}
      atom -> {:ok, atom}
    end
  end

  def parse_status(_), do: {:error, :invalid_status}

  @doc """
  Validate body shape for a given entry type.

  Returns `:ok` or `{:error, [field_errors]}`. Body keys may be string or atom;
  conversion is handled internally without `String.to_atom/1`.
  """
  @spec validate_body(entry_type(), map()) :: :ok | {:error, [String.t()]}
  def validate_body(type, body) when is_atom(type) and is_map(body) do
    body_str = stringify_keys(body)

    case do_validate_body(type, body_str) do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  def validate_body(_type, _body), do: {:error, ["body must be a map"]}

  defp do_validate_body(:claim, body) do
    require_string(body, "statement", []) ++ require_string(body, "domain", [], optional?: true)
  end

  defp do_validate_body(:evidence, body) do
    errs = require_string(body, "summary", [])

    direction =
      case Map.get(body, "direction") do
        d when d in ["supports", "refutes", "neutral"] -> []
        nil -> ["evidence body.direction is required"]
        _ -> ["evidence body.direction must be supports|refutes|neutral"]
      end

    reliability =
      case Map.get(body, "reliability") do
        nil -> []
        f when is_float(f) and f >= 0.0 and f <= 1.0 -> []
        _ -> ["evidence body.reliability must be float in 0.0..1.0"]
      end

    errs ++ direction ++ reliability
  end

  defp do_validate_body(:hypothesis, body) do
    errs = require_string(body, "statement", [])

    prior =
      case Map.get(body, "prior") do
        nil -> []
        f when is_float(f) and f >= 0.0 and f <= 1.0 -> []
        _ -> ["hypothesis body.prior must be float in 0.0..1.0"]
      end

    errs ++ prior
  end

  defp do_validate_body(:task, body) do
    errs = require_string(body, "title", [])

    priority =
      case Map.get(body, "priority") do
        nil -> []
        p when p in ["low", "normal", "high", "urgent"] -> []
        _ -> ["task body.priority must be low|normal|high|urgent"]
      end

    errs ++ priority
  end

  defp do_validate_body(:decision, body) do
    errs = require_string(body, "verdict", [])
    rationale = require_string(body, "rationale", [], optional?: true)
    errs ++ rationale
  end

  defp do_validate_body(:conflict, body) do
    case Map.get(body, "between") do
      list when is_list(list) and length(list) >= 2 ->
        []

      _ ->
        ["conflict body.between must be a list of >= 2 entry IDs"]
    end ++ require_string(body, "reason", [])
  end

  defp do_validate_body(:signal, body) do
    errs = require_string(body, "kind", [])

    severity =
      case Map.get(body, "severity") do
        s when s in ["info", "warning", "alert"] -> []
        nil -> []
        _ -> ["signal body.severity must be info|warning|alert"]
      end

    errs ++ severity
  end

  defp do_validate_body(:observation, body) do
    require_string(body, "summary", [])
  end

  defp do_validate_body(:artifact, body) do
    errs = require_string(body, "ref", [])

    kind =
      case Map.get(body, "kind") do
        k when k in ["file", "url", "doc"] -> []
        nil -> ["artifact body.kind is required"]
        _ -> ["artifact body.kind must be file|url|doc"]
      end

    errs ++ kind
  end

  defp do_validate_body(:human_note, body) do
    require_string(body, "text", [])
  end

  defp require_string(body, field, errs, opts \\ []) do
    optional? = Keyword.get(opts, :optional?, false)

    case Map.get(body, field) do
      nil when optional? ->
        errs

      nil ->
        errs ++ ["body.#{field} is required"]

      v when is_binary(v) and byte_size(v) > 0 ->
        errs

      _ ->
        errs ++ ["body.#{field} must be a non-empty string"]
    end
  end

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end
end

defmodule PrismaticOsintCore.Hypothesis do
  @moduledoc """
  Core Hypothesis struct for the Weak Signal OSINT Engine.

  A Hypothesis represents an epistemic claim that must be tested against
  evidence. It is NOT a truth claim - it is a structured uncertainty.

  ## DSL Format

  ```
  H{id=H-001,type=existence,subject=domain#example.com}:
    resolves(domain#example.com)?
    "Is this domain alive now?"
    @tenant=t1,case=c42,ttl=7d
  ```

  ## Philosophy

  - Tool outputs are WEAK SIGNALS with trust ≈ 0
  - Contradictions are GOOD (they reveal uncertainty)
  - Death of a hypothesis is SUCCESS (falsification)
  - Trinity Gate NEVER approves - only: hold | drop | escalate
  """

  alias PrismaticOsintCore.Hypothesis.Types

  @enforce_keys [:id, :type, :subject, :tenant_id, :case_id]
  defstruct [
    :id,
    :type,
    :subject,
    :predicate,
    :description,
    :tenant_id,
    :case_id,
    :ttl_seconds,
    :created_at,
    :updated_at,
    :expires_at,
    state: :seeded,
    trust: 0.0,
    evidence_count: 0,
    conflict_count: 0,
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          id: Types.hypothesis_id(),
          type: Types.hypothesis_type(),
          subject: Types.subject(),
          predicate: String.t() | nil,
          description: String.t() | nil,
          tenant_id: Types.tenant_id(),
          case_id: Types.case_id(),
          ttl_seconds: pos_integer() | nil,
          created_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil,
          expires_at: DateTime.t() | nil,
          state: Types.epistemic_state(),
          trust: Types.trust_level(),
          evidence_count: non_neg_integer(),
          conflict_count: non_neg_integer(),
          metadata: map()
        }

  @doc """
  Create a new hypothesis.

  ## Parameters

  - `type` - One of: :existence, :identity, :relation, :control, :behavior, :risk
  - `subject` - Entity reference (e.g., "domain#example.com")
  - `opts` - Keyword list with required :tenant_id and :case_id

  ## Example

      iex> Hypothesis.new(:existence, "domain#example.com",
      ...>   tenant_id: "t1",
      ...>   case_id: "c42",
      ...>   predicate: "resolves(domain#example.com)?",
      ...>   description: "Is this domain alive now?",
      ...>   ttl_days: 7
      ...> )
  """
  @spec new(Types.hypothesis_type(), Types.subject(), keyword()) :: t()
  def new(type, subject, opts)
      when type in [:existence, :identity, :relation, :control, :behavior, :risk] do
    tenant_id = Keyword.fetch!(opts, :tenant_id)
    case_id = Keyword.fetch!(opts, :case_id)
    now = DateTime.utc_now()

    ttl_seconds = calculate_ttl(opts)
    expires_at = if ttl_seconds, do: DateTime.add(now, ttl_seconds, :second), else: nil

    %__MODULE__{
      id: generate_id(type, subject, case_id),
      type: type,
      subject: subject,
      predicate: Keyword.get(opts, :predicate),
      description: Keyword.get(opts, :description),
      tenant_id: tenant_id,
      case_id: case_id,
      ttl_seconds: ttl_seconds,
      created_at: now,
      updated_at: now,
      expires_at: expires_at,
      state: :seeded,
      trust: 0.0,
      evidence_count: 0,
      conflict_count: 0,
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Transition hypothesis to a new state.

  Returns `{:ok, updated_hypothesis}` or `{:error, reason}`.
  """
  @spec transition(t(), Types.epistemic_state()) :: {:ok, t()} | {:error, atom()}
  def transition(%__MODULE__{state: current} = hypothesis, new_state) do
    cond do
      Types.terminal?(current) ->
        {:error, :terminal_state}

      not Types.valid_transition?(current, new_state) ->
        {:error, :invalid_transition}

      true ->
        {:ok, %{hypothesis | state: new_state, updated_at: DateTime.utc_now()}}
    end
  end

  @doc """
  Check if hypothesis has expired based on TTL.
  """
  @spec expired?(t()) :: boolean()
  def expired?(%__MODULE__{expires_at: nil}), do: false

  def expired?(%__MODULE__{expires_at: expires_at}) do
    DateTime.compare(DateTime.utc_now(), expires_at) == :gt
  end

  @doc """
  Increment evidence count.
  """
  @spec add_evidence(t()) :: t()
  def add_evidence(%__MODULE__{} = h) do
    %{h | evidence_count: h.evidence_count + 1, updated_at: DateTime.utc_now()}
  end

  @doc """
  Increment conflict count.
  """
  @spec add_conflict(t()) :: t()
  def add_conflict(%__MODULE__{} = h) do
    %{h | conflict_count: h.conflict_count + 1, updated_at: DateTime.utc_now()}
  end

  @doc """
  Update trust level (clamped to 0.0-1.0).
  """
  @spec update_trust(t(), Types.trust_level()) :: t()
  def update_trust(%__MODULE__{} = h, trust) do
    clamped = max(0.0, min(1.0, trust))
    %{h | trust: clamped, updated_at: DateTime.utc_now()}
  end

  # Private functions

  defp generate_id(type, subject, case_id) do
    hash =
      :crypto.hash(:sha256, "#{type}:#{subject}:#{case_id}:#{System.system_time(:nanosecond)}")
      |> Base.encode16(case: :lower)
      |> String.slice(0, 12)

    "H-#{hash}"
  end

  defp calculate_ttl(opts) do
    cond do
      Keyword.has_key?(opts, :ttl_seconds) -> Keyword.get(opts, :ttl_seconds)
      Keyword.has_key?(opts, :ttl_days) -> Keyword.get(opts, :ttl_days) * 86_400
      Keyword.has_key?(opts, :ttl_hours) -> Keyword.get(opts, :ttl_hours) * 3_600
      true -> nil
    end
  end
end

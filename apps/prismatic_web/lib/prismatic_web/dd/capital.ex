defmodule PrismaticWeb.DD.Capital do
  @moduledoc """
  Domain model for Capital Due Diligence operations.

  This module defines the core data structures and functions for high-stakes
  M&A and capital transaction due diligence, with strict validation and
  deterministic output requirements.
  """

  defmodule EvidenceRef do
    @moduledoc """
    Evidence reference structure for tracing all data sources.
    """

    @type source_kind :: :public_seed | :dd_case | :manual

    @type t :: %__MODULE__{
            source_kind: source_kind(),
            source_id: String.t(),
            ref: String.t(),
            captured_at: DateTime.t()
          }

    @enforce_keys [:source_kind, :source_id, :ref, :captured_at]
    defstruct [:source_kind, :source_id, :ref, :captured_at]

    @doc "Creates a new evidence reference with validation"
    @spec new(source_kind(), String.t(), String.t()) :: {:ok, t()} | {:error, String.t()}
    def new(source_kind, source_id, ref) when is_atom(source_kind) and is_binary(source_id) and is_binary(ref) do
      case validate_source_kind(source_kind) do
        :ok ->
          {:ok,
           %__MODULE__{
             source_kind: source_kind,
             source_id: source_id,
             ref: ref,
             captured_at: DateTime.utc_now()
           }}

        {:error, reason} ->
          {:error, reason}
      end
    end

    def new(_source_kind, _source_id, _ref), do: {:error, "Invalid evidence reference parameters"}

    defp validate_source_kind(kind) when kind in [:public_seed, :dd_case, :manual], do: :ok
    defp validate_source_kind(_), do: {:error, "Invalid source_kind"}
  end

  defmodule VisibilityScope do
    @moduledoc """
    Visibility scope for data isolation between cases and public datasets.
    """

    @type t :: :public | {:case, String.t()} | :internal

    @doc "Validates a visibility scope"
    @spec validate(t()) :: :ok | {:error, String.t()}
    def validate(:public), do: :ok
    def validate({:case, case_id}) when is_binary(case_id), do: :ok
    def validate(:internal), do: :ok
    def validate(_), do: {:error, "Invalid visibility scope"}
  end

  defmodule CapitalIntake do
    @moduledoc """
    Structured intake form for capital due diligence cases.

    Enforces strict validation and evidence-based data collection
    for M&A and investment due diligence workflows.
    """

    import Ecto.Changeset

    @type deal_type :: :acquisition | :investment | :partnership | :other
    @type deal_size_range :: :under_1m | :range_1_10m | :range_10_50m | :over_50m
    @type urgency_level :: :low | :medium | :high | :critical
    @type jurisdiction :: String.t()

    @type t :: %__MODULE__{
            deal_type: deal_type(),
            deal_size_range: deal_size_range(),
            jurisdiction: jurisdiction(),
            target_entity: String.t(),
            key_people: [String.t()],
            risk_hypothesis: String.t(),
            urgency_level: urgency_level(),
            contact_email: String.t(),
            consent_checkbox: boolean(),
            evidence_ref: EvidenceRef.t() | nil
          }

    @enforce_keys [
      :deal_type,
      :deal_size_range,
      :jurisdiction,
      :target_entity,
      :key_people,
      :risk_hypothesis,
      :urgency_level,
      :contact_email,
      :consent_checkbox
    ]
    defstruct [
      :deal_type,
      :deal_size_range,
      :jurisdiction,
      :target_entity,
      :key_people,
      :risk_hypothesis,
      :urgency_level,
      :contact_email,
      :consent_checkbox,
      :evidence_ref
    ]

    @intake_types %{
      deal_type: :string,
      deal_size_range: :string,
      jurisdiction: :string,
      target_entity: :string,
      key_people: {:array, :string},
      risk_hypothesis: :string,
      urgency_level: :string,
      contact_email: :string,
      consent_checkbox: :boolean
    }

    @intake_defaults %{
      deal_type: nil,
      deal_size_range: nil,
      jurisdiction: nil,
      target_entity: nil,
      key_people: [],
      risk_hypothesis: nil,
      urgency_level: nil,
      contact_email: nil,
      consent_checkbox: false
    }

    @intake_fields Map.keys(@intake_types)

    @doc "Creates changeset for intake validation"
    def changeset(attrs) when is_map(attrs) do
      changeset(@intake_defaults, attrs)
    end

    def changeset(data, attrs) when is_map(data) and is_map(attrs) do
      {data, @intake_types}
      |> cast(normalize_attrs(attrs), @intake_fields)
      |> validate_required([
        :deal_type,
        :deal_size_range,
        :jurisdiction,
        :target_entity,
        :risk_hypothesis,
        :urgency_level,
        :contact_email,
        :consent_checkbox
      ])
      |> validate_inclusion(:deal_type, ~w(acquisition investment partnership other))
      |> validate_inclusion(:deal_size_range, ~w(under_1m range_1_10m range_10_50m over_50m))
      |> validate_inclusion(:urgency_level, ~w(low medium high critical))
      |> validate_format(:contact_email, ~r/^[^\s]+@[^\s]+\.[^\s]+$/, message: "Invalid email format")
      |> validate_length(:risk_hypothesis, min: 80, message: "Risk hypothesis must be at least 80 characters")
      |> validate_length(:jurisdiction, min: 2)
      |> validate_length(:target_entity, min: 2)
      |> validate_consent()
      |> validate_key_people()
    end

    defp normalize_attrs(attrs) do
      attrs
      |> Map.new(fn
        {k, v} when is_atom(k) and is_atom(v) and not is_boolean(v) ->
          {Atom.to_string(k), Atom.to_string(v)}

        {k, v} when is_atom(k) ->
          {Atom.to_string(k), v}

        {k, v} when is_atom(v) and not is_boolean(v) ->
          {k, Atom.to_string(v)}

        {k, v} ->
          {k, v}
      end)
      |> normalize_key_people()
    end

    defp normalize_key_people(%{"key_people" => people} = attrs) when is_binary(people) do
      parsed =
        people
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))

      Map.put(attrs, "key_people", parsed)
    end

    defp normalize_key_people(attrs), do: attrs

    defp validate_consent(changeset) do
      if get_field(changeset, :consent_checkbox) do
        changeset
      else
        add_error(changeset, :consent_checkbox, "Consent is required")
      end
    end

    defp validate_key_people(changeset) do
      case get_field(changeset, :key_people) do
        people when is_list(people) and length(people) > 0 ->
          if Enum.all?(people, &(is_binary(&1) and String.length(&1) >= 2)) do
            changeset
          else
            add_error(changeset, :key_people, "All key people names must be at least 2 characters")
          end

        _ ->
          add_error(changeset, :key_people, "At least one key person is required")
      end
    end
  end

  defmodule CapitalCase do
    @moduledoc """
    Capital due diligence case structure with state management.
    """

    @type status :: :new | :triage | :active | :closed

    @type t :: %__MODULE__{
            id: String.t(),
            intake: CapitalIntake.t(),
            status: status(),
            inserted_at: DateTime.t(),
            updated_at: DateTime.t(),
            executive_frame: CapitalFrame.t() | nil,
            override_applied: boolean(),
            visibility_scope: VisibilityScope.t()
          }

    @enforce_keys [:id, :intake, :status, :inserted_at, :updated_at, :visibility_scope]
    defstruct [
      :id,
      :intake,
      :status,
      :inserted_at,
      :updated_at,
      :executive_frame,
      :visibility_scope,
      override_applied: false
    ]

    @doc "Creates a new capital case from validated intake"
    @spec new(CapitalIntake.t(), VisibilityScope.t()) :: t()
    def new(%CapitalIntake{} = intake, visibility_scope) do
      now = DateTime.utc_now()

      %__MODULE__{
        id: generate_case_id(),
        intake: intake,
        status: :new,
        inserted_at: now,
        updated_at: now,
        visibility_scope: visibility_scope
      }
    end

    @doc "Updates case status with timestamp"
    @spec update_status(t(), status()) :: t()
    def update_status(%__MODULE__{} = case, new_status) when new_status in [:new, :triage, :active, :closed] do
      %{case | status: new_status, updated_at: DateTime.utc_now()}
    end

    defp generate_case_id do
      "cap_" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
    end
  end

  defmodule CapitalFrame do
    @moduledoc """
    Deterministic executive frame output for capital due diligence.

    This structure represents the final analytical output with strict
    deterministic generation rules and optional human override capability.
    """

    @type risk_level :: :A | :B | :C | :D | :F
    @type scenario_type :: :conservative | :realistic | :stress
    @type recommendation :: :proceed | :proceed_with_conditions | :halt

    @type scenario :: %{
            type: scenario_type(),
            title: String.t(),
            bullets: [String.t()],
            probability_hint: String.t() | nil
          }

    @type red_flag :: %{
            name: String.t(),
            severity: 1..5,
            evidence_refs: [String.t()]
          }

    @type t :: %__MODULE__{
            case_id: String.t(),
            generated_at: DateTime.t(),
            inputs_hash: String.t(),
            structural_fragility_score: 0..100,
            reputational_instability_score: 0..100,
            conflict_vector_map: map(),
            scenarios: [scenario()],
            red_flags: [red_flag()],
            recommendation: recommendation(),
            insufficiency: boolean(),
            insufficiency_reasons: [String.t()]
          }

    @enforce_keys [
      :case_id,
      :generated_at,
      :inputs_hash,
      :structural_fragility_score,
      :reputational_instability_score,
      :conflict_vector_map,
      :scenarios,
      :red_flags,
      :recommendation,
      :insufficiency,
      :insufficiency_reasons
    ]
    defstruct [
      :case_id,
      :generated_at,
      :inputs_hash,
      :structural_fragility_score,
      :reputational_instability_score,
      :conflict_vector_map,
      :scenarios,
      :red_flags,
      :recommendation,
      :insufficiency,
      :insufficiency_reasons
    ]

    @doc "Gets risk grade from numeric scores"
    @spec risk_grade(0..100) :: risk_level()
    def risk_grade(score) when score in 0..20, do: :A
    def risk_grade(score) when score in 21..40, do: :B
    def risk_grade(score) when score in 41..60, do: :C
    def risk_grade(score) when score in 61..80, do: :D
    def risk_grade(score) when score in 81..100, do: :F
  end

  defmodule CapitalOverride do
    @moduledoc """
    Human override layer for capital frames with audit trail.
    """

    import Ecto.Changeset

    @type change_entry :: %{
            field_path: String.t(),
            from: any(),
            to: any(),
            reason: String.t()
          }

    @type t :: %__MODULE__{
            case_id: String.t(),
            override_id: String.t(),
            created_at: DateTime.t(),
            created_by: String.t(),
            rationale: String.t(),
            changes: [change_entry()],
            signed: boolean(),
            signed_at: DateTime.t() | nil,
            signature_ref: String.t() | nil,
            resulting_recommendation: CapitalFrame.recommendation() | nil
          }

    @enforce_keys [:case_id, :override_id, :created_at, :created_by, :rationale, :changes]
    defstruct [
      :case_id,
      :override_id,
      :created_at,
      :created_by,
      :rationale,
      :changes,
      :signed_at,
      :signature_ref,
      :resulting_recommendation,
      signed: false
    ]

    @override_types %{
      case_id: :string,
      created_by: :string,
      rationale: :string,
      changes: {:array, :map},
      signed: :boolean,
      signed_at: :utc_datetime,
      signature_ref: :string,
      resulting_recommendation: :string
    }

    @override_defaults %{
      case_id: nil,
      created_by: nil,
      rationale: nil,
      changes: [],
      signed: false,
      signed_at: nil,
      signature_ref: nil,
      resulting_recommendation: nil
    }

    @override_fields Map.keys(@override_types)

    @doc "Creates changeset for override validation"
    def changeset(attrs) when is_map(attrs) do
      changeset(@override_defaults, attrs)
    end

    def changeset(data, attrs) when is_map(data) and is_map(attrs) do
      {data, @override_types}
      |> cast(normalize_attrs(attrs), @override_fields)
      |> validate_required([:case_id, :created_by, :rationale, :changes])
      |> validate_length(:rationale, min: 50, message: "Rationale must be at least 50 characters")
      |> validate_changes()
      |> validate_signature_requirements()
    end

    defp normalize_attrs(attrs) do
      Map.new(attrs, fn
        {k, v} when is_atom(v) and k != :signed -> {k, Atom.to_string(v)}
        {k, v} -> {k, v}
      end)
    end

    defp validate_changes(changeset) do
      case get_field(changeset, :changes) do
        changes when is_list(changes) and length(changes) > 0 -> changeset
        _ -> add_error(changeset, :changes, "At least one change is required")
      end
    end

    defp validate_signature_requirements(changeset) do
      if get_field(changeset, :signed) do
        changeset
        |> validate_required([:signed_at, :signature_ref])
        |> validate_required([:resulting_recommendation])
      else
        changeset
      end
    end

    @doc "Creates a new override with generated ID"
    @spec new(String.t(), String.t(), String.t(), [change_entry()]) :: t()
    def new(case_id, created_by, rationale, changes) do
      %__MODULE__{
        case_id: case_id,
        override_id: generate_override_id(),
        created_at: DateTime.utc_now(),
        created_by: created_by,
        rationale: rationale,
        changes: changes
      }
    end

    defp generate_override_id do
      "ovr_" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)
    end
  end

  defmodule CapitalEffectiveFrame do
    @moduledoc """
    Effective view that merges base frame with latest signed override.
    """

    @type t :: %__MODULE__{
            base_frame: CapitalFrame.t(),
            latest_signed_override: CapitalOverride.t() | nil,
            effective_view: map(),
            override_applied: boolean(),
            override_id: String.t() | nil
          }

    defstruct [:base_frame, :latest_signed_override, :effective_view, :override_id, override_applied: false]

    @doc "Resolves effective frame from base frame and overrides"
    @spec resolve(CapitalFrame.t(), [CapitalOverride.t()]) :: t()
    def resolve(%CapitalFrame{} = base_frame, overrides) when is_list(overrides) do
      latest_signed =
        overrides
        |> Enum.filter(& &1.signed)
        |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
        |> List.first()

      case latest_signed do
        nil ->
          %__MODULE__{
            base_frame: base_frame,
            latest_signed_override: nil,
            effective_view: frame_to_map(base_frame),
            override_applied: false,
            override_id: nil
          }

        override ->
          effective_view = apply_override_changes(base_frame, override)

          %__MODULE__{
            base_frame: base_frame,
            latest_signed_override: override,
            effective_view: effective_view,
            override_applied: true,
            override_id: override.override_id
          }
      end
    end

    defp frame_to_map(%CapitalFrame{} = frame) do
      Map.from_struct(frame)
    end

    defp apply_override_changes(%CapitalFrame{} = frame, %CapitalOverride{} = override) do
      base_map = frame_to_map(frame)

      Enum.reduce(override.changes, base_map, fn change, acc ->
        put_in(acc, parse_field_path(change.field_path), change.to)
      end)
    end

    defp parse_field_path(field_path) do
      field_path
      |> String.split(".")
      |> Enum.map(&String.to_existing_atom/1)
    rescue
      ArgumentError -> [:unknown_field]
    end
  end
end

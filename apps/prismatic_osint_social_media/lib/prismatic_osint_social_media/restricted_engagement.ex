defmodule PrismaticOsintSocialMedia.RestrictedEngagement do
  @moduledoc """
  Engagement manifest representing a compartmented research or investigative
  operation.

  `start_at` and `expires_at` are required `DateTime`s; there is no default
  30-day window. `capability_grants` is an allow-list — empty (the default)
  grants nothing, `"*"` must be listed explicitly — and `capability_denials`
  lists exclusions from it. Exclusions narrow the grant: a capability named in
  both lists is contradictory and is rejected by `new/1`, and a total exclusion
  (`"*"` in `capability_denials`) leaves nothing to grant, so it is rejected
  unless `capability_grants` is empty. A wildcard grant (`"*"`) with specific
  denials is the intended way to grant everything but a few.

  `authority_tier` is one of `authority_tiers/0` (A0 to A7), or its string
  form looked up in an explicit table — no atom is created from input.
  `review_at` is `nil` or a `DateTime` within `[start_at, expires_at]`
  (both ends inclusive); a review outside the engagement's own window is an
  error; `start_at`, `expires_at` and
  `review_at` are stored in UTC with microsecond precision so the same instant
  always MACs to the same bytes; `emergency_contact` is `nil` or a
  non-empty string; `evidence_policy` and `audit_policy` are `nil` or a plain
  map (atom/string keys, plain-data values — the rule `AuthorizationContext`
  applies to `data_handling_policy`), defaulting to
  `%{mode: "tamper_evident_preservation"}` and `%{mode: "strict_tamper_evident"}`.
  `id` and `sponsor` are non-empty strings; `target_scope` (non-empty),
  `operator_group`, `capability_grants`, `capability_denials`,
  `legal_references`, `approved_identifiers` and `approved_infrastructure` are
  proper lists of non-empty strings. Nothing is coerced with `to_string/1`; any
  other value is an error.

  ## Integrity MAC

  `integrity_mac` is an HMAC-SHA256 (`NodeMac`, the node key that signs
  `ExecutionGrant`s) over every field except itself: id, tier, sponsor, status,
  window, target scope, capability grants and denials, the rules of engagement,
  and the rest. `new/1` computes it and never takes it from the attributes.

  `verify_integrity/1` returns `{:error, :integrity_check_failed}` for an
  engagement edited after construction or built by hand, and `active_now?/2`
  is false for one. Consumers such as `PolicyEngine` are expected to call
  `verify_integrity/1` before relying on any field.
  """

  alias PrismaticOsintSocialMedia.{Attrs, CapabilityTaxonomy, NodeMac, RulesOfEngagement}

  @mac_domain :restricted_engagement
  @statuses [:active, :revoked, :expired, :suspended]

  @authority_tiers [
    :a0_public_research,
    :a1_authenticated_research,
    :a2_controlled_interaction,
    :a3_defensive_security_testing,
    :a4_adversarial_simulation,
    :a5_authorized_live_security_assessment,
    :a6_restricted_investigative_operation,
    :a7_special_engagement
  ]

  # The only way a string becomes an authority tier.
  @authority_tiers_by_string Map.new(@authority_tiers, &{Atom.to_string(&1), &1})

  @default_evidence_policy %{mode: "tamper_evident_preservation"}
  @default_audit_policy %{mode: "strict_tamper_evident"}

  # Every field `new/1` reads, with its default (`nil`: required or optional
  # without one). Each is fetched exactly once.
  @inputs [
    id: nil,
    authority_tier: :a1_authenticated_research,
    sponsor: nil,
    rules_of_engagement: nil,
    target_scope: [],
    operator_group: [],
    capability_grants: [],
    capability_denials: [],
    legal_references: [],
    approved_identifiers: [],
    approved_infrastructure: [],
    start_at: nil,
    expires_at: nil,
    review_at: nil,
    emergency_contact: nil,
    evidence_policy: @default_evidence_policy,
    audit_policy: @default_audit_policy,
    status: :active
  ]

  @enforce_keys [:id, :authority_tier, :sponsor, :target_scope, :rules_of_engagement]
  defstruct [
    :id,
    :authority_tier,
    :sponsor,
    :rules_of_engagement,
    target_scope: [],
    operator_group: [],
    capability_grants: [],
    capability_denials: [],
    legal_references: [],
    approved_identifiers: [],
    approved_infrastructure: [],
    start_at: nil,
    expires_at: nil,
    review_at: nil,
    emergency_contact: nil,
    evidence_policy: %{mode: "tamper_evident_preservation"},
    audit_policy: %{mode: "strict_tamper_evident"},
    status: :active,
    integrity_mac: nil
  ]

  # @inputs and the struct must name the same fields: every field is read by
  # new/1 except the computed ones. Checked once the module is compiled.
  @computed_fields [:integrity_mac]
  @after_compile __MODULE__

  @doc false
  @spec __after_compile__(Macro.Env.t(), binary()) :: :ok
  def __after_compile__(env, _bytecode) do
    struct_fields = env.module.__struct__() |> Map.keys() |> List.delete(:__struct__)
    read_or_computed = Keyword.keys(@inputs) ++ @computed_fields

    if Enum.sort(read_or_computed) == Enum.sort(struct_fields) do
      :ok
    else
      raise CompileError,
        file: env.file,
        line: env.line,
        description:
          "#{inspect(env.module)}: @inputs plus computed fields " <>
            "#{inspect(read_or_computed)} do not match the struct fields " <>
            inspect(struct_fields)
    end
  end

  @doc false
  # The fields new/1 reads and the fields it computes (tests compare these with
  # the struct).
  @spec field_sources() :: %{inputs: [atom()], computed: [atom()]}
  def field_sources, do: %{inputs: Keyword.keys(@inputs), computed: @computed_fields}

  @type authority_tier ::
          :a0_public_research
          | :a1_authenticated_research
          | :a2_controlled_interaction
          | :a3_defensive_security_testing
          | :a4_adversarial_simulation
          | :a5_authorized_live_security_assessment
          | :a6_restricted_investigative_operation
          | :a7_special_engagement

  @type t :: %__MODULE__{
          id: String.t(),
          authority_tier: authority_tier(),
          sponsor: String.t(),
          rules_of_engagement: RulesOfEngagement.t(),
          target_scope: list(String.t()),
          operator_group: list(String.t()),
          capability_grants: list(String.t()),
          capability_denials: list(String.t()),
          legal_references: list(String.t()),
          approved_identifiers: list(String.t()),
          approved_infrastructure: list(String.t()),
          start_at: DateTime.t(),
          expires_at: DateTime.t(),
          review_at: DateTime.t() | nil,
          emergency_contact: String.t() | nil,
          evidence_policy: map() | nil,
          audit_policy: map() | nil,
          status: :active | :revoked | :expired | :suspended,
          integrity_mac: String.t() | nil
        }

  @doc """
  Constructs a new RestrictedEngagement manifest and computes its `integrity_mac`.
  """
  @spec new(term()) :: {:ok, t()} | {:error, list(String.t())}
  def new(attrs) when is_map(attrs) do
    # Every field is fetched once; validation and the struct read these values.
    input =
      Map.new(@inputs, fn {field, default} -> {field, Attrs.fetch(attrs, field, default)} end)

    tier = authority_tier(input.authority_tier)

    errors =
      []
      |> Attrs.required_string_errors(input.id, "id")
      |> Attrs.required_string_errors(input.sponsor, "sponsor")
      |> Attrs.string_list_errors(input, :target_scope)
      |> scope_empty_error(input.target_scope)
      |> then(&window_errors(input.start_at, input.expires_at, &1))
      |> then(&list_errors(input, &1))
      |> tier_errors(tier, input.authority_tier)
      |> review_at_errors(input.review_at)
      |> review_window_error(input.review_at, input.start_at, input.expires_at)
      |> grant_denial_overlap_error(input.capability_grants, input.capability_denials)
      |> unknown_capability_errors(input, [:capability_grants, :capability_denials])
      |> emergency_contact_errors(input.emergency_contact)
      |> Attrs.policy_map_errors(input.evidence_policy, "evidence_policy")
      |> Attrs.policy_map_errors(input.audit_policy, "audit_policy")
      |> status_errors(input.status)

    {roe, errors} =
      case RulesOfEngagement.embed(input.rules_of_engagement) do
        {:ok, roe} -> {roe, errors}
        {:error, message} -> {nil, [message | errors]}
      end

    if errors == [] do
      values = %{
        input
        | authority_tier: tier,
          rules_of_engagement: roe,
          start_at: Attrs.canonical_datetime(input.start_at),
          expires_at: Attrs.canonical_datetime(input.expires_at),
          review_at: Attrs.canonical_datetime(input.review_at)
      }

      engagement = struct!(__MODULE__, values)

      case NodeMac.sign(@mac_domain, mac_fields(engagement)) do
        {:ok, mac} -> {:ok, %{engagement | integrity_mac: mac}}
        {:error, message} -> {:error, ["cannot compute integrity_mac: #{message}"]}
      end
    else
      {:error, Enum.reverse(errors)}
    end
  end

  def new(other) do
    {:error, ["restricted engagement attributes must be a map, got: #{inspect(other)}"]}
  end

  defp status_errors(errors, status) when status in @statuses, do: errors

  defp status_errors(errors, status),
    do: ["status must be one of #{inspect(@statuses)}, got: #{inspect(status)}" | errors]

  @doc """
  `:ok` when `integrity_mac` matches the engagement's current fields under this
  node's key; `{:error, :integrity_check_failed}` otherwise.
  """
  @spec verify_integrity(t()) :: :ok | {:error, :integrity_check_failed}
  def verify_integrity(%__MODULE__{integrity_mac: mac} = engagement) do
    if NodeMac.valid?(@mac_domain, mac_fields(engagement), mac),
      do: :ok,
      else: {:error, :integrity_check_failed}
  end

  def verify_integrity(_other), do: {:error, :integrity_check_failed}

  @doc "The authority tiers `new/1` accepts, A0 to A7."
  @spec authority_tiers() :: [authority_tier()]
  def authority_tiers, do: @authority_tiers

  defp authority_tier(tier) when tier in @authority_tiers, do: tier

  defp authority_tier(tier) when is_binary(tier),
    do: Map.get(@authority_tiers_by_string, tier, :invalid)

  defp authority_tier(_tier), do: :invalid

  defp tier_errors(errors, :invalid, input) do
    [
      "authority_tier must be one of #{inspect(@authority_tiers)}, got: #{inspect(input)}"
      | errors
    ]
  end

  defp tier_errors(errors, _tier, _input), do: errors

  defp review_window_error(
         errors,
         %DateTime{} = review_at,
         %DateTime{} = start_at,
         %DateTime{} = expires_at
       ) do
    if DateTime.compare(review_at, start_at) == :lt or
         DateTime.compare(review_at, expires_at) == :gt,
       do: ["review_at must lie within [start_at, expires_at]" | errors],
       else: errors
  end

  # Anything else is reported by the review_at / window checks.
  defp review_window_error(errors, _review_at, _start_at, _expires_at), do: errors

  defp grant_denial_overlap_error(errors, grants, denials) do
    cond do
      not (Attrs.string_list?(grants) and Attrs.string_list?(denials)) ->
        errors

      "*" in denials and grants != [] ->
        [
          ~s(capability_denials ["*"] excludes everything, so capability_grants ) <>
            "must be empty, got: #{inspect(grants)}"
          | errors
        ]

      true ->
        case Enum.filter(Enum.uniq(grants), &(&1 in denials)) do
          [] ->
            errors

          both ->
            ["capability_grants and capability_denials both name #{inspect(both)}" | errors]
        end
    end
  end

  defp review_at_errors(errors, nil), do: errors
  defp review_at_errors(errors, %DateTime{}), do: errors

  defp review_at_errors(errors, other),
    do: ["review_at must be nil or a DateTime, got: #{inspect(other)}" | errors]

  defp emergency_contact_errors(errors, nil), do: errors

  defp emergency_contact_errors(errors, contact) do
    if Attrs.non_empty_string?(contact),
      do: errors,
      else: [
        "emergency_contact must be nil or a non-empty string, got: #{inspect(contact)}" | errors
      ]
  end

  # After the shared list validation: an empty scope admits nothing.
  defp scope_empty_error(errors, []), do: ["target_scope cannot be empty" | errors]
  defp scope_empty_error(errors, _scope), do: errors

  defp window_errors(%DateTime{} = start_at, %DateTime{} = expires_at, errors) do
    if DateTime.compare(expires_at, start_at) == :lt,
      do: ["expires_at must not precede start_at" | errors],
      else: errors
  end

  defp window_errors(start_at, expires_at, errors) do
    errors
    |> then(
      &if(match?(%DateTime{}, start_at), do: &1, else: ["start_at must be a DateTime" | &1])
    )
    |> then(
      &if(match?(%DateTime{}, expires_at), do: &1, else: ["expires_at must be a DateTime" | &1])
    )
  end

  @list_fields [
    :operator_group,
    :capability_grants,
    :capability_denials,
    :legal_references,
    :approved_identifiers,
    :approved_infrastructure
  ]

  defp list_errors(input, errors) do
    Enum.reduce(@list_fields, errors, &Attrs.string_list_errors(&2, input, &1))
  end

  defp mac_fields(%__MODULE__{} = engagement) do
    engagement |> Map.from_struct() |> Map.delete(:integrity_mac)
  end

  @doc """
  True when the engagement passes `verify_integrity/1`, is `:active`, and `now`
  lies inside `start_at..expires_at`. A hand-built or edited engagement is
  never active, whatever its fields say.
  """
  @spec active_now?(t(), DateTime.t()) :: boolean()
  def active_now?(engagement, now \\ DateTime.utc_now())

  def active_now?(
        %__MODULE__{
          status: :active,
          start_at: %DateTime{} = start_at,
          expires_at: %DateTime{} = expires_at
        } = engagement,
        %DateTime{} = now
      ) do
    DateTime.compare(now, start_at) in [:gt, :eq] and
      DateTime.compare(now, expires_at) in [:lt, :eq] and
      verify_integrity(engagement) == :ok
  end

  def active_now?(_eng, _now), do: false

  # Capability lists match by exact name: an entry the taxonomy does not know
  # grants or denies nothing, so it is an error rather than a silent no-op.
  defp unknown_capability_errors(errors, input, fields) do
    Enum.reduce(fields, errors, fn field, acc ->
      list = Map.get(input, field)

      case Attrs.string_list?(list) and CapabilityTaxonomy.unknown(list) do
        unknown when unknown in [false, []] -> acc
        unknown -> ["#{field} names unknown capabilities #{inspect(unknown)}" | acc]
      end
    end)
  end
end

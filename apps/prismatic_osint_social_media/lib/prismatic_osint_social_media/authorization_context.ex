defmodule PrismaticOsintSocialMedia.AuthorizationContext do
  @moduledoc """
  Canonical Authorization Context for governed research and operations.

  ## Validity window

  `valid_from` and `valid_until` are required `DateTime`s, and `valid_until` must
  not precede `valid_from`. There is no default window: an authorization whose
  end was not stated is not a 30-day authorization.

  ## Integrity MAC

  `integrity_mac` is an HMAC-SHA256 (`NodeMac`, under the node key that signs
  `ExecutionGrant`s) over a canonical encoding of **every** field of the
  context — id, authority type and reference, organization, operator, status,
  validity window, `target_scope`, permitted and prohibited capabilities,
  geographic scope, approval chain, and the full `rules_of_engagement` — except
  the MAC itself. `new/1` computes it; it is never taken from the attributes.
  `verify_integrity/1` returns `{:error, :integrity_check_failed}` for a
  context edited after construction (`%{ctx | target_scope: ["*"]}`) or built
  by hand, and `valid_now?/2` is false for one. Consumers such as
  `PolicyEngine` are expected to call `verify_integrity/1` before relying on
  any field.

  The MAC shows the context was built on this node and not altered since; it
  does not show who built it (see `NodeMac`).

  The MAC is **node-local**: it is recomputed at construction and verified in
  the same VM, and is bound to this VM instance (`NodeMac.instance_token/0`) as
  well as the key. It is not stable across OTP versions or nodes and must never
  be persisted for cross-node verification. A context deserialized from another
  node — or from this node before a restart — fails `verify_integrity/1`
  (`{:error, :integrity_check_failed}`) even when both VMs share a configured
  `:grant_signing_key`; rebuild it with `new/1` on the node that relies on it.

  ## Normalized fields

  Every `DateTime` under the MAC (`valid_from`, `valid_until`, the
  `approval_chain` entries' `recorded_at`, and the RoE `time_window`) is stored in UTC with microsecond
  precision (`Attrs.canonical_datetime/1`), so the same instant always MACs to
  the same bytes.

  Everything the MAC covers is validated and normalized before it is MACed, so
  one context has one encoding. Nothing is coerced with `to_string/1`:

    * `id`, `authority_reference`, `organization` and `operator` — non-empty
      strings;
    * `target_scope`, `permitted_capabilities`, `prohibited_capabilities` and
      `geographic_scope` — proper lists of non-empty strings. `target_scope` is
      required and must not be empty, as for `RestrictedEngagement`: it is an
      allow-list, so an empty one would admit nothing; `["*"]` is the explicit
      admit-all. A capability named in both `permitted_capabilities` and
      `prohibited_capabilities` is contradictory and is an error;
      `permitted_capabilities: ["*"]` with specific prohibitions is the
      intended "everything but" form. Prohibitions narrow the permission: a
      total exclusion (`"*"` in `prohibited_capabilities`) leaves nothing to
      permit, so it is an error unless `permitted_capabilities` is empty;

    * `authority_type` — an atom from `valid_authority_types/0`, or its string
      form, which is looked up in an explicit string-to-atom table (no atom is
      ever created from input);
    * `approval_chain` — an authority-provenance record: who stands behind the
      authorization, not an approval. Each entry is either a non-empty
      `approver` string or a map (atom or string keys) with a required
      non-empty `approver` string and an optional `role` (string) and
      `recorded_at` (`DateTime`). Any other key — including `approved` and
      `approved_at`, which earlier versions accepted — or a key given in both
      its atom and string form is an error, not dropped. Each entry becomes
      `%{approver:, role:, recorded_at:}` (absent → `nil`). Nothing in an entry
      says that anyone approved anything, and nothing in this module treats it
      as approval: an approval exists only as a signed approval grant
      (`ExecutionGrant.issue_approval/7`), whose approver identity is the one
      its caller authenticated — the grant's signature proves which node minted
      it, not who approved;
    * `data_handling_policy` — `nil` or a map with atom/string keys whose values
      are plain data (strings, integers, booleans, atoms, `nil`, lists and maps
      of the same); default `%{mode: "strict_preservation"}`.
  """

  alias PrismaticOsintSocialMedia.{Attrs, CapabilityTaxonomy, NodeMac, RulesOfEngagement}

  @mac_domain :authorization_context
  @statuses [:active, :expired, :revoked]

  @type authority_type ::
          :owned_asset
          | :internal_security_test
          | :explicit_pentest_authorization
          | :academic_research_protocol
          | :government_mandate
          | :law_enforcement_authority
          | :incident_response_authority
          | :laboratory_simulation
          | :public_information_research

  @enforce_keys [
    :id,
    :authority_type,
    :authority_reference,
    :organization,
    :operator,
    :rules_of_engagement,
    :target_scope
  ]
  defstruct [
    :id,
    :authority_type,
    :authority_reference,
    :organization,
    :operator,
    :rules_of_engagement,
    :target_scope,
    permitted_capabilities: [],
    prohibited_capabilities: [],
    valid_from: nil,
    valid_until: nil,
    geographic_scope: ["*"],
    data_handling_policy: %{mode: "strict_preservation"},
    approval_chain: [],
    status: :active,
    integrity_mac: nil
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          authority_type: authority_type(),
          authority_reference: String.t(),
          organization: String.t(),
          operator: String.t(),
          rules_of_engagement: RulesOfEngagement.t(),
          target_scope: list(String.t()),
          permitted_capabilities: list(String.t()),
          prohibited_capabilities: list(String.t()),
          valid_from: DateTime.t(),
          valid_until: DateTime.t(),
          geographic_scope: list(String.t()),
          data_handling_policy: map() | nil,
          approval_chain: [approval()],
          status: :active | :expired | :revoked,
          integrity_mac: String.t() | nil
        }

  @type approval :: %{
          approver: String.t(),
          role: String.t() | nil,
          recorded_at: DateTime.t() | nil
        }

  # The only way a string becomes an authority type.
  @authority_types_by_string %{
    "owned_asset" => :owned_asset,
    "internal_security_test" => :internal_security_test,
    "explicit_pentest_authorization" => :explicit_pentest_authorization,
    "academic_research_protocol" => :academic_research_protocol,
    "government_mandate" => :government_mandate,
    "law_enforcement_authority" => :law_enforcement_authority,
    "incident_response_authority" => :incident_response_authority,
    "laboratory_simulation" => :laboratory_simulation,
    "public_information_research" => :public_information_research
  }

  @valid_authority_types [
    :owned_asset,
    :internal_security_test,
    :explicit_pentest_authorization,
    :academic_research_protocol,
    :government_mandate,
    :law_enforcement_authority,
    :incident_response_authority,
    :laboratory_simulation,
    :public_information_research
  ]

  @approval_keys [:approver, :role, :recorded_at]
  @default_data_handling_policy %{mode: "strict_preservation"}

  # Every field `new/1` reads, with its default (`nil`: required or optional
  # without one). Each is fetched exactly once.
  @inputs [
    id: nil,
    authority_type: nil,
    authority_reference: nil,
    organization: nil,
    operator: nil,
    rules_of_engagement: nil,
    target_scope: [],
    permitted_capabilities: [],
    prohibited_capabilities: [],
    valid_from: nil,
    valid_until: nil,
    geographic_scope: ["*"],
    data_handling_policy: @default_data_handling_policy,
    approval_chain: [],
    status: :active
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

  @doc "The authority types `new/1` accepts."
  @spec valid_authority_types() :: [authority_type()]
  def valid_authority_types, do: @valid_authority_types

  @doc """
  Constructs a new AuthorizationContext struct with validation and computes its
  `integrity_mac`. Fails when no node key is available.
  """
  @spec new(term()) :: {:ok, t()} | {:error, list(String.t())}
  def new(attrs) when is_map(attrs) do
    # Every field is fetched once; validation and the struct read these values.
    input =
      Map.new(@inputs, fn {field, default} -> {field, Attrs.fetch(attrs, field, default)} end)

    auth_type = authority_type(input.authority_type)

    errors =
      []
      |> Attrs.required_string_errors(input.id, "id")
      |> Attrs.required_string_errors(input.authority_reference, "authority_reference")
      |> Attrs.required_string_errors(input.organization, "organization")
      |> Attrs.required_string_errors(input.operator, "operator")
      |> validity_errors(input.valid_from, input.valid_until)
      |> list_errors(input)
      |> target_scope_empty_error(input.target_scope)
      |> capability_overlap_error(input.permitted_capabilities, input.prohibited_capabilities)
      |> unknown_capability_errors(input, [:permitted_capabilities, :prohibited_capabilities])
      |> status_errors(input.status)
      |> authority_type_errors(auth_type, input.authority_type)
      |> Attrs.policy_map_errors(input.data_handling_policy, "data_handling_policy")

    {roe, errors} =
      case RulesOfEngagement.embed(input.rules_of_engagement) do
        {:ok, roe} -> {roe, errors}
        {:error, message} -> {nil, [message | errors]}
      end

    {approval_chain, errors} =
      case normalize_approval_chain(input.approval_chain) do
        {:ok, chain} -> {chain, errors}
        # errors accumulate newest-first; keep the chain's in index order.
        {:error, chain_errors} -> {nil, Enum.reverse(chain_errors, errors)}
      end

    if errors == [] do
      build(%{
        input
        | authority_type: auth_type,
          rules_of_engagement: roe,
          approval_chain: approval_chain,
          valid_from: Attrs.canonical_datetime(input.valid_from),
          valid_until: Attrs.canonical_datetime(input.valid_until)
      })
    else
      {:error, Enum.reverse(errors)}
    end
  end

  def new(other) do
    {:error, ["authorization context attributes must be a map, got: #{inspect(other)}"]}
  end

  @doc """
  `:ok` when `integrity_mac` is the node MAC of the context's current fields;
  `{:error, :integrity_check_failed}` for any change after `new/1`, a hand-built
  struct, or a node without a key.
  """
  @spec verify_integrity(t()) :: :ok | {:error, :integrity_check_failed}
  def verify_integrity(%__MODULE__{integrity_mac: mac} = ctx) do
    if NodeMac.valid?(@mac_domain, mac_fields(ctx), mac),
      do: :ok,
      else: {:error, :integrity_check_failed}
  end

  def verify_integrity(_other), do: {:error, :integrity_check_failed}

  defp validity_errors(errors, %DateTime{} = from, %DateTime{} = until) do
    if DateTime.compare(until, from) == :lt,
      do: ["valid_until must not precede valid_from" | errors],
      else: errors
  end

  defp validity_errors(errors, from, until) do
    errors
    |> then(&if(match?(%DateTime{}, from), do: &1, else: ["valid_from must be a DateTime" | &1]))
    |> then(
      &if(match?(%DateTime{}, until), do: &1, else: ["valid_until must be a DateTime" | &1])
    )
  end

  # Lists of non-empty strings. approval_chain is validated entry by entry in
  # approval_chain/2.
  @list_fields [
    :target_scope,
    :permitted_capabilities,
    :prohibited_capabilities,
    :geographic_scope
  ]

  defp list_errors(errors, input) do
    Enum.reduce(@list_fields, errors, &Attrs.string_list_errors(&2, input, &1))
  end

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

  # A capability both permitted and prohibited is contradictory. "*" permitted
  # with specific prohibitions is the intended "everything but" form.
  defp capability_overlap_error(errors, permitted, prohibited) do
    cond do
      not (Attrs.string_list?(permitted) and Attrs.string_list?(prohibited)) ->
        errors

      "*" in prohibited and permitted != [] ->
        [
          ~s(prohibited_capabilities ["*"] excludes everything, so permitted_capabilities ) <>
            "must be empty, got: #{inspect(permitted)}"
          | errors
        ]

      true ->
        case Enum.filter(Enum.uniq(permitted), &(&1 in prohibited)) do
          [] ->
            errors

          both ->
            [
              "permitted_capabilities and prohibited_capabilities both name #{inspect(both)}"
              | errors
            ]
        end
    end
  end

  # An allow-list: empty admits nothing, so it is refused; "*" admits all.
  defp target_scope_empty_error(errors, []), do: ["target_scope cannot be empty" | errors]
  defp target_scope_empty_error(errors, _scope), do: errors

  defp status_errors(errors, status) when status in @statuses, do: errors

  defp status_errors(errors, status),
    do: ["status must be one of #{inspect(@statuses)}, got: #{inspect(status)}" | errors]

  defp authority_type_errors(errors, auth_type, _input) when auth_type in @valid_authority_types,
    do: errors

  defp authority_type_errors(errors, _auth_type, input),
    do: ["invalid authority_type #{inspect(input)}" | errors]

  defp authority_type(auth_type) when auth_type in @valid_authority_types, do: auth_type

  defp authority_type(auth_type) when is_binary(auth_type),
    do: Map.get(@authority_types_by_string, auth_type, :invalid)

  defp authority_type(_auth_type), do: :invalid

  @doc false
  # `{:ok, entries}` with every entry normalized, or `{:error, messages}` (in
  # index order) — never a list with gaps for the invalid entries.
  @spec normalize_approval_chain(term()) :: {:ok, [approval()]} | {:error, [String.t()]}
  def normalize_approval_chain(chain) when is_list(chain) do
    {entries, messages} =
      chain
      |> Enum.with_index()
      |> Enum.reduce({[], []}, fn {entry, index}, {ok, bad} ->
        case approval_entry(entry) do
          {:ok, normalized} -> {[normalized | ok], bad}
          {:error, message} -> {ok, [approval_error(index, message) | bad]}
        end
      end)

    case messages do
      [] -> {:ok, Enum.reverse(entries)}
      _ -> {:error, Enum.reverse(messages)}
    end
  end

  def normalize_approval_chain(_chain), do: {:error, ["approval_chain must be a list"]}

  defp approval_error(index, message), do: "approval_chain[#{index}] #{message}"

  defp approval_entry(approver) when is_binary(approver) and approver != "" do
    {:ok, %{approver: approver, role: nil, recorded_at: nil}}
  end

  defp approval_entry(raw) when is_map(raw) and not is_struct(raw) do
    unknown = Map.keys(raw) -- (@approval_keys ++ Enum.map(@approval_keys, &Atom.to_string/1))

    entry = %{
      approver: Attrs.fetch(raw, :approver),
      role: Attrs.fetch(raw, :role),
      recorded_at: Attrs.fetch(raw, :recorded_at)
    }

    duplicates =
      Enum.filter(
        @approval_keys,
        &(Map.has_key?(raw, &1) and Map.has_key?(raw, Atom.to_string(&1)))
      )

    cond do
      unknown != [] ->
        {:error, "has unknown keys #{inspect(unknown)}"}

      duplicates != [] ->
        {:error, "has duplicate keys (atom and string form) #{inspect(duplicates)}"}

      not (is_binary(entry.approver) and entry.approver != "") ->
        {:error, "needs an approver"}

      not (is_nil(entry.role) or is_binary(entry.role)) ->
        {:error, "role must be a string"}

      not (is_nil(entry.recorded_at) or match?(%DateTime{}, entry.recorded_at)) ->
        {:error, "recorded_at must be a DateTime"}

      true ->
        {:ok, %{entry | recorded_at: Attrs.canonical_datetime(entry.recorded_at)}}
    end
  end

  defp approval_entry(other) do
    {:error, "must be an approver string or a map, got: #{inspect(other)}"}
  end

  # `values` holds exactly the validated inputs, one per field.
  defp build(values) do
    ctx = struct!(__MODULE__, values)

    case NodeMac.sign(@mac_domain, mac_fields(ctx)) do
      {:ok, mac} -> {:ok, %{ctx | integrity_mac: mac}}
      {:error, message} -> {:error, ["cannot compute integrity_mac: #{message}"]}
    end
  end

  # Every field except the MAC, including the nested rules of engagement.
  defp mac_fields(%__MODULE__{} = ctx) do
    ctx |> Map.from_struct() |> Map.delete(:integrity_mac)
  end

  @doc """
  True when the context passes `verify_integrity/1`, is `:active`, and `now`
  lies inside its validity window. A hand-built or edited context is never
  valid, whatever its fields say.
  """
  @spec valid_now?(t(), DateTime.t()) :: boolean()
  def valid_now?(ctx, now \\ DateTime.utc_now())

  def valid_now?(
        %__MODULE__{
          status: :active,
          valid_from: %DateTime{} = from,
          valid_until: %DateTime{} = until
        } = ctx,
        %DateTime{} = now
      ) do
    DateTime.compare(now, from) in [:gt, :eq] and DateTime.compare(now, until) in [:lt, :eq] and
      verify_integrity(ctx) == :ok
  end

  def valid_now?(_ctx, _now), do: false
end

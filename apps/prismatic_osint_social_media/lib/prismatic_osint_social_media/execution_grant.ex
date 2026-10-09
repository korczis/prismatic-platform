defmodule PrismaticOsintSocialMedia.ExecutionGrant do
  @moduledoc """
  Short-lived, single-operation execution grant.

  Ensures privileged operations cannot be reused across different targets,
  operators, or parameters.

  ## Keyed signature

  `signature` is an HMAC-SHA256 under the node key over every field of the
  grant except the signature itself — including `approved_by` and
  `approved_at`. The key is the one `NodeMac` resolved and snapshotted at
  `NodeMac.init!/0` (see its "Boot contract"); it never leaves `NodeMac`
  (`NodeMac.hmac/1`). Without a key `issue/6` raises `SigningKeyError`.

  `issue/6` validates what it signs: `engagement_id`, `operator_id`,
  `capability` and `target` must be non-empty strings, `params` a map,
  `:approved_by` `nil` or a non-empty string, and `:ttl_seconds` an integer
  in `1..#{300}` — a grant lives at most five minutes. Anything else raises
  `ArgumentError` (`issue_approval/7` returns `{:error, reason}` instead).

  `verify/7` recomputes the HMAC and rejects anything that does not match:
  a grant hand-constructed without the key, a grant signed with the unkeyed
  SHA-256 scheme of earlier versions, and a grant signed under another node's key
  (`{:error, :grant_signature_invalid}`). With no key available it fails closed
  (`{:error, :grant_signing_key_unavailable}`). A per-boot random key means
  grants do not survive a VM restart; configure `:grant_signing_key` where they
  must.

  What the key does not do: it does not stop code running *inside* the VM from
  calling `issue/6`. It proves that a grant was minted by this node, not by
  whom. That is why the approval path below needs more than a valid signature.

  ## Approval grants

  A grant carries `approved_by`; plain `issue/6` grants leave it `nil`.
  `issue_approval/7` — the approval flow — sets it to the approver, refuses an
  approver who is the operator, and records the approval in the `AuditLedger`
  before returning the grant; if the ledger cannot record it, no grant is
  returned. Because `approved_by` is inside the HMAC, it cannot be added to or
  changed on an existing grant. `approval?/1` tells the two kinds apart.

  ## What this module does not do

  It does not decide what a grant unlocks and does not enforce single use.
  Consumers do: `PolicyEngine.lift_approval/2` (a separate module) accepts only
  an approval grant approved by someone other than the operator, and
  `RestrictedExecutor` (a separate module) claims each grant once before the
  operation runs.
  """

  alias PrismaticOsintSocialMedia.{AuditLedger, NodeMac}

  defmodule SigningKeyError do
    @moduledoc "The configured `:grant_signing_key` is unusable, or no key exists."
    defexception [:message]
  end

  @default_ttl_seconds 300

  @enforce_keys [
    :grant_id,
    :engagement_id,
    :operator_id,
    :capability,
    :target,
    :parameters_hash,
    :expires_at,
    :nonce,
    :signature
  ]
  defstruct [
    :grant_id,
    :engagement_id,
    :operator_id,
    :capability,
    :target,
    :parameters_hash,
    :approved_at,
    :approved_by,
    :expires_at,
    :nonce,
    :signature
  ]

  @type t :: %__MODULE__{
          grant_id: String.t(),
          engagement_id: String.t(),
          operator_id: String.t(),
          capability: String.t(),
          target: String.t(),
          parameters_hash: String.t(),
          approved_at: DateTime.t(),
          approved_by: String.t() | nil,
          expires_at: DateTime.t(),
          nonce: String.t(),
          signature: String.t()
        }

  @doc "Delegates to `NodeMac.ensure_signing_key!/0`; kept for existing callers."
  @spec ensure_signing_key!() :: :ok
  defdelegate ensure_signing_key!, to: NodeMac

  @doc """
  Issues a short-lived execution grant.

  Options: `:ttl_seconds` (default 300). The grant is never an approval grant:
  `:approved_by` is refused, because an approval grant must come from
  `issue_approval/7`, which checks the approver and records the approval in the
  `AuditLedger` before returning it. Raises `ArgumentError` on an invalid request
  and `SigningKeyError` when no signing key is available.
  """
  @spec issue(String.t(), String.t(), String.t(), String.t(), map(), keyword()) :: t()
  def issue(engagement_id, operator_id, capability, target, params \\ %{}, opts \\ []) do
    if is_list(opts) and Keyword.keyword?(opts) and Keyword.has_key?(opts, :approved_by) do
      raise ArgumentError,
            "invalid execution grant request: {:invalid_grant_field, :approved_by} " <>
              "(approval grants are issued only by issue_approval/7)"
    end

    case validate_request(engagement_id, operator_id, capability, target, params, opts) do
      :ok ->
        build(engagement_id, operator_id, capability, target, params, opts)

      {:error, reason} ->
        raise ArgumentError, "invalid execution grant request: #{inspect(reason)}"
    end
  end

  defp build(engagement_id, operator_id, capability, target, params, opts) do
    now = DateTime.utc_now()

    grant = %__MODULE__{
      grant_id: "grant-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)),
      engagement_id: engagement_id,
      operator_id: operator_id,
      capability: capability,
      target: target,
      parameters_hash: params_hash(params),
      approved_at: now,
      approved_by: Keyword.get(opts, :approved_by),
      expires_at: DateTime.add(now, Keyword.get(opts, :ttl_seconds, @default_ttl_seconds)),
      nonce: :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower),
      signature: ""
    }

    %{grant | signature: sign!(grant)}
  end

  @doc """
  The approval flow: issues a grant approved by `approver` for exactly this
  engagement, operator, capability, target, and parameters, and records the
  approval in the `AuditLedger`.

  Checks, in this order: the approver must be a non-blank string
  (`{:error, :approver_required}`), must not be the operator under a different
  spelling — identities are compared Unicode-normalised, trimmed and case-folded
  (`{:error, :self_approval}`) — and the request fields must be valid as for
  `issue/6` (`{:error, {:invalid_grant_field, field}}`).

  This module does not authenticate the approver. The grant's HMAC proves that
  this node minted it, not who the approver is: the caller must pass an approver
  identity it has authenticated itself. Options as `issue/6`,
  plus `:audit_timeout` (ms to wait for the ledger, default 5000).

  The approval is recorded under the ledger entry id `"approval-<grant_id>"`
  before the grant is returned:

    * recorded → `{:ok, grant}`;
    * the ledger was down, so nothing was written →
      `{:error, {:audit_failed, {:ledger_unavailable, entry_id}}}`, no grant;
    * the ledger did not answer in time → `{:error, {:audit_outcome_unknown,
      entry_id}}`, no grant. The approval entry **may** still be written
      without a grant ever being returned; `AuditLedger.lookup/1` resolves it.
      Such an entry authorizes nothing — only a returned, signed grant does.
  """
  @spec issue_approval(
          String.t(),
          String.t(),
          String.t(),
          String.t(),
          map(),
          String.t(),
          keyword()
        ) :: {:ok, t()} | {:error, term()}
  def issue_approval(engagement_id, operator_id, capability, target, params, approver, opts \\ [])

  def issue_approval(_eng, _operator, _cap, _target, _params, approver, _opts)
      when not is_binary(approver) do
    {:error, :approver_required}
  end

  def issue_approval(engagement_id, operator_id, capability, target, params, approver, opts) do
    approver_id = canonical_identity(approver)

    cond do
      approver_id in ["", :invalid] ->
        {:error, :approver_required}

      is_binary(operator_id) and approver_id == canonical_identity(operator_id) ->
        {:error, :self_approval}

      true ->
        case validate_request(engagement_id, operator_id, capability, target, params, opts) do
          :ok -> approve(engagement_id, operator_id, capability, target, params, approver, opts)
          {:error, reason} -> {:error, reason}
        end
    end
  end

  # Separation of duties compares identities, not spellings: "Op-01 " is the
  # operator "op-01". Unicode-normalised, trimmed and case-folded. A string that
  # is not valid UTF-8 has no canonical form and is :invalid, never a crash.
  defp canonical_identity(identity) when is_binary(identity) do
    case :unicode.characters_to_nfkc_binary(identity) do
      normalised when is_binary(normalised) -> normalised |> String.trim() |> String.downcase()
      _error_or_incomplete -> :invalid
    end
  end

  defp approve(engagement_id, operator_id, capability, target, params, approver, opts) do
    # build/6, not issue/6: the request was validated by issue_approval/7, and
    # issue/6 refuses :approved_by so that this is the only way to set it.
    grant =
      build(
        engagement_id,
        operator_id,
        capability,
        target,
        params,
        Keyword.put(opts, :approved_by, approver)
      )

    entry = %{
      operator: approver,
      target: target,
      capability: capability,
      verdict: :approve,
      approver: approver,
      authorization_id: engagement_id,
      result_status: :success,
      details: %{
        event: :execution_grant_approved,
        grant_id: grant.grant_id,
        approved_for: operator_id
      }
    }

    ledger_opts = [
      entry_id: "approval-" <> grant.grant_id,
      timeout: Keyword.get(opts, :audit_timeout, 5_000)
    ]

    case AuditLedger.record(entry, ledger_opts) do
      {:ok, _entry} -> {:ok, grant}
      {:error, {:ledger_timeout, entry_id}} -> {:error, {:audit_outcome_unknown, entry_id}}
      {:error, reason} -> {:error, {:audit_failed, reason}}
    end
  end

  @doc "Delegates to `NodeMac.hmac/1`; kept for existing callers."
  @spec node_mac(binary()) :: {:ok, String.t()} | {:error, String.t()}
  defdelegate node_mac(payload), to: NodeMac, as: :hmac

  @doc "True for a grant issued by the approval flow (`issue_approval/7`)."
  @spec approval?(t()) :: boolean()
  def approval?(%__MODULE__{approved_by: approver}), do: is_binary(approver) and approver != ""
  def approval?(_other), do: false

  @max_ttl_seconds 300

  defp validate_request(engagement_id, operator_id, capability, target, params, opts) do
    fields = [
      engagement_id: engagement_id,
      operator_id: operator_id,
      capability: capability,
      target: target
    ]

    ttl = if is_list(opts), do: Keyword.get(opts, :ttl_seconds, @default_ttl_seconds)
    approved_by = if is_list(opts), do: Keyword.get(opts, :approved_by)

    cond do
      bad = Enum.find(fields, fn {_field, value} -> not non_empty?(value) end) ->
        {:error, {:invalid_grant_field, elem(bad, 0)}}

      not is_map(params) ->
        {:error, {:invalid_grant_field, :params}}

      not (is_list(opts) and Keyword.keyword?(opts)) ->
        {:error, {:invalid_grant_field, :opts}}

      not (is_integer(ttl) and ttl in 1..@max_ttl_seconds) ->
        {:error, {:invalid_grant_field, :ttl_seconds}}

      not (is_nil(approved_by) or non_empty?(approved_by)) ->
        {:error, {:invalid_grant_field, :approved_by}}

      not (is_integer(Keyword.get(opts, :audit_timeout, 0)) and
               Keyword.get(opts, :audit_timeout, 0) >= 0) ->
        {:error, {:invalid_grant_field, :audit_timeout}}

      true ->
        :ok
    end
  end

  defp non_empty?(value), do: is_binary(value) and value != ""

  @doc """
  Verifies the validity of an ExecutionGrant against the current operation context.

  Checks field binding, expiry (a grant is valid up to and including
  `expires_at`), **and** the keyed signature. See the moduledoc for what the
  signature does and does not guarantee. Anything but an `%ExecutionGrant{}`
  and a `DateTime` `now` is `{:error, :invalid_grant}`.
  """
  @spec verify(t(), String.t(), String.t(), String.t(), String.t(), map(), DateTime.t()) ::
          :ok | {:error, atom()}
  def verify(
        grant,
        engagement_id,
        operator_id,
        capability,
        target,
        params,
        now \\ DateTime.utc_now()
      )

  def verify(%__MODULE__{} = grant, engagement_id, operator_id, capability, target, params, now)
      when is_struct(now, DateTime) do
    cond do
      grant.engagement_id != engagement_id ->
        {:error, :grant_engagement_mismatch}

      grant.operator_id != operator_id ->
        {:error, :grant_operator_mismatch}

      grant.capability != capability ->
        {:error, :grant_capability_mismatch}

      grant.target != target ->
        {:error, :grant_target_mismatch}

      grant.parameters_hash != params_hash(params) ->
        {:error, :grant_parameters_tampered}

      not match?(%DateTime{}, grant.expires_at) or DateTime.after?(now, grant.expires_at) ->
        {:error, :grant_expired}

      true ->
        check_signature(grant)
    end
  end

  def verify(_grant, _engagement_id, _operator_id, _capability, _target, _params, _now),
    do: {:error, :invalid_grant}

  ## Internal

  defp check_signature(%__MODULE__{signature: signature} = grant) do
    case sign(grant) do
      {:ok, expected} ->
        # hash_equals/2 raises on a length mismatch, which a forged short
        # signature would trigger; check size first so verification returns an
        # error, not a crash.
        if is_binary(signature) and byte_size(signature) == byte_size(expected) and
             :crypto.hash_equals(signature, expected),
           do: :ok,
           else: {:error, :grant_signature_invalid}

      {:error, _reason} ->
        {:error, :grant_signing_key_unavailable}
    end
  end

  # The payload is a term, not a delimited string, so no field value can shift
  # another field's boundary; its `:execution_grant_v3` tag keeps it apart from
  # NodeMac's `:node_mac_v2` payloads under the same key. Every field but the
  # signature is signed, as terms (a hand-built grant with odd values signs, and
  # fails, rather than crashing).
  defp sign(%__MODULE__{} = grant) do
    {:execution_grant_v3, grant.grant_id, grant.engagement_id, grant.operator_id,
     grant.capability, grant.target, grant.parameters_hash, grant.approved_by, grant.approved_at,
     grant.nonce, grant.expires_at}
    |> :erlang.term_to_binary([:deterministic])
    |> NodeMac.hmac()
  end

  defp sign!(grant) do
    case sign(grant) do
      {:ok, signature} -> signature
      {:error, message} -> raise SigningKeyError, message: message
    end
  end

  defp params_hash(params) do
    # Deterministic, like the signature payload: equal params, equal hash.
    :crypto.hash(:sha256, :erlang.term_to_binary(params, [:deterministic]))
    |> Base.encode16(case: :lower)
  end
end

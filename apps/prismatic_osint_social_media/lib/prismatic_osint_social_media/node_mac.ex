defmodule PrismaticOsintSocialMedia.NodeMac.Seam do
  @moduledoc false
  # The branch selection of NodeMac's test seam, as a macro so that a test can
  # compile it with `false` (the production shape) as well as `true`.

  @doc false
  # Defines, in the calling module, `overrides_compiled?/0`, `source/2`,
  # `with_overrides/2` and `ensure_overrides_allowed!/0`. `allow?` is the
  # compile-time gate; `app` names the application whose
  # `:allow_test_overrides` env is the run-time gate.
  defmacro define(allow?, app) do
    quote do
      @doc false
      @spec overrides_compiled?() :: boolean()
      def overrides_compiled?, do: unquote(allow?) == true

      if unquote(allow?) == true do
        @doc false
        @spec source(atom(), (-> term())) :: term()
        def source(name, default) do
          if Application.get_env(unquote(app), :allow_test_overrides, false) == true do
            case Process.get({__MODULE__, :override, name}, :none) do
              :none -> default.()
              value -> value
            end
          else
            default.()
          end
        end

        @doc false
        # Runs `fun` with `overrides` (`nil` means "absent") in this process only.
        @spec with_overrides(keyword(), (-> result)) :: result when result: term()
        def with_overrides(overrides, fun) when is_list(overrides) do
          ensure_overrides_allowed!()
          keys = Enum.map(overrides, fn {name, _value} -> {__MODULE__, :override, name} end)
          previous = Enum.map(keys, &{&1, Process.get(&1, :none)})

          Enum.each(overrides, fn {name, value} ->
            Process.put({__MODULE__, :override, name}, value)
          end)

          try do
            fun.()
          after
            Enum.each(previous, fn
              {key, :none} -> Process.delete(key)
              {key, value} -> Process.put(key, value)
            end)
          end
        end

        @doc false
        @spec ensure_overrides_allowed!() :: :ok
        def ensure_overrides_allowed! do
          if Application.get_env(unquote(app), :allow_test_overrides, false) == true do
            :ok
          else
            raise ArgumentError,
                  "NodeMac overrides are disabled; set :allow_test_overrides (test config only)"
          end
        end
      else
        @doc false
        @spec source(atom(), (-> term())) :: term()
        def source(_name, default), do: default.()

        @doc false
        @spec with_overrides(keyword(), (-> term())) :: no_return()
        def with_overrides(_overrides, _fun), do: ensure_overrides_allowed!()

        @doc false
        @spec ensure_overrides_allowed!() :: no_return()
        def ensure_overrides_allowed! do
          raise ArgumentError,
                "NodeMac overrides are not compiled into this build " <>
                  "(:allow_test_overrides is false at compile time)"
        end
      end
    end
  end
end

defmodule PrismaticOsintSocialMedia.NodeMac do
  @moduledoc """
  HMAC-SHA256 under the node key that also signs `ExecutionGrant`s.

  Used to make governance records tamper-evident: `AuthorizationContext`,
  `RestrictedEngagement` and `PolicyDecision` carry a MAC over a canonical
  encoding of their authority-bearing fields, computed when they are built and
  verified where they are relied on.

  The payload is `:erlang.term_to_binary({:node_mac_v2, instance, domain, term},
  [:deterministic])`: a term, not a delimited string, so no field value can shift
  another field's boundary, and the `domain` atom keeps a MAC minted for one kind
  of record from verifying as another.

  ## Boot contract

  `init!/0` runs in `Application.start/2` before any child starts, and resolves
  the node key exactly once:

    * **nothing configured** — a random 32-byte key is generated for this VM.
      That is acceptable: every MAC is also bound to the per-VM instance token,
      and nothing MACed is persisted or shared across nodes (see below), so a
      per-VM key loses nothing a stable one would keep;
    * **`:grant_signing_key` configured** — it must be a binary of at least 32
      bytes. Anything else raises `SigningKeyError`, so the application — and
      with it the umbrella boot — fails with that precise error; no random key
      is generated or stored in its place. In `:prod`, `config/runtime.exs`
      reads it from `PRISMATIC_OSINT_SOCIAL_GRANT_KEY` (base64) and already
      raises at config load on a short or non-base64 value.

  The chosen key is snapshotted into `:persistent_term`, and `hmac/1` reads
  only the snapshot: changing or deleting the application env after boot
  cannot switch keys, and a later `init!/0` with a *different* configured key
  raises rather than replacing it.

  ## Node-local, never persisted

  A MAC is only meaningful inside the VM instance that computed it. It is
  recomputed at construction and verified in the same VM; it must never be
  persisted or shipped to another node for verification:

    * `instance` is `{node(), token}`, where `token` is 16 random bytes generated
      once per VM when the application starts (`init_instance_token/0`, held in
      `:persistent_term`); signing before that fails closed. A record
      deserialized from another node — or from this node before a restart —
      therefore fails verification even when both VMs share a configured
      `:grant_signing_key`. That is deliberate: it fails closed.
    * The deterministic external term format is not guaranteed to be stable
      across OTP releases, so even the same bytes could MAC differently on
      another OTP version.

  Serialization itself is not the problem: a record passed through
  `:erlang.term_to_binary/1` and back *within the same VM instance* still
  verifies (the deterministic encoding depends only on the term).

  ## Call-site audit (2026-09-30)

  Every reference to `AuthorizationContext` and `RestrictedEngagement` in the
  umbrella lies in `apps/prismatic_osint_social_media`, and none persists or
  ships one; nothing needs to re-construct and re-MAC on read:

    * `OperationRequest` holds both, consumers such as `PolicyEngine` call
      their `verify_integrity/1`, and
      `RestrictedExecutor`, `Intervention` and the providers pass them along —
      all as in-process arguments, never stored;
    * `RevocationRegistry` (ETS + DETS) stores `{id, %{id, reason, revoked_by,
      revoked_at, expires_at}}`, keyed by engagement/context/grant id strings;
    * `OperationalBudget` (DETS) stores `{{engagement_id, dimension}, integer}`;
    * `AuditLedger` (in-memory, locally registered) stores entries with
      `authorization_id` and `authority_type`, never the structs;
    * `SealedAuditPackage.export_package/1` takes an engagement only to read
      its `id`;
    * no Oban job, `:rpc` call or remote `GenServer` call carries either struct
      (all three servers are registered by local name).

  A new store that holds either struct must rebuild it with `new/1` on read.

  What this proves: the record was built by code on this node holding the key,
  and has not been changed since. What it does not prove: *who* on this node
  built it — the constructors are public, like `ExecutionGrant.issue/6`.
  """

  defmodule InstanceTokenError do
    @moduledoc "The VM instance token could not be initialized."
    defexception [:message]
  end

  defmodule SigningKeyError do
    @moduledoc "The configured `:grant_signing_key` is unusable, or no node key exists."
    defexception [:message]
  end

  @app :prismatic_osint_social_media
  @instance_term {__MODULE__, :instance_token}
  @key_term {__MODULE__, :signing_key}
  @min_key_bytes 32
  # The :global lock guarding first-time generation of the key and the token.
  # :global.trans/4 takes `{ResourceId, LockRequesterId}`: requesters with
  # *different* ids exclude each other on one ResourceId, while one shared
  # requester id is treated as re-entrant and excludes nobody. So the resource
  # is `{@init_lock, term_key}` (one lock per stored value) and the requester is
  # the calling process.
  @init_lock {__MODULE__, :init}
  # Bounded, so a stuck holder aborts the init (and the application start)
  # after a few seconds instead of hanging it: :global sleeps a random, growing
  # interval between attempts (about 4 s in total for 5 retries).
  @lock_retries 5

  # Compile-time half of the test-seam gate (see "Test seam" below).
  @allow_overrides Application.compile_env(@app, :allow_test_overrides, false)

  @doc "The MAC of `term` under `domain`, or an error when no node key or token is available."
  @spec sign(atom(), term()) :: {:ok, String.t()} | {:error, String.t()}
  def sign(domain, term) when is_atom(domain) do
    with {:ok, token} <- instance_token() do
      hmac(payload(token, domain, term))
    end
  end

  @doc """
  Ensures the node key and the instance token exist (see "Boot contract"),
  raising `SigningKeyError` or `InstanceTokenError` when either cannot be had.
  `Application.start/2` calls it before any child starts; so do the Mix tasks
  that start the governance processes themselves. Idempotent.
  """
  @spec init!() :: :ok
  def init! do
    :ok = ensure_signing_key!()
    _token = init_instance_token!()
    :ok
  end

  @doc """
  HMAC-SHA256 (lower-case hex) of `payload` under the node key; the key itself
  never leaves this module. `sign/2` builds on it with a `{:node_mac_v2, ...}`
  payload; `ExecutionGrant` signs grants with an `{:execution_grant_v3, ...}`
  payload, so the two cannot collide. `{:error, message}` before `init!/0`.
  """
  @spec hmac(binary()) :: {:ok, String.t()} | {:error, String.t()}
  def hmac(payload) when is_binary(payload) do
    with {:ok, key} <- fetch_key() do
      {:ok, :crypto.mac(:hmac, :sha256, key, payload) |> Base.encode16(case: :lower)}
    end
  end

  @doc """
  Resolves the node key once and snapshots it (see "Boot contract"); `:ok`.
  Raises `SigningKeyError` for an invalid configured key (nothing is generated
  or stored then), for a configured key that differs from the one already in
  use, or when the initialization lock cannot be taken. Idempotent.
  """
  @spec ensure_signing_key!() :: :ok
  def ensure_signing_key! do
    configured =
      source(:grant_signing_key, fn -> Application.get_env(@app, :grant_signing_key) end)

    case init_key(@key_term, configured, @lock_retries) do
      {:ok, _key} -> :ok
      {:error, reason} -> raise SigningKeyError, message: key_error_message(reason)
    end
  end

  # Configured key if valid, else (nothing configured) a random one; stored
  # once under `term_key`, first writer wins. An invalid configured key stores
  # nothing.
  defp init_key(_term_key, configured, _retries)
       when not is_nil(configured) and
              not (is_binary(configured) and byte_size(configured) >= @min_key_bytes) do
    {:error, :invalid_configured_key}
  end

  defp init_key(term_key, configured, retries) do
    result =
      :global.trans(
        {{@init_lock, term_key}, self()},
        fn ->
          case {:persistent_term.get(term_key, nil), configured} do
            {nil, nil} -> store(term_key, :crypto.strong_rand_bytes(@min_key_bytes))
            {nil, key} -> store(term_key, key)
            {existing, nil} -> {:ok, existing}
            {existing, existing} -> {:ok, existing}
            {_existing, _other} -> {:error, :configured_key_changed}
          end
        end,
        [node()],
        retries
      )

    case result do
      :aborted -> {:error, :signing_key_lock_aborted}
      other -> other
    end
  end

  defp store(term_key, key) do
    :persistent_term.put(term_key, key)
    {:ok, key}
  end

  defp key_error_message(:invalid_configured_key),
    do: ":grant_signing_key must be a binary of at least #{@min_key_bytes} bytes"

  defp key_error_message(:configured_key_changed),
    do: ":grant_signing_key differs from the node key snapshotted by NodeMac.init!/0"

  defp key_error_message(reason), do: "cannot initialize the node key: #{inspect(reason)}"

  # Only the snapshot init!/0 took: a later change to the application env
  # cannot switch keys.
  defp fetch_key do
    case source(:node_key, fn -> :persistent_term.get(@key_term, nil) end) do
      key when is_binary(key) and byte_size(key) >= @min_key_bytes ->
        {:ok, key}

      nil ->
        {:error, "no node key: start :prismatic_osint_social_media (NodeMac.init!/0)"}

      _invalid ->
        {:error, "the node key must be a binary of at least #{@min_key_bytes} bytes"}
    end
  end

  @doc """
  True only when `mac` is the MAC of `term` under `domain` with this node's key.
  False for a missing key or token, a non-binary MAC, or any mismatch.
  """
  @spec valid?(atom(), term(), term()) :: boolean()
  def valid?(domain, term, mac) when is_atom(domain) and is_binary(mac) do
    case sign(domain, term) do
      {:ok, expected} ->
        # hash_equals/2 raises on a length mismatch; compare sizes first.
        byte_size(mac) == byte_size(expected) and :crypto.hash_equals(mac, expected)

      {:error, _reason} ->
        false
    end
  end

  def valid?(_domain, _term, _mac), do: false

  @doc """
  Generates this VM's instance token unless one exists, and returns the token
  in effect: 16 random bytes, fixed for the life of the VM, bound into every
  MAC (see the moduledoc). `Application.start/2` calls it (through
  `init_instance_token!/0`) before any child starts, and so do the Mix tasks
  that start the governance processes themselves. First writer wins: concurrent
  callers are serialized and all get the same token. `{:error, reason}` when the
  initialization lock cannot be taken; nothing is stored then.
  """
  @spec init_instance_token() :: {:ok, binary()} | {:error, term()}
  def init_instance_token,
    do: init_random(@instance_term, 16, @lock_retries, :instance_token_lock_aborted)

  @doc "`init_instance_token/0`, raising `InstanceTokenError` on failure."
  @spec init_instance_token!() :: binary()
  def init_instance_token! do
    case init_instance_token() do
      {:ok, token} ->
        token

      {:error, reason} ->
        raise InstanceTokenError,
          message: "cannot initialize the NodeMac instance token: #{inspect(reason)}"
    end
  end

  @doc """
  This VM's instance token, or an error when `init_instance_token/0` has not
  run. Never generates one lazily: signing without a token fails closed.
  """
  @spec instance_token() :: {:ok, binary()} | {:error, String.t()}
  def instance_token do
    case source(:instance_token, fn -> :persistent_term.get(@instance_term, nil) end) do
      token when is_binary(token) ->
        {:ok, token}

      _missing ->
        {:error,
         "no NodeMac instance token: start :prismatic_osint_social_media " <>
           "(NodeMac.init_instance_token/0)"}
    end
  end

  # First-writer-wins generation of `bytes` random bytes under `term_key`.
  defp init_random(term_key, bytes, retries, aborted) do
    result =
      :global.trans(
        {{@init_lock, term_key}, self()},
        fn ->
          case :persistent_term.get(term_key, nil) do
            nil ->
              token = :crypto.strong_rand_bytes(bytes)
              :persistent_term.put(term_key, token)
              {:ok, token}

            token ->
              {:ok, token}
          end
        end,
        [node()],
        retries
      )

    case result do
      {:ok, token} -> {:ok, token}
      :aborted -> {:error, aborted}
    end
  end

  ## Test seam
  #
  # A double gate, neither half based on Mix.env:
  #
  #   * compile time — `Application.compile_env(:prismatic_osint_social_media,
  #     :allow_test_overrides, false)`, set `true` only in `config/test.exs`.
  #     `NodeMac.Seam.define/2` turns it into function heads: when it is false,
  #     `source/2` is a direct read with no process-dictionary lookup and every
  #     seam entry point raises `ArgumentError`. `compile_env` is checked again
  #     at boot, so a release cannot run with a different value than it was
  #     built with;
  #   * run time — in a build where the seam exists, the same application env
  #     must still be `true` when it is used.
  #
  # With both on, a process may replace the node's key material *for itself
  # only* (`:node_key`, `:grant_signing_key`, `:instance_token`), so tests never
  # mutate the application env or `:persistent_term`.

  require PrismaticOsintSocialMedia.NodeMac.Seam
  PrismaticOsintSocialMedia.NodeMac.Seam.define(@allow_overrides, @app)

  @doc false
  # init_instance_token/0 against a scratch `:persistent_term` key, with a
  # chosen retry bound.
  @spec init_token_at(term(), non_neg_integer()) :: {:ok, binary()} | {:error, term()}
  def init_token_at(term_key, retries \\ @lock_retries) do
    ensure_overrides_allowed!()
    init_random(term_key, 16, retries, :instance_token_lock_aborted)
  end

  @doc false
  # The node-key resolution of ensure_signing_key!/0 against a scratch
  # `:persistent_term` key, for a given configured value.
  @spec init_key_at(term(), term(), non_neg_integer()) :: {:ok, binary()} | {:error, term()}
  def init_key_at(term_key, configured, retries \\ @lock_retries) do
    ensure_overrides_allowed!()
    init_key(term_key, configured, retries)
  end

  @doc false
  # The :global lock id init uses for `term_key` (tests contend on it).
  @spec init_lock(term()) :: term()
  def init_lock(term_key) do
    ensure_overrides_allowed!()
    {@init_lock, term_key}
  end

  defp payload(token, domain, term) do
    :erlang.term_to_binary(
      {:node_mac_v2, {node(), token}, domain, term},
      [:deterministic]
    )
  end
end

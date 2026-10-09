defmodule PrismaticOsintSocialMedia.NodeMacTest do
  # Key and instance token are replaced per process (NodeMac.with_overrides/2);
  # nothing here touches the application env or the VM's :persistent_term token.
  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.NodeMac

  defp with_env_key(key, fun), do: NodeMac.with_overrides([node_key: key], fun)

  test "sign/2 returns a 64-char hex MAC that valid?/3 accepts" do
    assert {:ok, mac} = NodeMac.sign(:test_domain, %{a: 1})
    assert mac =~ ~r/\A[0-9a-f]{64}\z/
    assert NodeMac.valid?(:test_domain, %{a: 1}, mac)
    refute NodeMac.valid?(:test_domain, %{a: 2}, mac)
  end

  describe "the node key" do
    test "an unusable key fails closed: sign errors, valid? is false" do
      {:ok, mac} = NodeMac.sign(:test_domain, :term)

      with_env_key("too-short", fn ->
        assert {:error, message} = NodeMac.sign(:test_domain, :term)
        assert message =~ "at least 32 bytes"
        refute NodeMac.valid?(:test_domain, :term, mac)
      end)
    end

    test "is the grant signing key: a MAC made under one key fails under another" do
      key = :crypto.strong_rand_bytes(32)
      {:ok, default_mac} = NodeMac.sign(:test_domain, :term)

      with_env_key(key, fn ->
        {:ok, keyed_mac} = NodeMac.sign(:test_domain, :term)
        refute keyed_mac == default_mac
        assert NodeMac.valid?(:test_domain, :term, keyed_mac)
        refute NodeMac.valid?(:test_domain, :term, default_mac)
      end)
    end
  end

  test "domain separation: the same term under two domains has two MACs" do
    {:ok, a} = NodeMac.sign(:authorization_context, %{id: "X"})
    {:ok, b} = NodeMac.sign(:restricted_engagement, %{id: "X"})

    refute a == b
    refute NodeMac.valid?(:restricted_engagement, %{id: "X"}, a)
  end

  describe "comparison" do
    test "a non-binary MAC is rejected, not raised on" do
      for bad <- [nil, 42, :mac, ~c"abc", %{}, {:ok, "x"}] do
        refute NodeMac.valid?(:test_domain, :term, bad)
      end
    end

    test "a MAC of the wrong length is rejected without :crypto.hash_equals raising" do
      {:ok, mac} = NodeMac.sign(:test_domain, :term)

      refute NodeMac.valid?(:test_domain, :term, "")
      refute NodeMac.valid?(:test_domain, :term, binary_part(mac, 0, 63))
      refute NodeMac.valid?(:test_domain, :term, mac <> "0")
    end

    test "a same-length mismatch is rejected" do
      {:ok, mac} = NodeMac.sign(:test_domain, :term)
      <<first, rest::binary>> = mac
      flipped = <<if(first == ?0, do: ?1, else: ?0), rest::binary>>

      refute NodeMac.valid?(:test_domain, :term, flipped)
    end
  end

  describe "same-VM serialization" do
    defp round_trip(term), do: term |> :erlang.term_to_binary() |> :erlang.binary_to_term([:safe])

    test "a context and an engagement survive term_to_binary/binary_to_term" do
      alias PrismaticOsintSocialMedia.{
        AuthorizationContext,
        RestrictedEngagement,
        RulesOfEngagement,
        TestFixtures
      }

      {:ok, roe} =
        RulesOfEngagement.new(%{
          id: "R",
          target_set: ["https://example.com/**"],
          allowed_actions: ["observe"],
          rate_limits: %{"per_minute" => 10, burst: 2},
          time_window: {~U[2026-01-01 00:00:00Z], ~U[2027-01-01 00:00:00.123456Z]}
        })

      {:ok, ctx} =
        AuthorizationContext.new(
          TestFixtures.auth(%{
            id: "A",
            authority_type: "public_information_research",
            authority_reference: "REF",
            organization: "O",
            operator: "Op",
            rules_of_engagement: roe,
            approval_chain: [%{"approver" => "Jane", recorded_at: DateTime.utc_now()}],
            data_handling_policy: %{mode: "strict", nested: %{"k" => [1, 2, nil]}}
          })
        )

      {:ok, eng} =
        %{id: "E", sponsor: "S", rules_of_engagement: roe, target_scope: ["*"]}
        |> TestFixtures.engagement()
        |> RestrictedEngagement.new()

      assert AuthorizationContext.verify_integrity(round_trip(ctx)) == :ok
      assert RestrictedEngagement.verify_integrity(round_trip(eng)) == :ok

      # The round trip is not vacuous: an edit still fails after it.
      assert AuthorizationContext.verify_integrity(round_trip(%{ctx | operator: "Mallory"})) ==
               {:error, :integrity_check_failed}
    end
  end

  describe "node-local binding" do
    test "a MAC minted on another VM instance fails closed, even under a shared key" do
      key = :crypto.strong_rand_bytes(32)

      with_env_key(key, fn ->
        {:ok, mac} = NodeMac.sign(:test_domain, :term)
        assert NodeMac.valid?(:test_domain, :term, mac)

        # Another VM configured with the same key has its own instance token.
        NodeMac.with_overrides([instance_token: :crypto.strong_rand_bytes(16)], fn ->
          refute NodeMac.valid?(:test_domain, :term, mac)
        end)

        assert NodeMac.valid?(:test_domain, :term, mac)
      end)
    end
  end

  describe "instance token initialization" do
    test "the application initialized the token before any test ran" do
      assert {:ok, token} = NodeMac.instance_token()
      assert byte_size(token) == 16
      assert NodeMac.init_instance_token() == {:ok, token}
      assert NodeMac.init_instance_token!() == token
    end

    test "without a token, signing fails closed instead of generating one" do
      NodeMac.with_overrides([instance_token: nil], fn ->
        assert {:error, message} = NodeMac.sign(:test_domain, :term)
        assert message =~ "instance token"
        refute NodeMac.valid?(:test_domain, :term, String.duplicate("0", 64))
      end)

      # The VM's own token is untouched.
      assert {:ok, _token} = NodeMac.instance_token()
    end

    test "50 concurrent first callers all get the same token" do
      # A scratch key stands in for a cleared token; the VM's token is untouched.
      scratch = {__MODULE__, :scratch_token, System.unique_integer([:positive])}

      try do
        tokens =
          1..50
          |> Enum.map(fn _ -> Task.async(fn -> NodeMac.init_token_at(scratch) end) end)
          |> Enum.map(&Task.await/1)

        assert [{:ok, token}] = Enum.uniq(tokens)
        assert :persistent_term.get(scratch) == token
      after
        :persistent_term.erase(scratch)
      end
    end

    test "MACs computed concurrently all verify" do
      macs =
        1..50
        |> Enum.map(fn i -> Task.async(fn -> {i, NodeMac.sign(:test_domain, {:term, i})} end) end)
        |> Enum.map(&Task.await/1)

      for {i, {:ok, mac}} <- macs do
        assert NodeMac.valid?(:test_domain, {:term, i}, mac)
      end

      assert length(macs) == 50
    end
  end

  describe "overrides are process-local" do
    test "another process keeps the node's key and token" do
      {:ok, node_mac} = NodeMac.sign(:test_domain, :term)

      NodeMac.with_overrides([node_key: :crypto.strong_rand_bytes(32)], fn ->
        refute NodeMac.valid?(:test_domain, :term, node_mac)

        assert Task.await(Task.async(fn -> NodeMac.valid?(:test_domain, :term, node_mac) end))
      end)

      assert NodeMac.valid?(:test_domain, :term, node_mac)
    end
  end

  describe "a failed initialization" do
    test "a held lock aborts within bounded time, returns an error, stores nothing" do
      scratch = {__MODULE__, :contended_token, System.unique_integer([:positive])}
      parent = self()

      holder =
        spawn(fn ->
          :global.trans(
            {NodeMac.init_lock(scratch), self()},
            fn ->
              send(parent, :held)

              receive do
                :release -> :ok
              end
            end,
            [node()]
          )

          send(parent, :released)
        end)

      assert_receive :held

      try do
        {micros, result} = :timer.tc(fn -> NodeMac.init_token_at(scratch, 1) end)

        assert result == {:error, :instance_token_lock_aborted}
        assert micros < 5_000_000
        assert :persistent_term.get(scratch, :absent) == :absent
      after
        send(holder, :release)
      end

      assert_receive :released
      assert {:ok, token} = NodeMac.init_token_at(scratch, 1)
      assert :persistent_term.get(scratch) == token
      :persistent_term.erase(scratch)
    end

    test "the seam is compiled into the test build" do
      assert NodeMac.overrides_compiled?()
    end
  end

  describe "the node key (owned by NodeMac)" do
    test "hmac/1 is HMAC-SHA256 hex under the node key" do
      key = :crypto.strong_rand_bytes(32)
      expected = :crypto.mac(:hmac, :sha256, key, "payload") |> Base.encode16(case: :lower)

      NodeMac.with_overrides([node_key: key], fn ->
        assert NodeMac.hmac("payload") == {:ok, expected}
      end)
    end

    test "no key at all, or an unusable one, fails closed" do
      NodeMac.with_overrides([node_key: nil], fn ->
        assert {:error, message} = NodeMac.hmac("p")
        assert message =~ "no node key"
        assert {:error, _} = NodeMac.sign(:test_domain, :term)
      end)

      for bad <- ["short", :atom, 42, String.duplicate("k", 31)] do
        NodeMac.with_overrides([node_key: bad], fn ->
          assert {:error, message} = NodeMac.hmac("p"), inspect(bad)
          assert message =~ "at least 32 bytes"
        end)
      end
    end

    test "ensure_signing_key!/0 is idempotent and keeps the key" do
      {:ok, before} = NodeMac.hmac("p")
      assert :ok = NodeMac.ensure_signing_key!()
      assert :ok = NodeMac.ensure_signing_key!()
      assert {:ok, ^before} = NodeMac.hmac("p")
    end
  end

  describe "key resolution at init" do
    defp scratch, do: {__MODULE__, :key, System.unique_integer([:positive])}

    test "an invalid configured key is an error and stores no random key" do
      for bad <- ["too-short", String.duplicate("k", 31), :atom, 42, ["k"]] do
        term = scratch()
        assert {:error, :invalid_configured_key} = NodeMac.init_key_at(term, bad)
        assert :persistent_term.get(term, :absent) == :absent, inspect(bad)
      end
    end

    test "a valid configured key is stored as is; no random key is generated" do
      term = scratch()
      key = :crypto.strong_rand_bytes(40)

      try do
        assert {:ok, ^key} = NodeMac.init_key_at(term, key)
        assert :persistent_term.get(term) == key
        # Idempotent, and nothing configured later keeps the snapshot.
        assert {:ok, ^key} = NodeMac.init_key_at(term, key)
        assert {:ok, ^key} = NodeMac.init_key_at(term, nil)
      after
        :persistent_term.erase(term)
      end
    end

    test "nothing configured generates one random 32-byte key, once" do
      term = scratch()

      try do
        assert {:ok, key} = NodeMac.init_key_at(term, nil)
        assert byte_size(key) == 32
        assert {:ok, ^key} = NodeMac.init_key_at(term, nil)
      after
        :persistent_term.erase(term)
      end
    end

    test "a configured key that differs from the snapshot is refused" do
      term = scratch()

      try do
        {:ok, first} = NodeMac.init_key_at(term, :crypto.strong_rand_bytes(32))

        assert {:error, :configured_key_changed} =
                 NodeMac.init_key_at(term, :crypto.strong_rand_bytes(32))

        assert :persistent_term.get(term) == first
      after
        :persistent_term.erase(term)
      end
    end

    test "init!/0 raises SigningKeyError for an invalid configured key" do
      for bad <- ["too-short", :atom] do
        NodeMac.with_overrides([grant_signing_key: bad], fn ->
          assert_raise NodeMac.SigningKeyError, ~r/at least 32 bytes/, fn -> NodeMac.init!() end
        end)
      end
    end

    test "a held key-init lock aborts within bounded time and stores nothing" do
      term = scratch()
      parent = self()

      holder =
        spawn(fn ->
          :global.trans(
            {NodeMac.init_lock(term), self()},
            fn ->
              send(parent, :held)

              receive do
                :release -> :ok
              end
            end,
            [node()]
          )

          send(parent, :released)
        end)

      assert_receive :held

      try do
        {micros, result} = :timer.tc(fn -> NodeMac.init_key_at(term, nil, 1) end)

        assert result == {:error, :signing_key_lock_aborted}
        assert micros < 5_000_000
        assert :persistent_term.get(term, :absent) == :absent
      after
        send(holder, :release)
      end

      assert_receive :released
    end
  end

  describe "init!/0" do
    test "is idempotent when the key and token exist" do
      {:ok, token} = NodeMac.instance_token()
      {:ok, mac} = NodeMac.sign(:test_domain, :term)

      assert :ok = NodeMac.init!()
      assert {:ok, ^token} = NodeMac.instance_token()
      assert NodeMac.valid?(:test_domain, :term, mac)
    end
  end
end

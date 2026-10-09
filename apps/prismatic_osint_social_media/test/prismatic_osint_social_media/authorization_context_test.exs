defmodule PrismaticOsintSocialMedia.AuthorizationContextTest do
  # Key material is overridden per process (NodeMac.with_overrides/2), never globally.
  use ExUnit.Case, async: true
  alias PrismaticOsintSocialMedia.{AuthorizationContext, NodeMac, RulesOfEngagement, TestFixtures}

  @base %{
    id: "AUTH-01",
    authority_type: :government_mandate,
    authority_reference: "REF-01",
    organization: "Org",
    operator: "Op"
  }

  setup do
    {:ok, roe} = RulesOfEngagement.new(%{id: "ROE-01", target_set: ["*"], allowed_actions: ["*"]})
    %{roe: roe, attrs: @base |> Map.put(:rules_of_engagement, roe) |> TestFixtures.auth()}
  end

  test "creates valid authorization context and checks validity window", %{attrs: attrs} do
    {:ok, auth} = AuthorizationContext.new(attrs)

    assert auth.id == "AUTH-01"
    assert AuthorizationContext.valid_now?(auth) == true
  end

  test "a non-map rules_of_engagement is a validation error, not a crash", %{attrs: attrs} do
    for roe <- ["ROE-01", [:not, :a, :map], 42] do
      assert {:error, errors} =
               AuthorizationContext.new(Map.put(attrs, :rules_of_engagement, roe))

      assert Enum.any?(errors, &(&1 =~ "rules_of_engagement must be a map"))
    end
  end

  test "non-map attributes are a validation error, not a crash" do
    assert {:error, [message]} = AuthorizationContext.new(id: "AUTH-01")
    assert message =~ "must be a map"
  end

  describe "validity window" do
    test "a missing window is an error, not a 30-day grant", %{attrs: attrs} do
      assert {:error, errors} = AuthorizationContext.new(Map.drop(attrs, [:valid_from]))
      assert "valid_from must be a DateTime" in errors

      assert {:error, errors} = AuthorizationContext.new(Map.drop(attrs, [:valid_until]))
      assert "valid_until must be a DateTime" in errors
    end

    test "an explicit nil is not treated as absent", %{attrs: attrs} do
      assert {:error, errors} = AuthorizationContext.new(%{attrs | valid_until: nil})
      assert "valid_until must be a DateTime" in errors

      # Also under a string key, which the `a || b` lookup fell through to a default.
      string_keyed = attrs |> Map.delete(:valid_until) |> Map.put("valid_until", nil)
      assert {:error, errors} = AuthorizationContext.new(string_keyed)
      assert "valid_until must be a DateTime" in errors
    end

    test "a window that is not DateTimes is refused", %{attrs: attrs} do
      assert {:error, errors} =
               AuthorizationContext.new(%{attrs | valid_until: "2099-01-01T00:00:00Z"})

      assert "valid_until must be a DateTime" in errors
    end

    test "a window that ends before it starts is refused", %{attrs: attrs} do
      assert {:error, ["valid_until must not precede valid_from"]} =
               AuthorizationContext.new(%{
                 attrs
                 | valid_from: attrs.valid_until,
                   valid_until: attrs.valid_from
               })
    end
  end

  describe "status" do
    test "must be one of :active, :expired, :revoked", %{attrs: attrs} do
      for bad <- [:suspended, "active", nil] do
        assert {:error, [message]} = AuthorizationContext.new(Map.put(attrs, :status, bad))
        assert message =~ "status must be one of"
      end

      for good <- [:active, :expired, :revoked] do
        assert {:ok, %{status: ^good}} = AuthorizationContext.new(Map.put(attrs, :status, good))
      end
    end
  end

  describe "integrity MAC" do
    test "is computed, verified, and never taken from the attributes", %{attrs: attrs} do
      {:ok, auth} =
        AuthorizationContext.new(Map.merge(attrs, %{integrity_mac: "x", signature_or_hash: "y"}))

      assert is_binary(auth.integrity_mac) and byte_size(auth.integrity_mac) == 64
      refute auth.integrity_mac == "x"
      assert :ok = AuthorizationContext.verify_integrity(auth)
    end

    test "any change to any field after construction fails verification", %{
      attrs: attrs,
      roe: roe
    } do
      {:ok, auth} = AuthorizationContext.new(attrs)

      mutations = %{
        id: "AUTH-02",
        authority_type: :owned_asset,
        authority_reference: "REF-02",
        organization: "Other Org",
        operator: "someone-else",
        rules_of_engagement: %{roe | target_set: ["https://evil.example/*"]},
        target_scope: ["https://other.example/*"],
        permitted_capabilities: ["*"],
        prohibited_capabilities: ["social.observe.public"],
        valid_from: DateTime.add(auth.valid_from, -86_400, :second),
        valid_until: DateTime.add(auth.valid_until, 86_400 * 365, :second),
        geographic_scope: ["CZ"],
        data_handling_policy: %{mode: "export_allowed"},
        approval_chain: [%{approver: "boss", role: nil, recorded_at: nil}],
        status: :expired
      }

      # Every field but the MAC itself has a mutation, so a field added to the
      # struct without one fails here instead of going untested.
      fields = Map.keys(auth) -- [:__struct__, :integrity_mac]
      assert Enum.sort(Map.keys(mutations)) == Enum.sort(fields)

      for {field, value} <- mutations do
        refute Map.fetch!(auth, field) == value, "mutation of #{field} is a no-op"

        assert {:error, :integrity_check_failed} =
                 AuthorizationContext.verify_integrity(Map.put(auth, field, value)),
               "changing #{field} went unnoticed"
      end

      # Nested: a change inside the rules of engagement is also covered.
      assert {:error, :integrity_check_failed} =
               AuthorizationContext.verify_integrity(%{
                 auth
                 | rules_of_engagement: %{roe | emergency_stop: true}
               })
    end

    test "a context built on another VM instance fails closed, even under a shared key", %{
      attrs: attrs
    } do
      key = :crypto.strong_rand_bytes(32)

      # Both VMs share the configured key; each has its own instance token.
      {:ok, auth} =
        NodeMac.with_overrides([node_key: key], fn -> AuthorizationContext.new(attrs) end)

      other_vm = [node_key: key, instance_token: :crypto.strong_rand_bytes(16)]

      NodeMac.with_overrides(other_vm, fn ->
        assert {:error, :integrity_check_failed} =
                 auth
                 |> :erlang.term_to_binary()
                 |> :erlang.binary_to_term([:safe])
                 |> AuthorizationContext.verify_integrity()
      end)

      # The same key and token as the minting VM still verify.
      NodeMac.with_overrides([node_key: key], fn ->
        assert :ok = AuthorizationContext.verify_integrity(auth)
      end)
    end

    test "a hand-built context, or one MACed under another key, fails verification", %{
      attrs: attrs
    } do
      {:ok, auth} = AuthorizationContext.new(attrs)

      # What anyone can compute without the key: an unkeyed digest of the fields.
      unkeyed =
        :crypto.hash(:sha256, :erlang.term_to_binary(Map.from_struct(auth)))
        |> Base.encode16(case: :lower)

      assert {:error, :integrity_check_failed} =
               AuthorizationContext.verify_integrity(%{auth | integrity_mac: unkeyed})

      assert {:error, :integrity_check_failed} =
               AuthorizationContext.verify_integrity(%{auth | integrity_mac: nil})

      {:ok, foreign} =
        NodeMac.with_overrides([node_key: :crypto.strong_rand_bytes(32)], fn ->
          AuthorizationContext.new(attrs)
        end)

      assert {:error, :integrity_check_failed} = AuthorizationContext.verify_integrity(foreign)
    end
  end

  describe "authority_type" do
    test "a string is accepted only through the explicit string-to-atom map", %{attrs: attrs} do
      for type <- AuthorizationContext.valid_authority_types() do
        assert {:ok, %{authority_type: ^type}} =
                 AuthorizationContext.new(%{attrs | authority_type: Atom.to_string(type)})
      end

      for bad <- ["self_declared", "Owned_Asset", " owned_asset", "", :self_declared, 42, nil] do
        assert {:error, [message]} = AuthorizationContext.new(%{attrs | authority_type: bad})
        assert message =~ "invalid authority_type"
      end
    end
  end

  describe "approval_chain" do
    test "string and map entries are normalized to one provenance shape", %{attrs: attrs} do
      at = ~U[2026-01-01 00:00:00Z]

      {:ok, auth} =
        AuthorizationContext.new(
          Map.put(attrs, :approval_chain, [
            "supervisor-jane",
            %{"approver" => "lead-bob", "role" => "team_lead"},
            %{approver: "dpo", recorded_at: at}
          ])
        )

      assert auth.approval_chain == [
               %{approver: "supervisor-jane", role: nil, recorded_at: nil},
               %{approver: "lead-bob", role: "team_lead", recorded_at: nil},
               %{
                 approver: "dpo",
                 role: nil,
                 recorded_at: PrismaticOsintSocialMedia.Attrs.canonical_datetime(at)
               }
             ]

      assert :ok = AuthorizationContext.verify_integrity(auth)
    end

    test "an approval claim in an entry is an unknown key, not an approval", %{attrs: attrs} do
      for entry <- [
            %{approver: "supervisor-jane", approved: true},
            %{"approver" => "supervisor-jane", "approved" => true},
            %{approver: "supervisor-jane", approved: false},
            %{approver: "supervisor-jane", approved_at: DateTime.utc_now()}
          ] do
        assert {:error, [message]} =
                 AuthorizationContext.new(Map.put(attrs, :approval_chain, [entry])),
               inspect(entry)

        assert message =~ "approval_chain[0] has unknown keys"
      end
    end

    test "malformed entries are validation errors", %{attrs: attrs} do
      for bad <- [
            "not-a-list",
            [""],
            [42],
            [%{}],
            [%{approver: ""}],
            [%{approver: 42}],
            [%{approver: "x", recorded_at: "2026-01-01"}],
            [%{approver: "x", role: :lead}],
            [%{approver: "x", signature: "forged"}],
            [{:approver, "x"}]
          ] do
        assert {:error, errors} = AuthorizationContext.new(Map.put(attrs, :approval_chain, bad))
        assert Enum.any?(errors, &(&1 =~ "approval_chain")), inspect({bad, errors})
      end
    end
  end

  describe "data_handling_policy" do
    test "a map or nil is accepted; the default is a map", %{attrs: attrs} do
      assert {:ok, %{data_handling_policy: %{mode: "strict_preservation"}}} =
               AuthorizationContext.new(attrs)

      assert {:ok, %{data_handling_policy: nil}} =
               AuthorizationContext.new(Map.put(attrs, :data_handling_policy, nil))

      policy = %{"mode" => "minimize", "retention" => %{"days" => 30, "legal_hold" => false}}

      assert {:ok, %{data_handling_policy: ^policy}} =
               AuthorizationContext.new(Map.put(attrs, :data_handling_policy, policy))
    end

    test "anything else is a validation error", %{attrs: attrs} do
      for bad <- ["strict_preservation", [:a], 42, %{fun: &Function.identity/1}, %{1 => "x"}] do
        assert {:error, errors} =
                 AuthorizationContext.new(Map.put(attrs, :data_handling_policy, bad))

        assert Enum.any?(errors, &(&1 =~ "data_handling_policy")), inspect({bad, errors})
      end

      assert {:error, _} =
               AuthorizationContext.new(Map.put(attrs, :data_handling_policy, %{pid: self()}))
    end
  end

  test "string-keyed attributes are read by key presence", %{roe: roe} do
    %{valid_from: from, valid_until: until} = TestFixtures.window()

    {:ok, auth} =
      AuthorizationContext.new(%{
        "id" => "AUTH-S",
        "authority_type" => "owned_asset",
        "authority_reference" => "REF",
        "organization" => "Org",
        "operator" => "Op",
        "rules_of_engagement" => roe,
        "valid_from" => from,
        "valid_until" => until,
        "target_scope" => ["https://a.example/"],
        "permitted_capabilities" => ["social.observe.public"]
      })

    assert auth.authority_type == :owned_asset
    assert auth.target_scope == ["https://a.example/"]
    assert auth.permitted_capabilities == ["social.observe.public"]
  end

  describe "identity and list fields are validated, never coerced" do
    # A pid, an atom, an integer, an improper list; plus an empty string.
    defp bad_lists, do: [[self()], [:atom], [42], ["a" | "b"], [""]]

    defp error_on?(result, field) do
      case result do
        {:error, errors} -> Enum.any?(errors, &String.starts_with?(&1, field))
        {:ok, _} -> false
      end
    end

    test "every list field rejects bad entries and non-lists", %{attrs: attrs} do
      for field <- [
            :target_scope,
            :permitted_capabilities,
            :prohibited_capabilities,
            :geographic_scope
          ],
          bad <- bad_lists() ++ [:not_a_list, "x"] do
        assert error_on?(
                 AuthorizationContext.new(Map.put(attrs, field, bad)),
                 Atom.to_string(field)
               ),
               "#{field}: #{inspect(bad)} accepted"
      end
    end

    test "every identity field must be a non-empty string", %{attrs: attrs} do
      for field <- [:id, :authority_reference, :organization, :operator],
          bad <- [nil, "", :id, 42, self(), ~c"id"] do
        assert error_on?(AuthorizationContext.new(Map.put(attrs, field, bad)), "#{field} "),
               "#{field}: #{inspect(bad)} accepted"
      end
    end

    test "valid strings are kept exactly as given", %{attrs: attrs} do
      given = %{
        id: "given-id ÄÖ",
        authority_reference: "  REF/2026-001 ",
        organization: "Org, s.r.o.",
        operator: "op@example",
        target_scope: ["https://Example.com/A/*", "10.0.0.1"],
        permitted_capabilities: ["social.observe.public", "*"],
        prohibited_capabilities: ["social.interact.message"],
        geographic_scope: ["CZ", "SK"]
      }

      assert {:ok, record} = AuthorizationContext.new(Map.merge(attrs, given))
      assert :ok = AuthorizationContext.verify_integrity(record)

      for {field, value} <- given do
        assert Map.fetch!(record, field) === value, "#{field} was not preserved"
      end
    end
  end

  describe "every MACed field is validated" do
    test "a pid in any input field is rejected, not MACed", %{attrs: attrs} do
      fields = AuthorizationContext.__struct__() |> Map.from_struct() |> Map.keys()
      # integrity_mac is computed and never read from the attributes.
      input_fields = fields -- [:integrity_mac]
      assert Enum.sort(input_fields) == Enum.sort(AuthorizationContext.field_sources().inputs)

      for field <- input_fields do
        assert {:error, errors} = AuthorizationContext.new(Map.put(attrs, field, self())),
               "a pid in #{field} was accepted"

        assert Enum.any?(errors, &(&1 =~ Atom.to_string(field))),
               "#{field}: #{inspect(errors)}"
      end

      assert {:ok, record} = AuthorizationContext.new(Map.put(attrs, :integrity_mac, self()))
      assert :ok = AuthorizationContext.verify_integrity(record)
    end
  end

  test "an improper list inside data_handling_policy is an error, not a crash", %{attrs: attrs} do
    assert {:error, [message]} =
             AuthorizationContext.new(Map.put(attrs, :data_handling_policy, %{l: [1 | 2]}))

    assert message =~ "data_handling_policy"
  end

  describe "an embedded %RulesOfEngagement{} is re-validated" do
    test "a hand-built, edited or pid-holding RoE struct is rejected", %{attrs: attrs, roe: roe} do
      for bad <- [
            %RulesOfEngagement{id: "R", target_set: [:atom], allowed_actions: []},
            %RulesOfEngagement{id: nil, target_set: ["x.com"], allowed_actions: ["a"]},
            %{roe | target_set: ["https://a.com/**/admin"]},
            %{roe | allowed_actions: [:observe]},
            %{roe | rate_limits: %{burst: -1}},
            %{roe | emergency_stop: "no"},
            %{roe | target_set: [self()]},
            %{roe | rate_limits: %{burst: self()}},
            %{roe | allowed_data: [fn -> :x end]}
          ] do
        assert {:error, [message]} =
                 AuthorizationContext.new(Map.put(attrs, :rules_of_engagement, bad)),
               inspect(bad)

        assert message =~ "invalid rules_of_engagement:"
      end
    end

    test "a valid struct is embedded as rebuilt by RulesOfEngagement.new/1", %{
      attrs: attrs,
      roe: roe
    } do
      edited = roe |> Map.put(:target_set, ["x.example"]) |> Map.put(:smuggled, self())

      assert {:ok, record} =
               AuthorizationContext.new(Map.put(attrs, :rules_of_engagement, edited))

      assert record.rules_of_engagement.target_set == ["x.example"]
      refute Map.has_key?(record.rules_of_engagement, :smuggled)

      assert {:ok, record.rules_of_engagement} ==
               RulesOfEngagement.new(Map.from_struct(roe) |> Map.put(:target_set, ["x.example"]))
    end

    test "another struct is not a RoE", %{attrs: attrs} do
      for other <- [URI.parse("https://x"), ~U[2026-01-01 00:00:00Z]] do
        assert {:error, [message]} =
                 AuthorizationContext.new(Map.put(attrs, :rules_of_engagement, other))

        assert message =~ "rules_of_engagement must be a map or %RulesOfEngagement{}"
      end
    end
  end

  test "every field is read once: the struct holds exactly the validated inputs", %{roe: roe} do
    %{valid_from: from, valid_until: until} = TestFixtures.window()

    input = %{
      "id" => "AUTH-S",
      "authority_type" => "owned_asset",
      "authority_reference" => "REF",
      "organization" => "Org",
      "operator" => "Op",
      "rules_of_engagement" => roe,
      "target_scope" => ["a.example"],
      "permitted_capabilities" => ["social.observe.public"],
      "prohibited_capabilities" => ["social.interact.message"],
      "valid_from" => from,
      "valid_until" => until,
      "geographic_scope" => ["CZ"],
      "data_handling_policy" => %{"mode" => "minimize"},
      "approval_chain" => ["Jane"],
      "status" => :active,
      # An atom key wins over its string form, in validation and in the struct.
      :operator => "Atom-Op"
    }

    assert {:ok, ctx} = AuthorizationContext.new(input)

    assert Map.drop(Map.from_struct(ctx), [:integrity_mac]) == %{
             id: "AUTH-S",
             authority_type: :owned_asset,
             authority_reference: "REF",
             organization: "Org",
             operator: "Atom-Op",
             rules_of_engagement: roe,
             target_scope: ["a.example"],
             permitted_capabilities: ["social.observe.public"],
             prohibited_capabilities: ["social.interact.message"],
             valid_from: from,
             valid_until: until,
             geographic_scope: ["CZ"],
             data_handling_policy: %{"mode" => "minimize"},
             approval_chain: [%{approver: "Jane", role: nil, recorded_at: nil}],
             status: :active
           }

    # Absent optional fields take the one default that was also validated.
    assert {:ok, defaults} =
             AuthorizationContext.new(
               Map.drop(input, [
                 "geographic_scope",
                 "data_handling_policy",
                 "approval_chain",
                 "status"
               ])
             )

    assert defaults.geographic_scope == ["*"]
    assert defaults.data_handling_policy == %{mode: "strict_preservation"}
    assert defaults.approval_chain == []
    assert defaults.status == :active
  end

  describe "valid_now?/2 trusts only an authentic context" do
    test "an edited or hand-built context is never valid", %{attrs: attrs, roe: roe} do
      {:ok, auth} = AuthorizationContext.new(attrs)
      assert AuthorizationContext.valid_now?(auth)

      refute AuthorizationContext.valid_now?(%{auth | target_scope: ["https://evil/*"]})
      refute AuthorizationContext.valid_now?(%{auth | integrity_mac: nil})

      hand_built = %AuthorizationContext{
        id: "X",
        authority_type: :owned_asset,
        authority_reference: "R",
        organization: "O",
        operator: "Op",
        rules_of_engagement: roe,
        target_scope: ["*"],
        valid_from: auth.valid_from,
        valid_until: auth.valid_until
      }

      refute AuthorizationContext.valid_now?(hand_built)
    end
  end

  describe "MAC canonicalization" do
    test "the same instant at different precisions yields one MAC", %{attrs: attrs, roe: roe} do
      coarse = %{
        attrs
        | valid_from: ~U[2026-01-01 00:00:00Z],
          valid_until: ~U[2027-01-01 00:00:00Z]
      }

      fine = %{
        attrs
        | valid_from: ~U[2026-01-01 00:00:00.000000Z],
          valid_until: ~U[2027-01-01 00:00:00.000Z]
      }

      chain = fn at -> [%{approver: "dpo", recorded_at: at}] end
      window = fn from, until -> Map.from_struct(%{roe | time_window: {from, until}}) end

      {:ok, a} =
        coarse
        |> Map.put(:approval_chain, chain.(~U[2026-03-01 12:00:00Z]))
        |> Map.put(
          :rules_of_engagement,
          window.(~U[2026-01-01 00:00:00Z], ~U[2026-06-01 00:00:00.0Z])
        )
        |> AuthorizationContext.new()

      {:ok, b} =
        fine
        |> Map.put(:approval_chain, chain.(~U[2026-03-01 12:00:00.000000Z]))
        |> Map.put(
          :rules_of_engagement,
          window.(~U[2026-01-01 00:00:00.000Z], ~U[2026-06-01 00:00:00Z])
        )
        |> AuthorizationContext.new()

      assert a.integrity_mac == b.integrity_mac
      assert a.valid_from.microsecond == {0, 6}
      assert a.valid_from.time_zone == "Etc/UTC"
    end

    test "a float anywhere in data_handling_policy is rejected", %{attrs: attrs} do
      for bad <- [%{ratio: 0.5}, %{zero: -0.0}, %{zero: 0.0}, %{nested: %{"l" => [1, 2.0]}}] do
        assert {:error, [message]} =
                 AuthorizationContext.new(Map.put(attrs, :data_handling_policy, bad)),
               inspect(bad)

        assert message =~ "data_handling_policy must hold only atom/string keys and plain data"
      end
    end
  end

  test "an approval entry with a key in both atom and string form is an error", %{attrs: attrs} do
    for entry <- [
          %{:approver => "a", "approver" => "b"},
          %{:approver => "a", :role => "x", "role" => "y"},
          %{"approver" => "a", :role => "x", "role" => "x"},
          %{:approver => "a", :recorded_at => nil, "recorded_at" => DateTime.utc_now()}
        ] do
      assert {:error, [message]} =
               AuthorizationContext.new(Map.put(attrs, :approval_chain, [entry])),
             inspect(entry)

      assert message =~ "approval_chain[0] has duplicate keys"
    end
  end

  describe "fields and target_scope" do
    test "the fields new/1 reads plus the computed ones are exactly the struct's" do
      %{inputs: inputs, computed: computed} = AuthorizationContext.field_sources()
      struct_keys = Map.keys(AuthorizationContext.__struct__()) -- [:__struct__]

      assert Enum.sort(inputs ++ computed) == Enum.sort(struct_keys)
      assert computed == [:integrity_mac]
    end

    test "target_scope is required and must not be empty; [\"*\"] admits all", %{attrs: attrs} do
      assert {:error, ["target_scope cannot be empty"]} =
               AuthorizationContext.new(%{attrs | target_scope: []})

      assert {:error, ["target_scope cannot be empty"]} =
               AuthorizationContext.new(Map.delete(attrs, :target_scope))

      assert {:ok, %{target_scope: ["*"]}} =
               AuthorizationContext.new(%{attrs | target_scope: ["*"]})

      # The struct cannot be built without one either.
      assert_raise ArgumentError, ~r/target_scope/, fn ->
        struct!(AuthorizationContext, Map.delete(attrs, :target_scope))
      end
    end
  end

  describe "valid_now?/2 bounds and statuses" do
    test "both ends of [valid_from, valid_until] are inclusive", %{attrs: attrs} do
      {:ok, ctx} = AuthorizationContext.new(attrs)

      assert AuthorizationContext.valid_now?(ctx, ctx.valid_from)
      assert AuthorizationContext.valid_now?(ctx, ctx.valid_until)
      refute AuthorizationContext.valid_now?(ctx, DateTime.add(ctx.valid_from, -1, :microsecond))
      refute AuthorizationContext.valid_now?(ctx, DateTime.add(ctx.valid_until, 1, :microsecond))
      refute AuthorizationContext.valid_now?(ctx, DateTime.add(ctx.valid_from, -3600, :second))
      refute AuthorizationContext.valid_now?(ctx, DateTime.add(ctx.valid_until, 3600, :second))
    end

    test "a non-active status is never valid, even with a valid MAC in the window", %{
      attrs: attrs
    } do
      for status <- [:expired, :revoked] do
        {:ok, ctx} = AuthorizationContext.new(Map.put(attrs, :status, status))
        assert :ok = AuthorizationContext.verify_integrity(ctx)
        refute AuthorizationContext.valid_now?(ctx), "#{status} was valid"
      end
    end
  end

  describe "permitted and prohibited capabilities" do
    test "a capability named in both lists is rejected", %{attrs: attrs} do
      assert {:error, [message]} =
               attrs
               |> Map.put(:permitted_capabilities, ["social.observe.public", "social.search"])
               |> Map.put(:prohibited_capabilities, ["social.search", "social.analyze"])
               |> AuthorizationContext.new()

      assert message ==
               ~s(permitted_capabilities and prohibited_capabilities both name ["social.search"])
    end

    test "a capability the taxonomy does not know is rejected, not silently ignored",
         %{attrs: attrs} do
      # a typo in a prohibition would otherwise prohibit nothing
      assert {:error, [message]} =
               attrs
               |> Map.put(:permitted_capabilities, ["*"])
               |> Map.put(:prohibited_capabilities, ["social.interact.mesage"])
               |> AuthorizationContext.new()

      assert message ==
               ~s(prohibited_capabilities names unknown capabilities ["social.interact.mesage"])

      assert {:error, [_]} =
               attrs
               |> Map.put(:permitted_capabilities, ["social.observe.pubic"])
               |> AuthorizationContext.new()
    end

    test "\"*\" permitted with specific prohibitions is allowed", %{attrs: attrs} do
      assert {:ok, ctx} =
               attrs
               |> Map.put(:permitted_capabilities, ["*"])
               |> Map.put(:prohibited_capabilities, ["social.interact.message"])
               |> AuthorizationContext.new()

      assert ctx.permitted_capabilities == ["*"]
      assert ctx.prohibited_capabilities == ["social.interact.message"]
    end
  end

  test "without a node key the MAC cannot be computed and no context is issued", %{
    attrs: attrs
  } do
    NodeMac.with_overrides([node_key: nil], fn ->
      assert {:error, [message]} = AuthorizationContext.new(attrs)
      assert message =~ ~r/^cannot compute integrity_mac: /
    end)
  end

  describe "approval_chain normalization is all or nothing" do
    test "one invalid entry yields no chain, only errors in index order" do
      assert {:error, ["approval_chain[1] " <> _, "approval_chain[3] " <> _]} =
               AuthorizationContext.normalize_approval_chain([
                 "jane",
                 42,
                 "bob",
                 %{approved: true}
               ])

      assert {:error, ["approval_chain must be a list"]} =
               AuthorizationContext.normalize_approval_chain(:nope)
    end

    test "a valid chain is returned whole", %{attrs: attrs} do
      assert {:ok, [%{approver: "jane"}, %{approver: "bob", role: "dpo"}]} =
               AuthorizationContext.normalize_approval_chain([
                 "jane",
                 %{approver: "bob", role: "dpo"}
               ])

      assert {:error, errors} =
               AuthorizationContext.new(Map.put(attrs, :approval_chain, ["jane", 42]))

      assert Enum.filter(errors, &String.starts_with?(&1, "approval_chain")) == [
               "approval_chain[1] must be an approver string or a map, got: 42"
             ]
    end
  end

  describe "a total prohibition" do
    test ~s(prohibited ["*"] with any permitted capability is rejected), %{attrs: attrs} do
      for permitted <- [["social.observe.public"], ["*"]] do
        assert {:error, [message]} =
                 attrs
                 |> Map.put(:permitted_capabilities, permitted)
                 |> Map.put(:prohibited_capabilities, ["*"])
                 |> AuthorizationContext.new()

        assert message ==
                 ~s(prohibited_capabilities ["*"] excludes everything, so ) <>
                   "permitted_capabilities must be empty, got: #{inspect(permitted)}"
      end
    end

    test ~s(prohibited ["*"] with nothing permitted is accepted), %{attrs: attrs} do
      assert {:ok, ctx} =
               attrs
               |> Map.put(:permitted_capabilities, [])
               |> Map.put(:prohibited_capabilities, ["*"])
               |> AuthorizationContext.new()

      assert ctx.permitted_capabilities == []
    end
  end
end

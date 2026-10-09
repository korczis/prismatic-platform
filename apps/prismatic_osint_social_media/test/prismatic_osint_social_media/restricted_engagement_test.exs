defmodule PrismaticOsintSocialMedia.RestrictedEngagementTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSocialMedia.{RestrictedEngagement, RulesOfEngagement, TestFixtures}

  setup do
    {:ok, roe} = RulesOfEngagement.new(%{id: "R", target_set: ["*"], allowed_actions: ["*"]})

    attrs =
      TestFixtures.engagement(%{
        id: "ENG-01",
        authority_tier: :a5_authorized_live_security_assessment,
        sponsor: "Cyber Unit",
        rules_of_engagement: roe,
        target_scope: ["https://example.com/*"]
      })

    %{roe: roe, attrs: attrs}
  end

  test "creates restricted engagement manifest with a verified integrity MAC", %{attrs: attrs} do
    {:ok, eng} = RestrictedEngagement.new(Map.put(attrs, :integrity_hash, "caller-chosen"))

    assert byte_size(eng.integrity_mac) == 64
    assert :ok = RestrictedEngagement.verify_integrity(eng)
    assert RestrictedEngagement.active_now?(eng) == true
  end

  test "a capability grant or denial the taxonomy does not know is rejected", %{attrs: attrs} do
    # lists match by exact name: a typo in a denial would deny nothing
    assert {:error, errors} =
             attrs
             |> Map.put(:capability_grants, ["*"])
             |> Map.put(:capability_denials, ["social.interact.mesage"])
             |> RestrictedEngagement.new()

    assert ~s(capability_denials names unknown capabilities ["social.interact.mesage"]) in errors

    assert {:error, errors} =
             RestrictedEngagement.new(
               Map.put(attrs, :capability_grants, ["social.observe.pubic"])
             )

    assert Enum.any?(errors, &String.starts_with?(&1, "capability_grants names unknown"))
  end

  test "a missing or nil window is an error, not a 30-day default", %{attrs: attrs} do
    assert {:error, errors} = RestrictedEngagement.new(Map.drop(attrs, [:start_at, :expires_at]))
    assert "start_at must be a DateTime" in errors
    assert "expires_at must be a DateTime" in errors

    assert {:error, errors} = RestrictedEngagement.new(%{attrs | expires_at: nil})
    assert "expires_at must be a DateTime" in errors
  end

  test "status must be a known status", %{attrs: attrs} do
    assert {:error, [message]} = RestrictedEngagement.new(Map.put(attrs, :status, :paused))
    assert message =~ "status must be one of"
  end

  test "capability grants default to none", %{attrs: attrs} do
    {:ok, eng} = RestrictedEngagement.new(Map.delete(attrs, :capability_grants))
    assert eng.capability_grants == []
  end

  test "tampering with any field fails verification", %{attrs: attrs, roe: roe} do
    {:ok, eng} = RestrictedEngagement.new(attrs)

    mutations = %{
      id: "ENG-02",
      authority_tier: :a7_special_engagement,
      sponsor: "Someone",
      rules_of_engagement: %{roe | target_set: ["https://evil.example/*"]},
      target_scope: ["*"],
      operator_group: ["mallory"],
      capability_grants: ["security.auth.assess"],
      capability_denials: ["social.observe.public"],
      legal_references: ["forged-warrant"],
      approved_identifiers: ["@victim"],
      approved_infrastructure: ["10.0.0.0/8"],
      start_at: DateTime.add(eng.start_at, -86_400, :second),
      expires_at: DateTime.add(eng.expires_at, 86_400, :second),
      review_at: DateTime.add(eng.expires_at, 86_400, :second),
      emergency_contact: "nobody",
      evidence_policy: "discard",
      audit_policy: "none",
      status: :suspended
    }

    # Every field but the MAC itself has a mutation, so a field added to the
    # struct without one fails here instead of going untested.
    fields = Map.keys(eng) -- [:__struct__, :integrity_mac]
    assert Enum.sort(Map.keys(mutations)) == Enum.sort(fields)

    for {field, value} <- mutations do
      refute Map.fetch!(eng, field) == value, "mutation of #{field} is a no-op"

      assert {:error, :integrity_check_failed} =
               RestrictedEngagement.verify_integrity(Map.put(eng, field, value)),
             "changing #{field} went unnoticed"
    end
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
            :operator_group,
            :capability_grants,
            :capability_denials,
            :legal_references,
            :approved_identifiers,
            :approved_infrastructure
          ],
          bad <- bad_lists() ++ [:not_a_list, "x"] do
        assert error_on?(
                 RestrictedEngagement.new(Map.put(attrs, field, bad)),
                 Atom.to_string(field)
               ),
               "#{field}: #{inspect(bad)} accepted"
      end
    end

    test "every identity field must be a non-empty string", %{attrs: attrs} do
      for field <- [:id, :sponsor], bad <- [nil, "", :id, 42, self(), ~c"id"] do
        assert error_on?(RestrictedEngagement.new(Map.put(attrs, field, bad)), "#{field} "),
               "#{field}: #{inspect(bad)} accepted"
      end
    end

    test "valid strings are kept exactly as given", %{attrs: attrs} do
      given = %{
        id: "given-id ÄÖ",
        sponsor: "  Cyber Unit / CZ ",
        emergency_contact: "soc@example, +420 000",
        target_scope: ["https://Example.com/A/*", "10.0.0.1"],
        operator_group: ["op-1", "Op 2"],
        capability_grants: ["*"],
        capability_denials: ["social.interact.message"],
        legal_references: ["§ 7 odst. 1"],
        approved_identifiers: [],
        approved_infrastructure: []
      }

      assert {:ok, record} = RestrictedEngagement.new(Map.merge(attrs, given))
      assert :ok = RestrictedEngagement.verify_integrity(record)

      for {field, value} <- given do
        assert Map.fetch!(record, field) === value, "#{field} was not preserved"
      end
    end
  end

  describe "every MACed field is validated" do
    test "a pid in any input field is rejected, not MACed", %{attrs: attrs} do
      fields = RestrictedEngagement.__struct__() |> Map.from_struct() |> Map.keys()
      # integrity_mac is computed and never read from the attributes.
      input_fields = fields -- [:integrity_mac]
      assert Enum.sort(input_fields) == Enum.sort(RestrictedEngagement.field_sources().inputs)

      for field <- input_fields do
        assert {:error, errors} = RestrictedEngagement.new(Map.put(attrs, field, self())),
               "a pid in #{field} was accepted"

        assert Enum.any?(errors, &(&1 =~ Atom.to_string(field))),
               "#{field}: #{inspect(errors)}"
      end

      assert {:ok, record} = RestrictedEngagement.new(Map.put(attrs, :integrity_mac, self()))
      assert :ok = RestrictedEngagement.verify_integrity(record)
    end
  end

  describe "tier, review, contact and policies" do
    test "authority_tier is an A0..A7 atom or its string form", %{attrs: attrs} do
      for tier <- RestrictedEngagement.authority_tiers() do
        assert {:ok, %{authority_tier: ^tier}} =
                 RestrictedEngagement.new(%{attrs | authority_tier: tier})

        assert {:ok, %{authority_tier: ^tier}} =
                 RestrictedEngagement.new(%{attrs | authority_tier: Atom.to_string(tier)})
      end

      assert {:ok, %{authority_tier: :a1_authenticated_research}} =
               RestrictedEngagement.new(Map.delete(attrs, :authority_tier))

      for bad <- [:a8_unlimited, "A5", "a9_#{System.unique_integer()}", nil, 5, self()] do
        assert {:error, [message]} = RestrictedEngagement.new(%{attrs | authority_tier: bad})
        assert message =~ "authority_tier must be one of"
      end
    end

    test "review_at is nil or a DateTime", %{attrs: attrs} do
      at = DateTime.add(attrs.start_at, 60, :second)
      assert {:ok, %{review_at: ^at}} = RestrictedEngagement.new(Map.put(attrs, :review_at, at))

      for bad <- ["2026-01-01", ~N[2026-01-01 00:00:00], ~D[2026-01-01], 0, self()] do
        assert {:error, [message]} = RestrictedEngagement.new(Map.put(attrs, :review_at, bad))
        assert message =~ "review_at must be nil or a DateTime"
      end
    end

    test "emergency_contact is nil or a non-empty string", %{attrs: attrs} do
      assert {:ok, %{emergency_contact: "soc@example"}} =
               RestrictedEngagement.new(Map.put(attrs, :emergency_contact, "soc@example"))

      for bad <- ["", :soc, 112, ["soc"], self()] do
        assert {:error, [message]} =
                 RestrictedEngagement.new(Map.put(attrs, :emergency_contact, bad))

        assert message =~ "emergency_contact must be nil or a non-empty string"
      end
    end

    test "evidence_policy and audit_policy are nil or plain maps", %{attrs: attrs} do
      assert {:ok, eng} = RestrictedEngagement.new(attrs)
      assert eng.evidence_policy == %{mode: "tamper_evident_preservation"}
      assert eng.audit_policy == %{mode: "strict_tamper_evident"}

      for field <- [:evidence_policy, :audit_policy] do
        policy = %{"mode" => "custom", retention: %{"days" => 30, tags: ["a", :b, nil]}}

        assert {:ok, %{^field => ^policy}} =
                 RestrictedEngagement.new(Map.put(attrs, field, policy))

        assert {:ok, %{^field => nil}} = RestrictedEngagement.new(Map.put(attrs, field, nil))

        for bad <- [
              "tamper_evident_preservation",
              [mode: "x"],
              %{mode: self()},
              %{mode: &Function.identity/1},
              %{at: DateTime.utc_now()},
              %{{:k} => 1},
              %{list: ["a" | "b"]},
              %{t: {1, 2}},
              URI.parse("https://x")
            ] do
          assert {:error, [message]} = RestrictedEngagement.new(Map.put(attrs, field, bad)),
                 "#{field}: #{inspect(bad)} accepted"

          assert message =~ Atom.to_string(field)
        end
      end
    end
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
                 RestrictedEngagement.new(Map.put(attrs, :rules_of_engagement, bad)),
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
               RestrictedEngagement.new(Map.put(attrs, :rules_of_engagement, edited))

      assert record.rules_of_engagement.target_set == ["x.example"]
      refute Map.has_key?(record.rules_of_engagement, :smuggled)

      assert {:ok, record.rules_of_engagement} ==
               RulesOfEngagement.new(Map.from_struct(roe) |> Map.put(:target_set, ["x.example"]))
    end

    test "another struct is not a RoE", %{attrs: attrs} do
      for other <- [URI.parse("https://x"), ~U[2026-01-01 00:00:00Z]] do
        assert {:error, [message]} =
                 RestrictedEngagement.new(Map.put(attrs, :rules_of_engagement, other))

        assert message =~ "rules_of_engagement must be a map or %RulesOfEngagement{}"
      end
    end
  end

  test "every field is read once: the struct holds exactly the validated inputs", %{roe: roe} do
    %{start_at: start_at, expires_at: expires_at} = TestFixtures.engagement(%{})
    review_at = DateTime.add(expires_at, -60, :second)

    input = %{
      "id" => "ENG-S",
      "authority_tier" => "a3_defensive_security_testing",
      "sponsor" => "Sponsor",
      "rules_of_engagement" => roe,
      "target_scope" => ["a.example"],
      "operator_group" => ["op"],
      "capability_grants" => ["*"],
      "capability_denials" => ["social.interact.message"],
      "legal_references" => ["ref"],
      "approved_identifiers" => [],
      "approved_infrastructure" => [],
      "start_at" => start_at,
      "expires_at" => expires_at,
      "review_at" => review_at,
      "emergency_contact" => "soc",
      "evidence_policy" => %{"mode" => "keep"},
      "audit_policy" => nil,
      "status" => :active,
      :sponsor => "Atom-Sponsor"
    }

    assert {:ok, eng} = RestrictedEngagement.new(input)

    assert Map.drop(Map.from_struct(eng), [:integrity_mac]) == %{
             id: "ENG-S",
             authority_tier: :a3_defensive_security_testing,
             sponsor: "Atom-Sponsor",
             rules_of_engagement: roe,
             target_scope: ["a.example"],
             operator_group: ["op"],
             capability_grants: ["*"],
             capability_denials: ["social.interact.message"],
             legal_references: ["ref"],
             approved_identifiers: [],
             approved_infrastructure: [],
             start_at: start_at,
             expires_at: expires_at,
             review_at: review_at,
             emergency_contact: "soc",
             evidence_policy: %{"mode" => "keep"},
             audit_policy: nil,
             status: :active
           }
  end

  describe "active_now?/2 trusts only an authentic engagement" do
    test "an edited or hand-built engagement is never active", %{attrs: attrs, roe: roe} do
      {:ok, eng} = RestrictedEngagement.new(attrs)
      assert RestrictedEngagement.active_now?(eng)

      refute RestrictedEngagement.active_now?(%{eng | capability_grants: ["other.capability"]})
      refute RestrictedEngagement.active_now?(%{eng | integrity_mac: nil})

      hand_built = %RestrictedEngagement{
        id: "X",
        authority_tier: :a7_special_engagement,
        sponsor: "S",
        rules_of_engagement: roe,
        target_scope: ["*"],
        start_at: eng.start_at,
        expires_at: eng.expires_at
      }

      refute RestrictedEngagement.active_now?(hand_built)
    end
  end

  describe "MAC canonicalization" do
    test "the same instant at different precisions yields one MAC", %{attrs: attrs} do
      build = fn start_at, expires_at, review_at ->
        {:ok, eng} =
          RestrictedEngagement.new(
            %{
              attrs
              | start_at: start_at,
                expires_at: expires_at
            }
            |> Map.put(:review_at, review_at)
          )

        eng
      end

      a = build.(~U[2026-01-01 00:00:00Z], ~U[2027-01-01 00:00:00Z], ~U[2026-06-01 00:00:00Z])

      b =
        build.(
          ~U[2026-01-01 00:00:00.000000Z],
          ~U[2027-01-01 00:00:00.000Z],
          ~U[2026-06-01 00:00:00.0Z]
        )

      assert a.integrity_mac == b.integrity_mac
      assert a.review_at.microsecond == {0, 6}
    end

    test "a float in evidence_policy or audit_policy is rejected", %{attrs: attrs} do
      for field <- [:evidence_policy, :audit_policy],
          bad <- [%{ratio: 0.5}, %{zero: -0.0}, %{list: [1, 1.0]}] do
        assert {:error, [message]} = RestrictedEngagement.new(Map.put(attrs, field, bad)),
               "#{field}: #{inspect(bad)}"

        assert message =~ "#{field} must hold only atom/string keys and plain data"
      end
    end
  end

  describe "verification is node-local and key-bound" do
    alias PrismaticOsintSocialMedia.NodeMac

    test "an engagement built on another VM instance fails, even under a shared key", %{
      attrs: attrs
    } do
      key = :crypto.strong_rand_bytes(32)

      {:ok, eng} =
        NodeMac.with_overrides([node_key: key], fn -> RestrictedEngagement.new(attrs) end)

      other_vm = [node_key: key, instance_token: :crypto.strong_rand_bytes(16)]

      NodeMac.with_overrides(other_vm, fn ->
        assert {:error, :integrity_check_failed} =
                 eng
                 |> :erlang.term_to_binary()
                 |> :erlang.binary_to_term([:safe])
                 |> RestrictedEngagement.verify_integrity()

        refute RestrictedEngagement.active_now?(eng)
      end)

      NodeMac.with_overrides([node_key: key], fn ->
        assert :ok = RestrictedEngagement.verify_integrity(eng)
      end)
    end

    test "one MACed under another key, or with an unkeyed digest, fails", %{attrs: attrs} do
      {:ok, eng} = RestrictedEngagement.new(attrs)

      unkeyed =
        :crypto.hash(:sha256, :erlang.term_to_binary(Map.from_struct(eng)))
        |> Base.encode16(case: :lower)

      assert {:error, :integrity_check_failed} =
               RestrictedEngagement.verify_integrity(%{eng | integrity_mac: unkeyed})

      {:ok, foreign} =
        NodeMac.with_overrides([node_key: :crypto.strong_rand_bytes(32)], fn ->
          RestrictedEngagement.new(attrs)
        end)

      assert {:error, :integrity_check_failed} = RestrictedEngagement.verify_integrity(foreign)
      refute RestrictedEngagement.active_now?(foreign)
    end
  end

  describe "fields, window, scope and the remaining error branches" do
    test "the fields new/1 reads plus the computed ones are exactly the struct's" do
      %{inputs: inputs, computed: computed} = RestrictedEngagement.field_sources()
      struct_keys = Map.keys(RestrictedEngagement.__struct__()) -- [:__struct__]

      assert Enum.sort(inputs ++ computed) == Enum.sort(struct_keys)
      assert computed == [:integrity_mac]
      assert inputs -- computed == inputs
    end

    test "an inverted window is rejected", %{attrs: attrs} do
      assert {:error, ["expires_at must not precede start_at"]} =
               RestrictedEngagement.new(%{
                 attrs
                 | start_at: attrs.expires_at,
                   expires_at: attrs.start_at
               })
    end

    test "an empty or missing target_scope is rejected", %{attrs: attrs} do
      assert {:error, ["target_scope cannot be empty"]} =
               RestrictedEngagement.new(%{attrs | target_scope: []})

      assert {:error, ["target_scope cannot be empty"]} =
               RestrictedEngagement.new(Map.delete(attrs, :target_scope))

      assert {:error, [~s(target_scope must be a list, got: "https://example.com/*")]} =
               RestrictedEngagement.new(%{attrs | target_scope: "https://example.com/*"})

      pid = self()

      for bad <- [[:a], ["ok" | "improper"], [""], [pid]] do
        expected = "target_scope entries must be non-empty strings, got: #{inspect(bad)}"

        assert {:error, [^expected]} = RestrictedEngagement.new(%{attrs | target_scope: bad}),
               inspect(bad)
      end

      assert {:ok, %{target_scope: ["*"]}} =
               RestrictedEngagement.new(%{attrs | target_scope: ["*"]})
    end

    test "review_at alone is canonicalized: equal instants give equal MACs", %{attrs: attrs} do
      # One instant inside the window, at second precision and at microsecond.
      coarse = attrs.start_at |> DateTime.add(60, :second) |> DateTime.truncate(:second)
      fine = %{coarse | microsecond: {0, 6}}
      later = DateTime.add(coarse, 1_000, :microsecond)
      assert coarse.microsecond == {0, 0}

      {:ok, a} = RestrictedEngagement.new(Map.put(attrs, :review_at, coarse))
      {:ok, b} = RestrictedEngagement.new(Map.put(attrs, :review_at, fine))
      {:ok, c} = RestrictedEngagement.new(Map.put(attrs, :review_at, later))

      assert a.integrity_mac == b.integrity_mac
      refute a.integrity_mac == c.integrity_mac
      assert a.review_at.microsecond == {0, 6}
    end

    test "missing id, sponsor or rules_of_engagement are named", %{attrs: attrs} do
      assert {:error, ["id is required"]} = RestrictedEngagement.new(Map.delete(attrs, :id))

      assert {:error, ["sponsor is required"]} =
               RestrictedEngagement.new(Map.delete(attrs, :sponsor))

      assert {:error, ["rules_of_engagement is required"]} =
               RestrictedEngagement.new(Map.delete(attrs, :rules_of_engagement))
    end

    test "non-map attributes are an error, not a crash" do
      for bad <- [nil, :eng, "eng", [id: "E"], 42] do
        assert {:error, [message]} = RestrictedEngagement.new(bad)
        assert message =~ "restricted engagement attributes must be a map"
      end
    end

    test "without a node key the MAC cannot be computed and new/1 errors", %{attrs: attrs} do
      PrismaticOsintSocialMedia.NodeMac.with_overrides([node_key: nil], fn ->
        assert {:error, [message]} = RestrictedEngagement.new(attrs)
        assert message =~ "cannot compute integrity_mac"
      end)
    end
  end

  describe "review_at window and grant/denial overlap" do
    test "review_at must lie within [start_at, expires_at], both ends inclusive", %{attrs: attrs} do
      for at <- [attrs.start_at, attrs.expires_at] do
        assert {:ok, _} = RestrictedEngagement.new(Map.put(attrs, :review_at, at))
      end

      for at <- [
            DateTime.add(attrs.start_at, -1, :second),
            DateTime.add(attrs.expires_at, 1, :second)
          ] do
        assert {:error, ["review_at must lie within [start_at, expires_at]"]} =
                 RestrictedEngagement.new(Map.put(attrs, :review_at, at))
      end
    end

    test "a capability both granted and denied is rejected", %{attrs: attrs} do
      assert {:error, [message]} =
               RestrictedEngagement.new(
                 attrs
                 |> Map.put(:capability_grants, [
                   "social.observe.public",
                   "social.interact.comment"
                 ])
                 |> Map.put(:capability_denials, ["social.interact.comment"])
               )

      assert message ==
               ~s(capability_grants and capability_denials both name ["social.interact.comment"])

      # A wildcard grant with specific denials is the intended "all but" form.
      assert {:ok, _} =
               RestrictedEngagement.new(
                 Map.put(Map.put(attrs, :capability_grants, ["*"]), :capability_denials, [
                   "social.interact.comment"
                 ])
               )
    end
  end

  describe "active_now?/2 bounds and statuses" do
    test "both ends of [start_at, expires_at] are inclusive", %{attrs: attrs} do
      {:ok, eng} = RestrictedEngagement.new(attrs)

      assert RestrictedEngagement.active_now?(eng, eng.start_at)
      assert RestrictedEngagement.active_now?(eng, eng.expires_at)
      refute RestrictedEngagement.active_now?(eng, DateTime.add(eng.start_at, -1, :microsecond))
      refute RestrictedEngagement.active_now?(eng, DateTime.add(eng.expires_at, 1, :microsecond))
      refute RestrictedEngagement.active_now?(eng, DateTime.add(eng.start_at, -3600, :second))
      refute RestrictedEngagement.active_now?(eng, DateTime.add(eng.expires_at, 3600, :second))
    end

    test "a non-active status is never active, even with a valid MAC in the window", %{
      attrs: attrs
    } do
      for status <- [:revoked, :expired, :suspended] do
        {:ok, eng} = RestrictedEngagement.new(Map.put(attrs, :status, status))
        assert :ok = RestrictedEngagement.verify_integrity(eng)
        refute RestrictedEngagement.active_now?(eng), "#{status} was active"
      end
    end
  end

  test "a fixture-built engagement grants nothing unless the test says so", %{roe: roe} do
    {:ok, eng} =
      %{id: "ENG-F", sponsor: "S", rules_of_engagement: roe}
      |> TestFixtures.engagement()
      |> RestrictedEngagement.new()

    # capability_grants is an allow-list: [] admits no capability.
    assert eng.capability_grants == []
    assert eng.target_scope == ["*"]
    refute Map.has_key?(TestFixtures.engagement(%{}), :capability_grants)
  end

  describe "a total denial" do
    test ~s(denials ["*"] with any grant is rejected), %{attrs: attrs} do
      for grants <- [["social.observe.public"], ["*"]] do
        assert {:error, [message]} =
                 attrs
                 |> Map.put(:capability_grants, grants)
                 |> Map.put(:capability_denials, ["*"])
                 |> RestrictedEngagement.new()

        assert message ==
                 ~s(capability_denials ["*"] excludes everything, so capability_grants ) <>
                   "must be empty, got: #{inspect(grants)}"
      end
    end

    test ~s(denials ["*"] with no grants is accepted), %{attrs: attrs} do
      assert {:ok, eng} =
               attrs
               |> Map.put(:capability_grants, [])
               |> Map.put(:capability_denials, ["*"])
               |> RestrictedEngagement.new()

      assert eng.capability_grants == []
    end
  end
end

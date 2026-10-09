defmodule PrismaticOsintSocialMedia.RulesOfEngagementTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSocialMedia.RulesOfEngagement

  defp roe(target_set) do
    {:ok, roe} =
      RulesOfEngagement.new(%{id: "ROE-T", target_set: target_set, allowed_actions: ["observe"]})

    roe
  end

  test "evaluates target and action permissions" do
    {:ok, roe} =
      RulesOfEngagement.new(%{
        id: "ROE-01",
        target_set: ["https://example.com/*"],
        allowed_actions: ["observe"],
        forbidden_actions: ["delete"]
      })

    assert RulesOfEngagement.target_allowed?(roe, "https://example.com/item") == true
    assert RulesOfEngagement.action_allowed?(roe, "observe") == true
    assert RulesOfEngagement.action_allowed?(roe, "delete") == false
  end

  test "a forbidden wildcard denies every action, even against an allowed wildcard" do
    {:ok, freeze} =
      RulesOfEngagement.new(%{
        id: "ROE-FREEZE",
        target_set: ["https://example.com/*"],
        allowed_actions: ["*"],
        forbidden_actions: ["*"]
      })

    for action <- ["observe", "comment", "delete"] do
      assert RulesOfEngagement.action_allowed?(freeze, action) == false
    end

    {:ok, open} =
      RulesOfEngagement.new(%{
        id: "ROE-OPEN",
        target_set: ["https://example.com/*"],
        allowed_actions: ["*"],
        forbidden_actions: ["delete"]
      })

    assert RulesOfEngagement.action_allowed?(open, "observe") == true
    assert RulesOfEngagement.action_allowed?(open, "delete") == false
  end

  describe "path wildcards" do
    test "`*` matches exactly one path segment" do
      roe = roe(["https://www.linkedin.com/in/*"])

      assert RulesOfEngagement.target_allowed?(roe, "https://www.linkedin.com/in/some-user")
      # A trailing slash on the target is not a further segment.
      assert RulesOfEngagement.target_allowed?(roe, "https://www.linkedin.com/in/some-user/")

      refute RulesOfEngagement.target_allowed?(
               roe,
               "https://www.linkedin.com/in/some-user/detail/contact-info/"
             )

      refute RulesOfEngagement.target_allowed?(roe, "https://www.linkedin.com/in/")
      refute RulesOfEngagement.target_allowed?(roe, "https://www.linkedin.com/company/acme/")
    end

    test "a final `/**` admits the subtree and nothing beside it" do
      roe = roe(["https://example.com/docs/**"])

      assert RulesOfEngagement.target_allowed?(roe, "https://example.com/docs")
      assert RulesOfEngagement.target_allowed?(roe, "https://example.com/docs/a/b/c")
      refute RulesOfEngagement.target_allowed?(roe, "https://example.com/docs-private/a")
      refute RulesOfEngagement.target_allowed?(roe, "https://example.com/admin")
    end

    test "dot segments cannot climb out of the scoped subtree" do
      roe = roe(["https://example.com/docs/**", "https://example.com/in/*"])

      refute RulesOfEngagement.target_allowed?(roe, "https://example.com/docs/../admin")
      refute RulesOfEngagement.target_allowed?(roe, "https://example.com/docs/%2e%2e/admin")
      refute RulesOfEngagement.target_allowed?(roe, "https://example.com/in/..")
    end

    test "malformed or ambiguous escapes are refused, never raised" do
      roe = roe(["https://example.com/docs/**", "https://example.com/docs/page"])

      for target <- [
            "https://example.com/docs/%",
            "https://example.com/docs/%zz",
            "https://example.com/docs/%4",
            "https://example.com/docs/a%2fb",
            "https://example.com/docs/a%2Fb",
            "https://example.com/docs/a%5cb",
            "https://example.com/docs/a\\b",
            "https://example.com/docs%2f..%2fadmin"
          ] do
        refute RulesOfEngagement.target_allowed?(roe, target), target
        refute RulesOfEngagement.target_matches?(["https://example.com/docs/**"], target), target
      end

      assert RulesOfEngagement.target_allowed?(roe, "https://example.com/docs/a%20b")
      assert RulesOfEngagement.target_allowed?(roe, "https://example.com/docs/%41")
    end
  end

  describe "host wildcards" do
    test "`*` in a URL host matches one DNS label" do
      roe = roe(["https://*.corp.internal/**"])

      assert RulesOfEngagement.target_allowed?(roe, "https://App.corp.internal/x/y")
      refute RulesOfEngagement.target_allowed?(roe, "https://corp.internal/x")
      refute RulesOfEngagement.target_allowed?(roe, "https://a.b.corp.internal/x")
      refute RulesOfEngagement.target_allowed?(roe, "https://evil.com/.corp.internal/x")
    end

    test "scheme and port are part of the scope" do
      roe = roe(["https://*.corp.internal/*"])

      refute RulesOfEngagement.target_allowed?(roe, "http://app.corp.internal/x")
      refute RulesOfEngagement.target_allowed?(roe, "https://app.corp.internal:8443/x")
    end

    test "a bare host pattern matches one label of a bare host only" do
      roe = roe(["*.corp.internal"])

      assert RulesOfEngagement.target_allowed?(roe, "app.corp.internal")
      refute RulesOfEngagement.target_allowed?(roe, "a.b.corp.internal")
      refute RulesOfEngagement.target_allowed?(roe, "evil.com/x.corp.internal")
      refute RulesOfEngagement.target_allowed?(roe, "https://app.corp.internal/x")
    end
  end

  describe "bare host patterns match the host only" do
    test "a trailing dot on the target or the pattern is ignored" do
      assert RulesOfEngagement.target_allowed?(roe(["*.corp.internal"]), "app.corp.internal.")
      assert RulesOfEngagement.target_allowed?(roe(["*.corp.internal."]), "app.corp.internal")
      assert RulesOfEngagement.target_allowed?(roe(["corp.internal"]), "corp.internal.")
      assert RulesOfEngagement.target_allowed?(roe(["corp.internal."]), "CORP.internal")
      refute RulesOfEngagement.target_allowed?(roe(["*.corp.internal"]), "app.corp.internal..")
    end

    test "a port on the target is stripped before matching the host" do
      assert RulesOfEngagement.target_allowed?(roe(["*.corp.internal"]), "app.corp.internal:8443")
      assert RulesOfEngagement.target_allowed?(roe(["corp.internal"]), "corp.internal:443")
      refute RulesOfEngagement.target_allowed?(roe(["*.corp.internal"]), "evil.com:8443")
      refute RulesOfEngagement.target_allowed?(roe(["corp.internal"]), "corp.internal:x")
    end

    test "a pattern with a port admits that port only" do
      roe = roe(["db.corp.internal:5432"])

      assert RulesOfEngagement.target_allowed?(roe, "db.corp.internal:5432")
      refute RulesOfEngagement.target_allowed?(roe, "db.corp.internal:5433")
      refute RulesOfEngagement.target_allowed?(roe, "db.corp.internal")
    end

    test "a `*` inside a label still matches within that label only" do
      roe = roe(["app-*.corp.internal"])

      assert RulesOfEngagement.target_allowed?(roe, "app-7.corp.internal")
      refute RulesOfEngagement.target_allowed?(roe, "app-.corp.internal")
      refute RulesOfEngagement.target_allowed?(roe, "app-7.x.corp.internal")
    end
  end

  describe "`**`" do
    test "anywhere but the final path segment is a construction error" do
      for pattern <- [
            "https://example.com/**/admin",
            "https://example.com/a**/b",
            "https://example.com/docs/a**",
            "https://**.example.com/x",
            "**.corp.internal",
            "https://example.com/**/**"
          ] do
        assert {:error, errors} =
                 RulesOfEngagement.new(%{id: "R", target_set: [pattern], allowed_actions: ["a"]}),
               "#{pattern} was accepted"

        assert Enum.any?(errors, &(&1 =~ "`**`")), inspect(errors)
      end
    end

    test "as the final path segment is accepted" do
      assert {:ok, _} =
               RulesOfEngagement.new(%{
                 id: "R",
                 target_set: ["https://example.com/docs/**"],
                 allowed_actions: ["a"]
               })
    end

    test "an interior `**` in a scope list that bypassed new/1 admits nothing" do
      refute RulesOfEngagement.target_matches?(
               ["https://example.com/**/admin"],
               "https://example.com/xy/admin"
             )

      refute RulesOfEngagement.target_matches?(["**.corp.internal"], "ab.corp.internal")
    end
  end

  describe "new/1 validation" do
    test "rejects non-map attributes and non-list scopes" do
      assert {:error, [_]} = RulesOfEngagement.new("ROE")

      assert {:error, errors} =
               RulesOfEngagement.new(%{id: "R", target_set: "x", allowed_actions: ["a"]})

      assert "target_set must be a list" in errors
    end

    defp new_with(overrides) do
      %{id: "R", target_set: ["example.com"], allowed_actions: ["observe"]}
      |> Map.merge(Map.new(overrides))
      |> RulesOfEngagement.new()
    end

    defp rejected?(overrides, field) do
      case new_with(overrides) do
        {:error, errors} -> Enum.any?(errors, &String.starts_with?(&1, field))
        {:ok, _roe} -> false
      end
    end

    test "rate_limits must map atom/string keys to non-negative integers" do
      for bad <- [
            %{burst: -1},
            %{burst: 1.5},
            %{burst: "5"},
            %{{:tuple, :key} => 1},
            %{burst: self()},
            %{burst: fn -> 5 end},
            %{burst: ~U[2026-01-01 00:00:00Z]},
            %{nested: %{burst: 1}},
            URI.parse("https://example.com"),
            self(),
            [burst: 5],
            "30/min",
            nil
          ] do
        assert rejected?([rate_limits: bad], "rate_limits"), "#{inspect(bad)} accepted"
      end

      for good <- [%{}, %{burst: 0}, %{"max_requests_per_minute" => 10, burst: 2}] do
        assert {:ok, %RulesOfEngagement{rate_limits: ^good}} = new_with(rate_limits: good)
      end

      assert {:ok, %RulesOfEngagement{rate_limits: %{max_requests_per_minute: 30, burst: 5}}} =
               new_with([])
    end

    test "an explicit nil is an error in every list field, not the default" do
      for field <- [
            :target_set,
            :allowed_actions,
            :forbidden_actions,
            :account_scope,
            :infrastructure_scope,
            :allowed_data,
            :forbidden_data,
            :escalation_contacts
          ] do
        assert rejected?([{field, nil}], Atom.to_string(field)), "#{field}: nil accepted"

        # The helper's defaults carry these two as atom keys, which win over a
        # string key; the string-key path is covered for the other fields.
        unless field in [:target_set, :allowed_actions] do
          assert rejected?([{Atom.to_string(field), nil}], Atom.to_string(field))
        end
      end
    end

    test "an explicit nil rate_limits never switches the default throttle off" do
      assert rejected?([rate_limits: nil], "rate_limits")
      assert rejected?([{"rate_limits", nil}], "rate_limits")

      assert {:ok, %RulesOfEngagement{rate_limits: %{max_requests_per_minute: 30, burst: 5}}} =
               new_with([])
    end

    test "an invalid atom key is not masked by a valid string key" do
      assert rejected?([{:target_set, nil}, {"target_set", ["example.com"]}], "target_set")
      assert rejected?([{:rate_limits, "x"}, {"rate_limits", %{burst: 1}}], "rate_limits")
    end

    test "allowed_data and forbidden_data are lists of non-empty strings" do
      for field <- [:allowed_data, :forbidden_data],
          bad <- [[:public], [""], [1], [self()], ["ok" | "improper"], "public"] do
        assert rejected?([{field, bad}], Atom.to_string(field)),
               "#{field}: #{inspect(bad)} accepted"
      end

      assert {:ok, %RulesOfEngagement{allowed_data: ["public"], forbidden_data: ["pii"]}} =
               new_with(allowed_data: ["public"], forbidden_data: ["pii"])
    end

    test "evidence_capture must be a boolean" do
      for bad <- [nil, "true", 1, :yes] do
        assert rejected?([evidence_capture: bad], "evidence_capture"), inspect(bad)
      end

      assert {:ok, %RulesOfEngagement{evidence_capture: false}} =
               new_with(evidence_capture: false)
    end

    test "target_set entries are non-empty strings, never coerced" do
      for bad <- [[:"example.com"], [42], [""], [self()], [%{host: "x"}], ["a.com" | "b.com"]] do
        assert rejected?([target_set: bad], "target_set"), "#{inspect(bad)} accepted"
      end
    end

    test "action lists hold non-empty strings, never coerced" do
      for field <- [:allowed_actions, :forbidden_actions],
          bad <- [[:observe], [1], [""], [self()], [fn -> :x end], ["a" | "b"]] do
        assert rejected?([{field, bad}], Atom.to_string(field)),
               "#{field}: #{inspect(bad)} accepted"
      end
    end

    test "the remaining scope lists hold non-empty strings, never coerced" do
      for field <- [:account_scope, :infrastructure_scope, :escalation_contacts],
          bad <- [[:acct], [1], [""], [self()]] do
        assert rejected?([{field, bad}], Atom.to_string(field)),
               "#{field}: #{inspect(bad)} accepted"
      end
    end

    test "id must be a non-empty string" do
      for bad <- [nil, "", 42, :roe, self()] do
        assert rejected?([id: bad], "id "), inspect(bad)
      end
    end

    test "a pid, fun or struct is rejected, not MACed, by AuthorizationContext.new/1" do
      now = DateTime.utc_now()

      for limits <- [%{burst: self()}, %{burst: fn -> 1 end}, %{burst: URI.parse("x://y")}] do
        assert {:error, [message]} =
                 PrismaticOsintSocialMedia.AuthorizationContext.new(%{
                   id: "A",
                   authority_type: :public_information_research,
                   authority_reference: "R",
                   organization: "O",
                   operator: "Op",
                   target_scope: ["*"],
                   valid_from: now,
                   valid_until: DateTime.add(now, 60, :second),
                   rules_of_engagement: %{
                     id: "R",
                     target_set: ["example.com"],
                     allowed_actions: ["observe"],
                     rate_limits: limits
                   }
                 })

        assert message =~ "invalid rules_of_engagement: rate_limits"
      end
    end
  end

  describe "time_window, retention and flags" do
    @from ~U[2026-01-01 00:00:00Z]
    @until ~U[2026-02-01 00:00:00Z]

    defp base, do: %{id: "R", target_set: ["example.com"], allowed_actions: ["observe"]}

    test "time_window must be nil or an ordered {DateTime, DateTime}" do
      from = PrismaticOsintSocialMedia.Attrs.canonical_datetime(@from)
      until = PrismaticOsintSocialMedia.Attrs.canonical_datetime(@until)

      assert {:ok, %{time_window: {^from, ^until}}} =
               RulesOfEngagement.new(Map.put(base(), :time_window, {@from, @until}))

      assert {:ok, %{time_window: {^from, ^from}}} =
               RulesOfEngagement.new(Map.put(base(), :time_window, {@from, @from}))

      for bad <- [
            [@from, @until],
            %{from: @from, until: @until},
            {@from},
            {@from, @until, @until},
            {"2026-01-01", @until},
            {@from, ~N[2026-02-01 00:00:00]},
            {~D[2026-01-01], ~D[2026-02-01]},
            {@from, nil},
            self()
          ] do
        assert {:error, [message]} = RulesOfEngagement.new(Map.put(base(), :time_window, bad))
        assert message =~ "time_window must be nil or {DateTime, DateTime}", inspect(bad)
      end

      assert {:error, ["time_window must not end before it starts"]} =
               RulesOfEngagement.new(Map.put(base(), :time_window, {@until, @from}))
    end

    test "within_time_window?/2 is inclusive at both ends" do
      {:ok, roe} = RulesOfEngagement.new(Map.put(base(), :time_window, {@from, @until}))

      assert RulesOfEngagement.within_time_window?(roe, @from)
      assert RulesOfEngagement.within_time_window?(roe, @until)
      assert RulesOfEngagement.within_time_window?(roe, ~U[2026-01-15 00:00:00Z])
      refute RulesOfEngagement.within_time_window?(roe, DateTime.add(@from, -1, :microsecond))
      refute RulesOfEngagement.within_time_window?(roe, DateTime.add(@until, 1, :microsecond))

      {:ok, open} = RulesOfEngagement.new(base())
      assert RulesOfEngagement.within_time_window?(open, ~U[1999-01-01 00:00:00Z])
    end

    test "within_time_window?/2 is false for a malformed window on a hand-edited struct" do
      {:ok, roe} = RulesOfEngagement.new(base())

      for bad <- [{"a", "b"}, {@from}, [@from, @until], :always, {@from, nil}] do
        refute RulesOfEngagement.within_time_window?(%{roe | time_window: bad}, @from),
               inspect(bad)
      end
    end

    test "retention_days is nil or a positive integer" do
      assert {:ok, %{retention_days: nil}} = RulesOfEngagement.new(base())

      assert {:ok, %{retention_days: 30}} =
               RulesOfEngagement.new(Map.put(base(), :retention_days, 30))

      for bad <- [0, -1, 1.5, "30", :forever, self()] do
        assert {:error, ["retention_days must be nil or a positive integer"]} =
                 RulesOfEngagement.new(Map.put(base(), :retention_days, bad)),
               inspect(bad)
      end
    end

    test "emergency_stop and allow_production are booleans with false defaults" do
      assert {:ok, %{emergency_stop: false, allow_production: false}} =
               RulesOfEngagement.new(base())

      for field <- [:emergency_stop, :allow_production] do
        assert {:ok, %{^field => true}} = RulesOfEngagement.new(Map.put(base(), field, true))

        for bad <- [nil, "true", 1, :yes, self()] do
          assert {:error, [message]} = RulesOfEngagement.new(Map.put(base(), field, bad))
          assert message == "#{field} must be a boolean", "#{field}: #{inspect(bad)}"
        end
      end
    end
  end

  describe "matching edge cases" do
    test "an empty pattern list admits nothing" do
      refute RulesOfEngagement.target_matches?([], "example.com")
      refute RulesOfEngagement.target_matches?([], "https://example.com/")
      refute RulesOfEngagement.target_matches?([], "*")
    end

    test "a target with userinfo is refused by URL patterns, exact and wildcard" do
      for pattern <- ["https://example.com/in/a", "https://example.com/in/*", "https://*.com/**"],
          target <- ["https://user@example.com/in/a", "https://user:pw@example.com/in/a"] do
        refute RulesOfEngagement.target_matches?([pattern], target),
               "#{pattern} admitted #{target}"
      end

      refute RulesOfEngagement.target_matches?(["example.com"], "user@example.com")
    end

    test "only the whole pattern `*` admits everything" do
      for target <- ["example.com", "https://anything.example/a/b?c", "10.0.0.1:22", "x"] do
        assert RulesOfEngagement.target_matches?(["*"], target)
      end

      # `*` elsewhere stays within one label or segment.
      refute RulesOfEngagement.target_matches?(["*.com"], "a.b.com")
      refute RulesOfEngagement.target_matches?(["https://*/"], "https://a.b/")
      refute RulesOfEngagement.target_matches?(["https://a.com/*"], "https://a.com/x/y")
      refute RulesOfEngagement.target_matches?([" *"], "example.com")
    end
  end

  describe "exact and wildcard URL patterns share one comparison" do
    test "a trailing slash is ignored on both sides, in both branches" do
      for pattern <- ["https://example.com/a", "https://example.com/a/"],
          target <- ["https://example.com/a", "https://example.com/a/"] do
        assert RulesOfEngagement.target_matches?([pattern], target), "#{pattern} vs #{target}"
      end

      for pattern <- ["https://example.com/*", "https://example.com/*/"],
          target <- ["https://example.com/a", "https://example.com/a/"] do
        assert RulesOfEngagement.target_matches?([pattern], target), "#{pattern} vs #{target}"
      end
    end

    test "paths are case-sensitive in both branches" do
      refute RulesOfEngagement.target_matches?(
               ["https://example.com/admin"],
               "https://example.com/Admin"
             )

      refute RulesOfEngagement.target_matches?(
               ["https://example.com/Admin"],
               "https://example.com/admin"
             )

      refute RulesOfEngagement.target_matches?(
               ["https://*.example.com/admin"],
               "https://www.example.com/Admin"
             )
    end

    test "scheme and host are case-insensitive in both branches" do
      for {pattern, target} <- [
            {"https://Example.COM/a", "https://example.com/a"},
            {"https://example.com/a", "HtTpS://EXAMPLE.com/a"},
            {"HTTPS://*.Example.com/a", "https://www.example.com/a"},
            {"https://*.example.com/a", "HtTpS://WWW.EXAMPLE.COM/a"}
          ] do
        assert RulesOfEngagement.target_matches?([pattern], target), "#{pattern} vs #{target}"
      end
    end

    test "the port is compared explicitly, with the scheme default filled in" do
      assert RulesOfEngagement.target_matches?(
               ["https://example.com/a"],
               "https://example.com:443/a"
             )

      refute RulesOfEngagement.target_matches?(
               ["https://example.com/a"],
               "https://example.com:8443/a"
             )

      refute RulesOfEngagement.target_matches?(
               ["https://example.com:8443/a"],
               "https://example.com/a"
             )

      refute RulesOfEngagement.target_matches?(["https://example.com/a"], "http://example.com/a")
    end

    test "an exact pattern refuses dot segments and suffix tricks" do
      refute RulesOfEngagement.target_matches?(
               ["https://example.com/in/a"],
               "https://example.com/in/a/../../admin"
             )

      refute RulesOfEngagement.target_matches?(
               ["https://example.com/a"],
               "https://example.com.evil/a"
             )

      refute RulesOfEngagement.target_matches?(
               ["https://example.com/a"],
               "https://example.com/ab"
             )
    end

    test "a pattern's query must match exactly; without one the query is ignored" do
      assert RulesOfEngagement.target_matches?(["https://e.com/a"], "https://e.com/a?x=1")
      assert RulesOfEngagement.target_matches?(["https://e.com/a?x=1"], "https://e.com/a?x=1")
      refute RulesOfEngagement.target_matches?(["https://e.com/a?x=1"], "https://e.com/a?x=2")
      refute RulesOfEngagement.target_matches?(["https://e.com/a?x=1"], "https://e.com/a")
    end

    test "bare-host patterns stay case-insensitive" do
      assert RulesOfEngagement.target_matches?(["Corp.Internal"], "corp.INTERNAL")
      assert RulesOfEngagement.target_matches?(["*.Corp.Internal"], "WWW.corp.internal")
    end
  end

  test "a list, atom or 3-tuple time_window is an error, never a crash" do
    base = %{id: "R", target_set: ["example.com"], allowed_actions: ["observe"]}
    from = ~U[2026-01-01 00:00:00Z]

    for bad <- [[from, from], [], :always, true, {from, from, from}, {}, "2026"] do
      assert {:error, [message]} = RulesOfEngagement.new(Map.put(base, :time_window, bad))
      assert message =~ "time_window must be nil or {DateTime, DateTime}", inspect(bad)
    end
  end

  describe "validate/1 and embed/1" do
    defp valid_attrs, do: %{id: "R", target_set: ["example.com"], allowed_actions: ["observe"]}

    test "validate/1 round-trips a valid struct" do
      {:ok, roe} = RulesOfEngagement.new(valid_attrs())
      assert {:ok, ^roe} = RulesOfEngagement.validate(roe)
    end

    test "validate/1 refuses a hand-built or edited struct with invalid fields" do
      {:ok, roe} = RulesOfEngagement.new(valid_attrs())

      for bad <- [
            %{roe | target_set: [:atom]},
            %{roe | id: nil},
            %{roe | allowed_actions: [self()]},
            %{roe | rate_limits: %{burst: -1}},
            %RulesOfEngagement{id: "", target_set: nil, allowed_actions: nil}
          ] do
        assert {:error, [_ | _]} = RulesOfEngagement.validate(bad), inspect(bad)
      end
    end

    test "embed/1 accepts a valid struct or plain map" do
      {:ok, roe} = RulesOfEngagement.new(valid_attrs())

      assert {:ok, ^roe} = RulesOfEngagement.embed(roe)
      assert {:ok, %RulesOfEngagement{id: "R"}} = RulesOfEngagement.embed(valid_attrs())
    end

    test "embed/1 prefixes validation errors for the embedding record" do
      {:ok, roe} = RulesOfEngagement.new(valid_attrs())

      assert {:error, "invalid rules_of_engagement: " <> _} =
               RulesOfEngagement.embed(%{roe | target_set: [:atom]})

      assert {:error, "invalid rules_of_engagement: " <> _} =
               RulesOfEngagement.embed(%{valid_attrs() | target_set: []})
    end

    test "embed/1 refuses nil, other structs and other terms" do
      assert {:error, "rules_of_engagement is required"} = RulesOfEngagement.embed(nil)

      for other <- [URI.parse("https://x"), ~U[2026-09-30 00:00:00Z], "roe", 42, [id: "R"]] do
        assert {:error, "rules_of_engagement must be a map or %RulesOfEngagement{}" <> _} =
                 RulesOfEngagement.embed(other),
               inspect(other)
      end
    end

    test "an embedded time window is stored canonicalized" do
      from = ~U[2026-09-30 00:00:00Z]
      until = ~U[2026-10-01 00:00:00.000Z]

      {:ok, roe} = RulesOfEngagement.embed(Map.put(valid_attrs(), :time_window, {from, until}))

      assert {c_from, c_until} = roe.time_window
      assert c_from.microsecond == {0, 6}
      assert c_until.microsecond == {0, 6}
      assert DateTime.compare(c_from, from) == :eq
    end
  end

  describe "validate/1 round trip and canonical idempotence" do
    # A hand-built DateTime in CET (UTC+1) without a tz database.
    defp cet(naive) do
      {:ok, utc} = DateTime.from_naive(naive, "Etc/UTC")
      %DateTime{} = local = DateTime.add(utc, 3600, :second)

      %DateTime{
        local
        | time_zone: "Europe/Prague",
          zone_abbr: "CET",
          utc_offset: 3600,
          std_offset: 0
      }
    end

    defp full_attrs do
      %{
        id: "R-full",
        target_set: ["https://example.com/docs/**", "corp.internal"],
        allowed_actions: ["observe", "report"],
        forbidden_actions: ["publish"],
        rate_limits: %{max_requests_per_minute: 10, burst: 2},
        time_window: {cet(~N[2026-09-30 09:00:00]), ~U[2026-10-01 00:00:00.5Z]},
        account_scope: ["acct-1"],
        infrastructure_scope: ["infra-1"],
        allowed_data: ["public"],
        forbidden_data: ["credentials"],
        evidence_capture: false,
        escalation_contacts: ["sec@example.com"],
        emergency_stop: true,
        allow_production: true,
        retention_days: 30
      }
    end

    test "every optional field survives validate/1 unchanged" do
      {:ok, roe} = RulesOfEngagement.new(full_attrs())

      struct_keys = roe |> Map.from_struct() |> Map.keys() |> Enum.sort()
      assert struct_keys == full_attrs() |> Map.keys() |> Enum.sort()

      assert {:ok, ^roe} = RulesOfEngagement.validate(roe)
      assert {:ok, ^roe} = RulesOfEngagement.embed(roe)

      for {key, value} <- full_attrs(), key != :time_window do
        assert Map.fetch!(roe, key) == value, "#{key} changed"
      end
    end

    test "a non-UTC, low-precision window canonicalizes to UTC and is idempotent" do
      {:ok, roe} = RulesOfEngagement.new(full_attrs())
      {from, until} = roe.time_window

      assert from.time_zone == "Etc/UTC"
      assert from.utc_offset == 0
      assert from.microsecond == {0, 6}
      assert DateTime.compare(from, ~U[2026-09-30 09:00:00Z]) == :eq
      assert until.microsecond == {500_000, 6}

      {:ok, again} = RulesOfEngagement.validate(roe)
      assert again.time_window == roe.time_window

      assert :erlang.term_to_binary(again, [:deterministic]) ==
               :erlang.term_to_binary(roe, [:deterministic])
    end
  end
end

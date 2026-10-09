defmodule PrismaticOsintSocialMedia.AttrsTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.Attrs

  describe "fetch/3" do
    test "the atom key wins over the string key" do
      assert Attrs.fetch(%{:k => "atom", "k" => "string"}, :k, "default") == "atom"
    end

    test "an explicit nil under the atom key is returned, not the string key or default" do
      assert Attrs.fetch(%{:k => nil, "k" => "string"}, :k, "default") == nil
    end

    test "an explicit false is returned, not the default" do
      assert Attrs.fetch(%{k: false}, :k, true) == false
      assert Attrs.fetch(%{"k" => false}, :k, true) == false
    end

    test "an explicit nil under the string key is returned, not the default" do
      assert Attrs.fetch(%{"k" => nil}, :k, "default") == nil
    end

    test "a string-only key is found" do
      assert Attrs.fetch(%{"k" => "string"}, :k, "default") == "string"
    end

    test "an absent key yields the default, and nil without one" do
      assert Attrs.fetch(%{other: 1}, :k, "default") == "default"
      assert Attrs.fetch(%{}, :k) == nil
    end

    test "non-map attributes or a non-atom key are a FunctionClauseError" do
      assert_raise FunctionClauseError, fn -> Attrs.fetch([k: 1], :k) end
      assert_raise FunctionClauseError, fn -> Attrs.fetch(nil, :k) end
      assert_raise FunctionClauseError, fn -> Attrs.fetch(%{"k" => 1}, "k") end
    end
  end

  describe "present?/2" do
    test "true for a present key under either form, whatever its value" do
      assert Attrs.present?(%{k: nil}, :k)
      assert Attrs.present?(%{"k" => false}, :k)
      refute Attrs.present?(%{other: 1}, :k)
    end

    test "non-map attributes are a FunctionClauseError" do
      assert_raise FunctionClauseError, fn -> Attrs.present?([k: 1], :k) end
    end
  end

  # Terms no validator may accept as a string.
  defp non_strings,
    do: [nil, "", :atom, 42, 1.5, ~c"abc", {:a, "b"}, self(), fn -> :ok end, %{}, URI.parse("x")]

  describe "non_empty_string?/1" do
    test "only a non-empty binary" do
      assert Attrs.non_empty_string?("a")
      assert Attrs.non_empty_string?(" ")

      for bad <- non_strings() do
        refute Attrs.non_empty_string?(bad), inspect(bad)
      end
    end
  end

  describe "string_list?/1" do
    test "a proper list of non-empty binaries, [] included" do
      assert Attrs.string_list?([])
      assert Attrs.string_list?(["a", "b"])
    end

    test "any bad entry, an improper list, or a non-list is false, never a crash" do
      for bad <- non_strings() do
        refute Attrs.string_list?(["ok", bad]), inspect(bad)
      end

      refute Attrs.string_list?(["a" | "b"])
      refute Attrs.string_list?(["a", "b" | :tail])
      refute Attrs.string_list?([["nested"]])
      refute Attrs.string_list?("abc")
      refute Attrs.string_list?(%{0 => "a"})
    end
  end

  describe "required_string_errors/3" do
    test "passes a non-empty string through" do
      assert Attrs.required_string_errors(["prior"], "x", "id") == ["prior"]
    end

    test "nil and \"\" are missing; anything else is the wrong type" do
      assert Attrs.required_string_errors([], nil, "id") == ["id is required"]
      assert Attrs.required_string_errors([], "", "id") == ["id is required"]

      for bad <- non_strings() -- [nil, ""] do
        assert [message] = Attrs.required_string_errors([], bad, "id"), inspect(bad)
        assert message == "id must be a string, got: #{inspect(bad)}"
      end
    end

    test "prepends to the existing errors" do
      assert Attrs.required_string_errors(["prior"], nil, "id") == ["id is required", "prior"]
    end
  end

  describe "string_list_errors/4" do
    test "absent key takes the default; valid lists pass" do
      assert Attrs.string_list_errors([], %{}, :scope) == []
      assert Attrs.string_list_errors([], %{}, :scope, ["*"]) == []
      assert Attrs.string_list_errors([], %{"scope" => ["a"]}, :scope) == []
    end

    test "an invalid default is reported like an invalid value" do
      assert [message] = Attrs.string_list_errors([], %{}, :scope, [:bad])
      assert message =~ "scope entries must be non-empty strings"
    end

    test "bad entries and improper lists are entry errors" do
      for bad <- [[""], [:a], [1], [self()], [fn -> 1 end], [{:t}], [%{}], ["a" | "b"]] do
        assert [message] = Attrs.string_list_errors([], %{scope: bad}, :scope), inspect(bad)
        assert message =~ "scope entries must be non-empty strings"
      end
    end

    test "a non-list is a type error" do
      for bad <- ["a", :a, 1, %{}, {"a"}, self(), URI.parse("x"), nil] do
        assert [message] = Attrs.string_list_errors([], %{scope: bad}, :scope), inspect(bad)
        assert message =~ "scope must be a list, got:"
      end
    end
  end

  describe "policy_map_errors/3" do
    test "nil and plain nested data pass" do
      assert Attrs.policy_map_errors([], nil, "policy") == []

      plain = %{
        :mode => "strict",
        "nested" => %{deep: %{"list" => [1, -2, "s", :a, nil, true, [%{k: ~c"abc"}]]}},
        empty: %{},
        list: []
      }

      assert Attrs.policy_map_errors([], plain, "policy") == []
    end

    test "impure values anywhere, and non-atom/string keys, are refused" do
      for bad <- [
            %{pid: self()},
            %{fun: fn -> :ok end},
            %{ref: make_ref()},
            %{tuple: {1, 2}},
            %{struct: URI.parse("x")},
            %{at: DateTime.utc_now()},
            %{nested: %{deeper: [self()]}},
            %{list: [1 | 2]},
            %{list: ["a", "b" | "c"]},
            %{1 => "int key"},
            %{{:k} => "tuple key"}
          ] do
        assert [message] = Attrs.policy_map_errors([], bad, "policy"), inspect(bad)
        assert message == "policy must hold only atom/string keys and plain data"
      end
    end

    test "a struct, list or scalar is not a map" do
      for bad <- [URI.parse("x"), [mode: "x"], "strict", :strict, 1, self()] do
        assert [message] = Attrs.policy_map_errors([], bad, "policy"), inspect(bad)
        assert message =~ "policy must be a map or nil, got:"
      end
    end
  end

  describe "policy_map_errors/3 float refusal" do
    test "floats are refused anywhere in a policy map, including signed zeros" do
      for bad <- [
            %{ratio: 2.5},
            %{ratio: 0.0},
            %{ratio: -0.0},
            %{nested: %{ratio: 1.5}},
            %{list: [1, 2.0]},
            %{"string_key" => 3.14}
          ] do
        assert ["policy must hold only atom/string keys and plain data"] =
                 Attrs.policy_map_errors([], bad, "policy"),
               "#{inspect(bad)} accepted"
      end
    end

    test "integers, strings, booleans, atoms, nil and nesting stay accepted" do
      ok = %{n: -2, s: "x", b: true, a: :mode, z: nil, nested: %{list: [1, "y", false]}}
      assert [] = Attrs.policy_map_errors([], ok, "policy")
    end
  end

  describe "canonical_datetime/1" do
    test "equal instants canonicalize to identical values and bytes" do
      utc = ~U[2026-09-30 12:00:00Z]
      precise = ~U[2026-09-30 12:00:00.000000Z]
      {:ok, shifted} = DateTime.shift_zone(utc, "Etc/UTC")

      canon = Attrs.canonical_datetime(utc)

      assert canon == Attrs.canonical_datetime(precise)
      assert canon == Attrs.canonical_datetime(shifted)

      assert :erlang.term_to_binary(canon, [:deterministic]) ==
               :erlang.term_to_binary(Attrs.canonical_datetime(precise), [:deterministic])

      refute :erlang.term_to_binary(utc, [:deterministic]) ==
               :erlang.term_to_binary(precise, [:deterministic])
    end

    test "the result is UTC with microsecond precision and preserves the instant" do
      dt = ~U[2026-09-30 12:00:00.123Z]
      canon = Attrs.canonical_datetime(dt)

      assert canon.time_zone == "Etc/UTC"
      assert canon.microsecond == {123_000, 6}
      assert DateTime.compare(canon, dt) == :eq
    end

    test "non-DateTime input passes through unchanged" do
      for other <- [nil, "2026-09-30", 42, ~N[2026-09-30 12:00:00]] do
        assert Attrs.canonical_datetime(other) == other
      end
    end
  end
end

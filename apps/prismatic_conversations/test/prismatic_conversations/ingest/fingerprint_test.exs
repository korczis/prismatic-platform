defmodule PrismaticConversations.Ingest.FingerprintTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticConversations.Ingest.Fingerprint

  describe "raw_fingerprint/1" do
    test "returns hex-encoded SHA256" do
      hash = Fingerprint.raw_fingerprint(%{"key" => "value"})
      assert is_binary(hash)
      assert String.match?(hash, ~r/^[a-f0-9]{64}$/)
    end

    test "same input produces same hash" do
      data = %{"a" => 1, "b" => [1, 2, 3]}
      assert Fingerprint.raw_fingerprint(data) == Fingerprint.raw_fingerprint(data)
    end

    test "different input produces different hash" do
      assert Fingerprint.raw_fingerprint(%{"a" => 1}) != Fingerprint.raw_fingerprint(%{"a" => 2})
    end

    test "is key-order independent, upholding the same invariant as canonical_fingerprint/1" do
      a = %{"provider" => "openai", "title" => "hello", "role" => "user"}
      b = %{"role" => "user", "title" => "hello", "provider" => "openai"}

      assert Fingerprint.raw_fingerprint(a) == Fingerprint.raw_fingerprint(b)
    end

    test "is key-order independent for maps built via different code paths" do
      built_literally = %{"a" => 1, "b" => 2, "c" => 3}

      built_incrementally =
        %{}
        |> Map.put("c", 3)
        |> Map.put("a", 1)
        |> Map.put("b", 2)

      assert Fingerprint.raw_fingerprint(built_literally) ==
               Fingerprint.raw_fingerprint(built_incrementally)
    end
  end

  describe "canonical_fingerprint/1 — key-order independence" do
    test "map key insertion order does not affect the hash" do
      a = %{provider: "openai", title: "hello", role: "user"}
      b = %{role: "user", title: "hello", provider: "openai"}

      assert Fingerprint.canonical_fingerprint(a) == Fingerprint.canonical_fingerprint(b)
    end

    test "nested map key order does not affect the hash" do
      a = %{outer: %{x: 1, y: 2}}
      b = %{outer: %{y: 2, x: 1}}

      assert Fingerprint.canonical_fingerprint(a) == Fingerprint.canonical_fingerprint(b)
    end

    test "list element order DOES affect the hash (order is semantically meaningful)" do
      a = %{items: [1, 2, 3]}
      b = %{items: [3, 2, 1]}

      refute Fingerprint.canonical_fingerprint(a) == Fingerprint.canonical_fingerprint(b)
    end

    test "atom keys and string keys with the same name canonicalize identically" do
      a = %{role: "user"}
      b = %{"role" => "user"}

      assert Fingerprint.canonical_fingerprint(a) == Fingerprint.canonical_fingerprint(b)
    end

    property "fingerprint is a pure function of content: fingerprint(x) == fingerprint(x)" do
      check all(map <- map_of(atom(:alphanumeric), one_of([string(:printable), integer(), boolean()]))) do
        assert Fingerprint.canonical_fingerprint(map) == Fingerprint.canonical_fingerprint(map)
      end
    end
  end

  describe "content_fingerprint/1" do
    test "only considers kind/text/data — metadata and timestamps are ignored" do
      a = [%{kind: "text", text: "hello", data: %{}, metadata: %{a: 1}}]
      b = [%{kind: "text", text: "hello", data: %{}, metadata: %{a: 999}}]

      assert Fingerprint.content_fingerprint(a) == Fingerprint.content_fingerprint(b)
    end

    test "different text produces a different fingerprint" do
      a = [%{kind: "text", text: "hello", data: %{}}]
      b = [%{kind: "text", text: "goodbye", data: %{}}]

      refute Fingerprint.content_fingerprint(a) == Fingerprint.content_fingerprint(b)
    end

    test "block order affects the fingerprint" do
      a = [%{kind: "text", text: "first"}, %{kind: "text", text: "second"}]
      b = [%{kind: "text", text: "second"}, %{kind: "text", text: "first"}]

      refute Fingerprint.content_fingerprint(a) == Fingerprint.content_fingerprint(b)
    end

    test "string-keyed blocks (the shape after JSON decode) fingerprint the same as atom-keyed" do
      atom_keyed = [%{kind: "text", text: "hello", data: %{}}]
      string_keyed = [%{"kind" => "text", "text" => "hello", "data" => %{}}]

      assert Fingerprint.content_fingerprint(atom_keyed) ==
               Fingerprint.content_fingerprint(string_keyed)
    end

    test "string-keyed blocks with different content still produce different fingerprints" do
      a = [%{"kind" => "text", "text" => "hello", "data" => %{}}]
      b = [%{"kind" => "text", "text" => "goodbye", "data" => %{}}]

      refute Fingerprint.content_fingerprint(a) == Fingerprint.content_fingerprint(b)
    end

    test "a string-keyed block never collapses to the empty-map fingerprint" do
      empty_block_fingerprint = Fingerprint.content_fingerprint([%{}])
      string_keyed = [%{"kind" => "text", "text" => "hello", "data" => %{}}]

      refute Fingerprint.content_fingerprint(string_keyed) == empty_block_fingerprint
    end
  end

  describe "canonicalize/1" do
    property "canonicalize(x) == canonicalize(x) for arbitrary nested maps/lists" do
      check all(
              value <-
                one_of([
                  string(:printable),
                  integer(),
                  boolean(),
                  list_of(integer(), max_length: 5),
                  map_of(atom(:alphanumeric), integer(), max_length: 5)
                ])
            ) do
        assert Fingerprint.canonicalize(value) == Fingerprint.canonicalize(value)
      end
    end
  end
end

defmodule PrismaticHydra.Change.FingerprintTest do
  use ExUnit.Case, async: true

  alias PrismaticHydra.Change.Fingerprint

  describe "generate/1" do
    test "produces consistent hash for same data" do
      data = %{name: "ACME Corp", ico: "12345678", status: "active"}
      fp1 = Fingerprint.generate(data)
      fp2 = Fingerprint.generate(data)

      assert fp1 == fp2
      assert is_binary(fp1)
      assert String.length(fp1) == 64
    end

    test "produces same hash regardless of map key ordering" do
      data1 = %{a: 1, b: 2, c: 3}
      data2 = %{c: 3, a: 1, b: 2}

      assert Fingerprint.generate(data1) == Fingerprint.generate(data2)
    end

    test "different data produces different fingerprints" do
      fp1 = Fingerprint.generate(%{name: "Company A"})
      fp2 = Fingerprint.generate(%{name: "Company B"})

      refute fp1 == fp2
    end

    test "handles nested maps" do
      data = %{company: %{name: "ACME", address: %{city: "Prague"}}}
      fp = Fingerprint.generate(data)

      assert is_binary(fp)
      assert String.length(fp) == 64
    end

    test "handles lists" do
      data = %{tags: ["finance", "tech", "prague"]}
      fp = Fingerprint.generate(data)

      assert is_binary(fp)
    end

    test "normalizes atom keys to strings" do
      data_atoms = %{name: "ACME"}
      data_strings = %{"name" => "ACME"}

      assert Fingerprint.generate(data_atoms) == Fingerprint.generate(data_strings)
    end

    test "handles nil values" do
      data = %{name: "ACME", secondary: nil}
      fp = Fingerprint.generate(data)

      assert is_binary(fp)
    end

    test "handles boolean values" do
      data = %{active: true, flagged: false}
      fp = Fingerprint.generate(data)

      assert is_binary(fp)
    end

    test "handles empty map" do
      fp = Fingerprint.generate(%{})
      assert is_binary(fp)
      assert String.length(fp) == 64
    end

    test "handles string input" do
      fp = Fingerprint.generate("plain string")
      assert is_binary(fp)
    end

    test "handles integer input" do
      fp = Fingerprint.generate(42)
      assert is_binary(fp)
    end
  end

  describe "equal?/2" do
    test "returns true for equal fingerprints" do
      fp = Fingerprint.generate(%{data: "test"})
      assert Fingerprint.equal?(fp, fp)
    end

    test "returns false for different fingerprints" do
      fp1 = Fingerprint.generate(%{data: "test1"})
      fp2 = Fingerprint.generate(%{data: "test2"})

      refute Fingerprint.equal?(fp1, fp2)
    end
  end

  describe "with_fingerprint/1" do
    test "returns tuple of data and fingerprint" do
      data = %{name: "ACME"}
      {returned_data, fp} = Fingerprint.with_fingerprint(data)

      assert returned_data == data
      assert is_binary(fp)
      assert fp == Fingerprint.generate(data)
    end
  end

  describe "generate_batch/1" do
    test "generates fingerprints for all items" do
      items = [%{a: 1}, %{b: 2}, %{c: 3}]
      results = Fingerprint.generate_batch(items)

      assert length(results) == 3

      Enum.each(results, fn {data, fp} ->
        assert is_map(data)
        assert is_binary(fp)
        assert fp == Fingerprint.generate(data)
      end)
    end

    test "handles empty list" do
      assert Fingerprint.generate_batch([]) == []
    end
  end
end

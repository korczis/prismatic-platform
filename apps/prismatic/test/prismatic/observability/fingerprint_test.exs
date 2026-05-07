defmodule Prismatic.Observability.FingerprintTest do
  use ExUnit.Case, async: true

  alias Prismatic.Observability.Fingerprint

  describe "compute/1" do
    test "stable hash format — 16 lowercase hex chars" do
      fp = Fingerprint.compute(%{message: "x"})
      assert fp =~ ~r/^[a-f0-9]{16}$/
    end

    test "two events with same shape but different durations get same fingerprint" do
      a =
        Fingerprint.compute(%{
          kind: :crash,
          module: "MyApp.Worker",
          level: :error,
          message: "** (DBConnection.ConnectionError) timeout 30000ms"
        })

      b =
        Fingerprint.compute(%{
          kind: :crash,
          module: "MyApp.Worker",
          level: :error,
          message: "** (DBConnection.ConnectionError) timeout 60000ms"
        })

      assert a == b
    end

    test "events with different modules get different fingerprints" do
      a = Fingerprint.compute(%{module: "ModA", message: "boom"})
      b = Fingerprint.compute(%{module: "ModB", message: "boom"})
      assert a != b
    end

    test "UUIDs in messages are normalized away" do
      a =
        Fingerprint.compute(%{
          message: "request 5e8e2a3a-1234-1234-1234-aaaabbbbcccc failed"
        })

      b =
        Fingerprint.compute(%{
          message: "request abcdef12-9999-9999-9999-aaaaaaaaaaaa failed"
        })

      assert a == b
    end
  end

  describe "normalize_message/1" do
    test "replaces UUIDs and durations" do
      out = Fingerprint.normalize_message("query 5e8e2a3a-1234-1234-1234-aaaabbbbcccc took 42ms")
      assert out =~ "<UUID>"
      assert out =~ "<DURATION>"
    end

    test "is nil-safe" do
      assert Fingerprint.normalize_message(nil) == ""
    end
  end
end

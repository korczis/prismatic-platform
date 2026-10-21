defmodule PrismaticVisitorIntelligence.GDPR.SubjectSessionsTest do
  @moduledoc """
  Unit tests for the parts of `GDPR.SubjectSessions` that need no database.
  Resolution against `visitor_sessions` is covered by `gdpr_database_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.GDPR.SubjectSessions

  describe "visitor_fingerprint/2" do
    test "is the first 16 hex characters of sha256(\"ip:ua\"), as the pipeline computes it" do
      expected =
        :sha256
        |> :crypto.hash("203.0.113.7:Mozilla/5.0")
        |> Base.encode16(case: :lower)
        |> binary_part(0, 16)

      assert SubjectSessions.visitor_fingerprint("203.0.113.7", "Mozilla/5.0") == expected
    end

    test "treats nil as the empty string, like the pipeline's interpolation" do
      assert SubjectSessions.visitor_fingerprint(nil, nil) ==
               SubjectSessions.visitor_fingerprint("", "")
    end
  end

  describe "canonical_uuid?/1" do
    test "accepts only the 36-character text form" do
      assert SubjectSessions.canonical_uuid?(Ecto.UUID.generate())
      refute SubjectSessions.canonical_uuid?("0123456789abcdef")
      refute SubjectSessions.canonical_uuid?(Ecto.UUID.bingenerate())
      refute SubjectSessions.canonical_uuid?("not-a-uuid-but-exactly-36-characters")
    end
  end

  describe "cached_session_keys/1" do
    test "returns the entries whose cached ip and user agent hash to the fingerprint" do
      ua = "Mozilla/5.0 (SubjectSessionsTest #{System.unique_integer([:positive])})"
      fingerprint = SubjectSessions.visitor_fingerprint("198.51.100.4", ua)
      own = Ecto.UUID.generate()
      neighbour = Ecto.UUID.generate()
      no_user_agent = Ecto.UUID.generate()

      put_entry(own, %{ip_address: "198.51.100.4", user_agent: ua})
      put_entry(neighbour, %{ip_address: "198.51.100.4", user_agent: ua <> " other"})
      put_entry(no_user_agent, %{ip_address: "198.51.100.4"})

      assert SubjectSessions.cached_session_keys(fingerprint) == [own]
    end
  end

  describe "database_error/2" do
    test "tags the exception module, message and operation" do
      exception = %Postgrex.Error{message: "boom"}

      assert {:database_error, %{operation: :export, exception: Postgrex.Error, message: message}} =
               SubjectSessions.database_error(:export, exception)

      assert message =~ "boom"
    end
  end

  defp put_entry(key, value) do
    :ok = Cache.put(:visitor_sessions, key, value)
    on_exit(fn -> Cache.delete(:visitor_sessions, key) end)
  end
end

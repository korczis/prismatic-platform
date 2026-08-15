defmodule PrismaticVisitorIntelligence.GDPR.TokenSecretTest do
  @moduledoc """
  Tests for `PrismaticVisitorIntelligence.GDPR.TokenSecret`, the fail-closed
  secret resolver for GDPR erasure/export authorization tokens (see the P0
  fix in DataDeletionService/DataExportService — token_forgery_test.exs).
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.GDPR.TokenSecret

  @env_key :gdpr_token_secret

  setup do
    previous = Application.get_env(:prismatic_visitor_intelligence, @env_key)

    on_exit(fn ->
      if previous do
        Application.put_env(:prismatic_visitor_intelligence, @env_key, previous)
      else
        Application.delete_env(:prismatic_visitor_intelligence, @env_key)
      end
    end)

    :ok
  end

  describe "fetch!/0" do
    test "returns the configured secret when it is a valid (>=32 byte) binary" do
      Application.put_env(:prismatic_visitor_intelligence, @env_key, String.duplicate("a", 32))

      assert TokenSecret.fetch!() == String.duplicate("a", 32)
    end

    test "raises when the secret is unset" do
      Application.delete_env(:prismatic_visitor_intelligence, @env_key)

      assert_raise RuntimeError, ~r/GDPR token secret is not configured/, fn ->
        TokenSecret.fetch!()
      end
    end

    test "raises when the secret is shorter than the minimum byte length" do
      Application.put_env(:prismatic_visitor_intelligence, @env_key, "too_short")

      assert_raise RuntimeError, ~r/GDPR token secret is not configured/, fn ->
        TokenSecret.fetch!()
      end
    end

    test "raises when the secret is not a binary" do
      Application.put_env(:prismatic_visitor_intelligence, @env_key, :not_a_binary)

      assert_raise RuntimeError, ~r/GDPR token secret is not configured/, fn ->
        TokenSecret.fetch!()
      end
    end
  end

  describe "deletion_authorization_salt/0 and export_authorization_salt/0" do
    test "each returns a stable, non-empty string" do
      deletion_salt = TokenSecret.deletion_authorization_salt()
      export_salt = TokenSecret.export_authorization_salt()

      assert is_binary(deletion_salt)
      assert deletion_salt != ""
      assert deletion_salt == TokenSecret.deletion_authorization_salt()

      assert is_binary(export_salt)
      assert export_salt != ""
      assert export_salt == TokenSecret.export_authorization_salt()
    end

    test "the two salts are distinct (erasure and export tokens must not be interchangeable)" do
      refute TokenSecret.deletion_authorization_salt() == TokenSecret.export_authorization_salt()
    end
  end
end

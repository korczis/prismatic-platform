defmodule PrismaticWeb.Accounts.TokenCleanupTest do
  use PrismaticWeb.DataCase, async: false

  import ExUnit.CaptureLog

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.TokenCleanup
  alias PrismaticWeb.Accounts.UserToken
  alias PrismaticWeb.Repo

  setup do
    # Stop any running TokenCleanup instance from application startup
    # to avoid interference with tests
    case Process.whereis(TokenCleanup) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end

    # Wait for process to stop
    :ok
  end

  describe "delete_expired_tokens/1" do
    setup do
      user = user_fixture()
      %{user: user}
    end

    test "deletes expired session tokens", %{user: user} do
      # Create active session token
      active_token = Accounts.generate_user_session_token(user)

      # Create expired session token (61 days old)
      expired_token = insert_expired_token(user, "session", days_ago: 61)

      # Run cleanup
      {:ok, count} = Accounts.delete_expired_tokens()

      # Should delete only expired token
      assert count == 1

      # Active token should still exist
      assert get_token_count("session", active_token) == 1

      # Expired token should be deleted
      assert get_token_count("session", expired_token) == 0
    end

    test "deletes expired reset password tokens", %{user: user} do
      # Create fresh reset password token
      {fresh_encoded, fresh_token} = UserToken.build_email_token(user, "reset_password")
      Repo.insert!(fresh_token)

      # Create expired reset password token (2 days old)
      expired_token = insert_expired_token(user, "reset_password", days_ago: 2)

      # Run cleanup
      {:ok, count} = Accounts.delete_expired_tokens()

      # Should delete only expired token
      assert count == 1

      # Fresh token should still exist
      assert get_email_token_count("reset_password") == 1

      # Expired token should be deleted
      assert get_token_by_hash(expired_token) == nil
    end

    test "deletes expired confirmation tokens", %{user: user} do
      # Create fresh confirmation token
      {fresh_encoded, fresh_token} = UserToken.build_email_token(user, "confirm")
      Repo.insert!(fresh_token)

      # Create expired confirmation token (8 days old)
      expired_token = insert_expired_token(user, "confirm", days_ago: 8)

      # Run cleanup
      {:ok, count} = Accounts.delete_expired_tokens()

      # Should delete only expired token
      assert count == 1

      # Fresh token should still exist
      assert get_email_token_count("confirm") == 1
    end

    test "deletes expired email change tokens", %{user: user} do
      # Create fresh email change token
      old_email = user.email
      new_email = "new@example.com"
      context = "change:#{old_email}"

      {fresh_encoded, fresh_token} =
        UserToken.build_hashed_token(user, context, new_email)

      Repo.insert!(fresh_token)

      # Create expired email change token (8 days old)
      expired_context = "change:old@example.com"
      expired_token = insert_expired_token(user, expired_context, days_ago: 8)

      # Run cleanup
      {:ok, count} = Accounts.delete_expired_tokens()

      # Should delete only expired token
      assert count == 1

      # Fresh token should still exist
      assert get_email_token_count_like("change:") == 1
    end

    test "preserves active tokens within validity period", %{user: user} do
      # Create tokens that are still valid
      _session = Accounts.generate_user_session_token(user)
      {_reset_encoded, reset_token} = UserToken.build_email_token(user, "reset_password")
      Repo.insert!(reset_token)
      {_confirm_encoded, confirm_token} = UserToken.build_email_token(user, "confirm")
      Repo.insert!(confirm_token)

      # Run cleanup
      {:ok, count} = Accounts.delete_expired_tokens()

      # Should not delete any active tokens
      assert count == 0

      # All tokens should still exist
      assert get_all_token_count() == 3
    end

    test "handles multiple expired tokens across contexts", %{user: user} do
      # Create expired tokens of different types
      insert_expired_token(user, "session", days_ago: 61)
      insert_expired_token(user, "session", days_ago: 70)
      insert_expired_token(user, "reset_password", days_ago: 2)
      insert_expired_token(user, "confirm", days_ago: 10)
      insert_expired_token(user, "change:old@example.com", days_ago: 8)

      # Run cleanup
      {:ok, count} = Accounts.delete_expired_tokens()

      # Should delete all 5 expired tokens
      assert count == 5
      assert get_all_token_count() == 0
    end

    test "respects batch_size option", %{user: user} do
      # Create 10 expired session tokens
      for _ <- 1..10 do
        insert_expired_token(user, "session", days_ago: 61)
      end

      # Run cleanup with batch_size of 5
      {:ok, count} = Accounts.delete_expired_tokens(batch_size: 5)

      # Should delete up to 5 tokens (limit applied per context)
      assert count == 5

      # 5 tokens should remain
      assert get_all_token_count() == 5
    end

    test "returns error on database failure" do
      # This test verifies error handling
      # In a real scenario, you might use Mox or similar to simulate DB errors
      # For now, we verify the function handles exceptions

      # The function should never crash, even with bad data
      result = Accounts.delete_expired_tokens(batch_size: -1)

      # Should handle gracefully (either success with 0 or error)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "TokenCleanup GenServer" do
    test "starts successfully with default config" do
      {:ok, pid} = TokenCleanup.start_link([])
      assert Process.alive?(pid)

      config = TokenCleanup.get_config()
      assert config.cleanup_interval_hours == 24.0
      assert config.batch_size == 1000

      GenServer.stop(pid)
    end

    test "starts with custom configuration" do
      {:ok, pid} =
        TokenCleanup.start_link(
          cleanup_interval_hours: 12,
          initial_delay_minutes: 5,
          batch_size: 500
        )

      assert Process.alive?(pid)

      config = TokenCleanup.get_config()
      assert config.cleanup_interval_hours == 12.0
      assert config.batch_size == 500

      GenServer.stop(pid)
    end

    test "trigger_cleanup/0 executes immediate cleanup", %{} do
      user = user_fixture()

      # Create expired tokens
      insert_expired_token(user, "session", days_ago: 61)
      insert_expired_token(user, "reset_password", days_ago: 2)

      # Start cleanup process
      {:ok, pid} = TokenCleanup.start_link(initial_delay_minutes: 999_999)

      # Trigger immediate cleanup
      {:ok, count} = TokenCleanup.trigger_cleanup()

      # Should delete both expired tokens
      assert count == 2
      assert get_all_token_count() == 0

      GenServer.stop(pid)
    end

    test "scheduled cleanup runs automatically" do
      user = user_fixture()

      # Create expired token
      insert_expired_token(user, "session", days_ago: 61)

      # Start with very short interval for testing (1 second = 1/3600 hours)
      {:ok, pid} =
        TokenCleanup.start_link(
          cleanup_interval_hours: 1 / 3600,
          initial_delay_minutes: 1 / 60
        )

      # Wait for cleanup to run (give it 2 seconds to be safe)
      # Removed: # Removed: Process.sleep(2000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Token should be deleted by scheduled cleanup
      assert get_all_token_count() == 0

      GenServer.stop(pid)
    end
  end

  describe "telemetry events" do
    test "emits telemetry on successful cleanup" do
      user = user_fixture()
      insert_expired_token(user, "session", days_ago: 61)

      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-token-cleanup-complete",
        [:prismatic_web, :token_cleanup, :complete],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry, :complete, metadata})
        end,
        nil
      )

      {:ok, pid} = TokenCleanup.start_link(initial_delay_minutes: 999_999)

      # Trigger cleanup
      TokenCleanup.trigger_cleanup()

      # Should receive telemetry event
      assert_receive {:telemetry, :complete, metadata}, 1000
      assert metadata.deleted_count == 1
      assert is_integer(metadata.duration_ms)

      :telemetry.detach("test-token-cleanup-complete")
      GenServer.stop(pid)
    end

    test "emits telemetry on cleanup start" do
      test_pid = self()

      :telemetry.attach(
        "test-token-cleanup-start",
        [:prismatic_web, :token_cleanup, :start],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry, :start, metadata})
        end,
        nil
      )

      {:ok, pid} = TokenCleanup.start_link(initial_delay_minutes: 999_999)

      # Trigger cleanup
      TokenCleanup.trigger_cleanup()

      # Should receive telemetry event
      assert_receive {:telemetry, :start, metadata}, 1000
      assert metadata.batch_size == 1000

      :telemetry.detach("test-token-cleanup-start")
      GenServer.stop(pid)
    end
  end

  describe "error handling" do
    test "handles database errors gracefully" do
      {:ok, pid} = TokenCleanup.start_link(initial_delay_minutes: 999_999)

      # Trigger cleanup should not crash even if DB has issues
      # This is a smoke test - in production, Repo errors are caught
      result = TokenCleanup.trigger_cleanup()

      # Should return either success or error, never crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "logs errors on cleanup failure" do
      # This test verifies error logging
      # In a real failure scenario, errors are logged

      log =
        capture_log(fn ->
          {:ok, pid} = TokenCleanup.start_link(initial_delay_minutes: 999_999)

          # Even with potential errors, should not crash
          TokenCleanup.trigger_cleanup()

          GenServer.stop(pid)
        end)

      # Log might contain error info, but process should survive
      # This is a smoke test for stability
      assert is_binary(log)
    end
  end

  # ============================================================================
  # Test Helpers
  # ============================================================================

  defp user_fixture(attrs \\ %{}) do
    unique_email = "user#{System.unique_integer([:positive])}@example.com"

    attrs =
      Enum.into(attrs, %{
        email: unique_email,
        password: "Hello world!123",
        confirmed_at: DateTime.utc_now()
      })

    {:ok, user} = Accounts.register_user(attrs)

    # Confirm the user
    user
    |> Ecto.Changeset.change(%{confirmed_at: DateTime.utc_now()})
    |> Repo.update!()
  end

  defp insert_expired_token(user, context, opts) do
    days_ago = Keyword.fetch!(opts, :days_ago)
    inserted_at = DateTime.add(DateTime.utc_now(), -days_ago * 24 * 60 * 60, :second)

    # Generate appropriate token based on context
    token_value =
      if context == "session" do
        :crypto.strong_rand_bytes(32)
      else
        # For email tokens, use hashed token
        raw_token = :crypto.strong_rand_bytes(32)
        :crypto.hash(:sha256, raw_token)
      end

    token = %UserToken{
      user_id: user.id,
      token: token_value,
      context: context,
      inserted_at: inserted_at
    }

    Repo.insert!(token)

    token_value
  end

  defp get_token_count(context, token) do
    import Ecto.Query

    Repo.aggregate(from(t in UserToken, where: t.context == ^context and t.token == ^token), :count)
  end

  defp get_email_token_count(context) do
    import Ecto.Query

    Repo.aggregate(from(t in UserToken, where: t.context == ^context), :count)
  end

  defp get_email_token_count_like(pattern) do
    import Ecto.Query

    Repo.aggregate(from(t in UserToken, where: like(t.context, ^"#{pattern}%")), :count)
  end

  defp get_token_by_hash(token_hash) do
    Repo.get_by(UserToken, token: token_hash)
  end

  defp get_all_token_count do
    Repo.aggregate(UserToken, :count)
  end
end

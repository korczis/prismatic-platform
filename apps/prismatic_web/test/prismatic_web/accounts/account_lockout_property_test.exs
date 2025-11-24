defmodule PrismaticWeb.Accounts.AccountLockoutPropertyTest do
  use PrismaticWeb.DataCase, async: true
  use ExUnitProperties

  import PrismaticWeb.AccountsFixtures

  alias PrismaticWeb.Accounts.AccountLockout
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Repo

  @max_attempts 5

  describe "property: failed login behavior" do
    property "failed logins never exceed lockout threshold without locking" do
      check all(
              attempts <- integer(0..100),
              max_runs: 50
            ) do
        user = user_fixture()

        # Reload fresh user for each attempt
        for _ <- 1..attempts do
          user = Repo.get!(User, user.id)
          {:ok, user} = AccountLockout.record_failed_login(user)
        end

        user = Repo.get!(User, user.id)

        if attempts >= @max_attempts do
          assert AccountLockout.account_locked?(user),
                 "User should be locked after #{attempts} attempts"

          assert user.failed_login_attempts >= @max_attempts
        else
          refute AccountLockout.account_locked?(user),
                 "User should not be locked after #{attempts} attempts"

          assert user.failed_login_attempts == attempts
        end

        # Cleanup
        Repo.delete(user)
      end
    end

    property "clearing failed logins always resets to zero" do
      check all(attempts <- integer(0..10), max_runs: 20) do
        user = user_fixture()

        # Record failures
        for _ <- 1..attempts do
          user = Repo.get!(User, user.id)
          {:ok, user} = AccountLockout.record_failed_login(user)
        end

        # Clear failures
        user = Repo.get!(User, user.id)
        {:ok, cleared_user} = AccountLockout.clear_failed_logins(user)

        assert cleared_user.failed_login_attempts == 0
        assert is_nil(cleared_user.last_failed_login_at)

        # Cleanup
        Repo.delete(cleared_user)
      end
    end
  end

  describe "property: lockout duration" do
    property "locked account has locked_until after locked_at" do
      check all(duration_minutes <- integer(1..1440), max_runs: 20) do
        user = user_fixture()

        {:ok, locked_user} = AccountLockout.lock_account(user, duration_minutes)

        assert DateTime.after?(locked_user.locked_until, locked_user.locked_at)

        # Cleanup
        Repo.delete(locked_user)
      end
    end

    property "time_until_unlock decreases over time" do
      check all(duration_minutes <- integer(5..60), max_runs: 10) do
        user = user_fixture()

        {:ok, locked_user} = AccountLockout.lock_account(user, duration_minutes)
        {:ok, initial_time} = AccountLockout.time_until_unlock(locked_user)

        # Sleep for 1 second
        # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

        {:ok, later_time} = AccountLockout.time_until_unlock(locked_user)

        assert later_time < initial_time,
               "Time until unlock should decrease (initial: #{initial_time}, later: #{later_time})"

        # Cleanup
        Repo.delete(locked_user)
      end
    end
  end

  describe "property: unlock behavior" do
    property "unlocking always clears all lockout fields" do
      check all(duration_minutes <- integer(1..120), max_runs: 20) do
        user = user_fixture()

        {:ok, locked_user} = AccountLockout.lock_account(user, duration_minutes)
        {:ok, unlocked_user} = AccountLockout.unlock_account(locked_user)

        assert is_nil(unlocked_user.locked_at)
        assert is_nil(unlocked_user.locked_until)
        assert unlocked_user.failed_login_attempts == 0
        assert is_nil(unlocked_user.last_failed_login_at)

        # Cleanup
        Repo.delete(unlocked_user)
      end
    end
  end

  describe "property: account_locked? consistency" do
    property "account_locked? is consistent with locked_until timestamp" do
      check all(
              is_future <- boolean(),
              offset_seconds <- integer(-7200..7200),
              max_runs: 50
            ) do
        user = user_fixture()

        now = DateTime.truncate(DateTime.utc_now(), :second)

        locked_until =
          if is_future do
            DateTime.add(now, abs(offset_seconds), :second)
          else
            DateTime.add(now, -abs(offset_seconds), :second)
          end

        user
        |> Ecto.Changeset.change(%{
          locked_at: DateTime.add(locked_until, -3600, :second),
          locked_until: locked_until
        })
        |> Repo.update!()

        user = Repo.get!(User, user.id)
        is_locked = AccountLockout.account_locked?(user)

        if is_future and offset_seconds > 0 do
          assert is_locked, "Account should be locked (locked_until in future)"
        else
          refute is_locked, "Account should not be locked (locked_until in past or zero)"
        end

        # Cleanup (with retry in case of auto-unlock race condition)
        try do
          user = Repo.get!(User, user.id)
          Repo.delete(user)
        rescue
          _e -> :ok
        end
      end
    end
  end

  describe "property: concurrent operations" do
    @tag timeout: 120_000
    property "concurrent failed logins maintain counter integrity" do
      check all(
              concurrent_attempts <- integer(5..50),
              max_runs: 10
            ) do
        user = user_fixture()

        # Spawn concurrent failed login attempts
        tasks =
          for _ <- 1..concurrent_attempts do
            Task.async(fn ->
              user = Repo.get!(User, user.id)
              AccountLockout.record_failed_login(user)
            end)
          end

        # Wait for all tasks
        results = Enum.map(tasks, &Task.await(&1, 30_000))

        # All should succeed
        assert Enum.all?(results, fn result ->
                 match?({:ok, _user}, result)
               end)

        # Reload and verify state
        final_user = Repo.get!(User, user.id)

        # Counter should be between 5 and concurrent_attempts
        # (some attempts may happen after lockout)
        assert final_user.failed_login_attempts >= @max_attempts
        assert final_user.failed_login_attempts <= concurrent_attempts

        # Should be locked
        assert AccountLockout.account_locked?(final_user)

        # Cleanup
        Repo.delete(final_user)
      end
    end
  end

  describe "property: idempotency" do
    property "multiple clears on same user are idempotent" do
      check all(clear_count <- integer(1..10), max_runs: 20) do
        user = user_fixture()

        # Record some failures
        {:ok, user} = AccountLockout.record_failed_login(user)
        {:ok, user} = AccountLockout.record_failed_login(user)

        # Clear multiple times
        final_user =
          Enum.reduce(1..clear_count, user, fn _, acc ->
            acc = Repo.get!(User, acc.id)
            {:ok, cleared} = AccountLockout.clear_failed_logins(acc)
            cleared
          end)

        assert final_user.failed_login_attempts == 0
        assert is_nil(final_user.last_failed_login_at)

        # Cleanup
        Repo.delete(final_user)
      end
    end

    property "multiple unlocks on same user are idempotent" do
      check all(unlock_count <- integer(1..10), max_runs: 20) do
        user = user_fixture()

        # Lock account
        {:ok, locked_user} = AccountLockout.lock_account(user, 60)

        # Unlock multiple times
        final_user =
          Enum.reduce(1..unlock_count, locked_user, fn _, acc ->
            acc = Repo.get!(User, acc.id)
            {:ok, unlocked} = AccountLockout.unlock_account(acc)
            unlocked
          end)

        assert is_nil(final_user.locked_at)
        assert is_nil(final_user.locked_until)
        assert final_user.failed_login_attempts == 0

        # Cleanup
        Repo.delete(final_user)
      end
    end
  end

  describe "property: state transitions" do
    property "lock -> unlock -> lock cycle maintains consistency" do
      check all(
              cycle_count <- integer(1..5),
              duration <- integer(30..120),
              max_runs: 10
            ) do
        user = user_fixture()

        final_user =
          Enum.reduce(1..cycle_count, user, fn _, acc ->
            acc = Repo.get!(User, acc.id)

            # Lock
            {:ok, locked} = AccountLockout.lock_account(acc, duration)
            assert AccountLockout.account_locked?(locked)

            # Unlock
            locked = Repo.get!(User, locked.id)
            {:ok, unlocked} = AccountLockout.unlock_account(locked)
            refute AccountLockout.account_locked?(unlocked)

            unlocked
          end)

        # Final state should be unlocked
        refute AccountLockout.account_locked?(final_user)

        # Cleanup
        Repo.delete(final_user)
      end
    end
  end

  describe "property: time_until_unlock correctness" do
    property "time_until_unlock matches locked_until - now" do
      check all(duration_seconds <- integer(10..3600), max_runs: 20) do
        user = user_fixture()

        now = DateTime.truncate(DateTime.utc_now(), :second)
        locked_until = DateTime.add(now, duration_seconds, :second)

        user
        |> Ecto.Changeset.change(%{
          locked_at: now,
          locked_until: locked_until
        })
        |> Repo.update!()

        user = Repo.get!(User, user.id)
        {:ok, reported_seconds} = AccountLockout.time_until_unlock(user)

        # Allow 2 second variance for execution time
        assert_in_delta reported_seconds, duration_seconds, 2

        # Cleanup
        Repo.delete(user)
      end
    end
  end

  describe "property: audit log integrity" do
    property "each failed login creates exactly one audit entry" do
      check all(attempts <- integer(1..10), max_runs: 10) do
        user = user_fixture()

        # Record failures
        for _ <- 1..attempts do
          user = Repo.get!(User, user.id)
          {:ok, user} = AccountLockout.record_failed_login(user)
        end

        # Count audit events
        audit_count =
          PrismaticWeb.Accounts.AuditEvent
          |> Repo.all()
          |> Enum.filter(&(&1.actor_id == user.id))
          |> Enum.filter(&(&1.event_type == "failed_login_attempt"))
          |> length()

        assert audit_count == attempts

        # Cleanup
        Repo.delete(user)
      end
    end
  end
end

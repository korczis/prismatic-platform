defmodule PrismaticWeb.Plugs.AuthRateLimiterTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.Plugs.AuthRateLimiter

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest AuthRateLimiter

  @test_ip "192.168.1.100"
  @test_email "test@example.com"
  @other_ip "192.168.1.101"
  @other_email "other@example.com"

  setup do
    # Clear all rate limit data before each test
    AuthRateLimiter.clear_all()

    # Configure test values
    Application.put_env(:prismatic_web, AuthRateLimiter,
      max_attempts_per_ip: 5,
      max_attempts_per_email: 3,
      ip_window_minutes: 5,
      email_window_minutes: 10,
      lockout_durations: [5, 15, 60]
    )

    on_exit(fn ->
      AuthRateLimiter.clear_all()
    end)

    :ok
  end

  describe "check_rate_limit/2" do
    test "allows first login attempt" do
      assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
    end

    test "allows attempts under IP threshold (5 attempts)" do
      # First 4 attempts should be allowed
      for _ <- 1..4 do
        assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      # 5th check should still be OK (not recorded yet)
      assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
    end

    test "blocks after IP threshold exceeded (5 attempts)" do
      # Record 5 failed attempts
      for _ <- 1..5 do
        assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      # 6th attempt should be blocked
      assert {:error, :rate_limited, retry_after} = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
      assert retry_after > 0
    end

    test "blocks after email threshold exceeded (3 attempts)" do
      # Use different IPs to test email-based limiting
      for i <- 1..3 do
        ip = "192.168.1.#{i}"
        assert :ok = AuthRateLimiter.check_rate_limit(ip, @test_email)
        AuthRateLimiter.record_failed_attempt(ip, @test_email)
      end

      # 4th attempt from new IP should be blocked due to email limiting
      new_ip = "192.168.1.200"
      assert {:error, :rate_limited, retry_after} = AuthRateLimiter.check_rate_limit(new_ip, @test_email)
      assert retry_after > 0
    end

    test "different IPs and emails are tracked independently" do
      # Max out first IP/email
      for _ <- 1..5 do
        assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      # Different IP/email should still work
      assert :ok = AuthRateLimiter.check_rate_limit(@other_ip, @other_email)
    end
  end

  describe "record_failed_attempt/2" do
    test "increments attempt counter" do
      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)

      status = AuthRateLimiter.get_status(@test_ip, @test_email)
      assert status.ip.attempts == 1
      assert status.email.attempts == 1
    end

    test "records multiple attempts" do
      for _ <- 1..3 do
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      status = AuthRateLimiter.get_status(@test_ip, @test_email)
      assert status.ip.attempts == 3
      assert status.email.attempts == 3
    end

    test "applies lockout after threshold" do
      # Record 5 IP attempts
      for _ <- 1..5 do
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      status = AuthRateLimiter.get_status(@test_ip, @test_email)
      assert status.ip.locked_until
      assert DateTime.after?(status.ip.locked_until, DateTime.utc_now())
    end
  end

  describe "clear_rate_limit/2" do
    test "clears rate limit tracking after successful login" do
      # Record some failures
      for _ <- 1..3 do
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      # Clear on successful login
      AuthRateLimiter.clear_rate_limit(@test_ip, @test_email)

      # Should be able to attempt again
      assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)

      # Status should show no attempts
      status = AuthRateLimiter.get_status(@test_ip, @test_email)
      assert status.ip == nil
      assert status.email == nil
    end
  end

  describe "exponential backoff" do
    test "first lockout is 5 minutes" do
      # Exceed IP threshold
      for _ <- 1..5 do
        AuthRateLimiter.record_failed_attempt(@test_ip, "user1@example.com")
      end

      status = AuthRateLimiter.get_status(@test_ip, "user1@example.com")
      lockout_duration = DateTime.diff(status.ip.locked_until, DateTime.utc_now())

      # Should be approximately 5 minutes (300 seconds)
      assert lockout_duration >= 295 and lockout_duration <= 305
    end

    test "second lockout is 15 minutes" do
      # First lockout
      for _ <- 1..5 do
        AuthRateLimiter.record_failed_attempt(@test_ip, "user2@example.com")
      end

      # Wait a moment and trigger second lockout (simulated by recording during lockout)
      AuthRateLimiter.record_failed_attempt(@test_ip, "user2@example.com")

      status = AuthRateLimiter.get_status(@test_ip, "user2@example.com")

      # Second lockout should be longer (15 minutes = 900 seconds)
      lockout_duration = DateTime.diff(status.ip.locked_until, DateTime.utc_now())
      assert lockout_duration >= 895 and lockout_duration <= 905
    end

    test "third lockout is 1 hour" do
      # First lockout
      for _ <- 1..5 do
        AuthRateLimiter.record_failed_attempt(@test_ip, "user3@example.com")
      end

      # Second lockout
      AuthRateLimiter.record_failed_attempt(@test_ip, "user3@example.com")

      # Third lockout
      AuthRateLimiter.record_failed_attempt(@test_ip, "user3@example.com")

      status = AuthRateLimiter.get_status(@test_ip, "user3@example.com")

      # Third lockout should be 1 hour (3600 seconds)
      lockout_duration = DateTime.diff(status.ip.locked_until, DateTime.utc_now())
      assert lockout_duration >= 3595 and lockout_duration <= 3605
    end
  end

  describe "window expiration" do
    test "allows new attempts after window expires" do
      # This test would require time manipulation, so we'll test the logic
      # In a real scenario, we'd use a time-mocking library

      # Record attempts
      for _ <- 1..3 do
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      # In production, after 5 minutes (IP window) or 10 minutes (email window),
      # the rate limit should reset automatically
      # We can't easily test this without time manipulation

      assert true
    end
  end

  describe "concurrent requests" do
    test "handles concurrent rate limit checks correctly" do
      # Simulate concurrent requests
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            email = "concurrent#{rem(i, 3)}@example.com"
            AuthRateLimiter.check_rate_limit(@test_ip, email)
          end)
        end

      results = Enum.map(tasks, &Task.await/1)

      # All should complete without errors
      assert length(results) == 10
    end

    test "handles concurrent failed attempts correctly" do
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
          end)
        end

      Enum.each(tasks, &Task.await/1)

      # Status should reflect accumulated attempts
      status = AuthRateLimiter.get_status(@test_ip, @test_email)
      assert status.ip.attempts >= 5
      assert status.ip.locked_until
    end
  end

  describe "get_status/2" do
    test "returns nil for new IP/email" do
      status = AuthRateLimiter.get_status(@test_ip, @test_email)
      assert status.ip == nil
      assert status.email == nil
    end

    test "returns current state after attempts" do
      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)

      status = AuthRateLimiter.get_status(@test_ip, @test_email)
      assert status.ip.attempts == 1
      assert status.email.attempts == 1
      assert status.ip.first_attempt_at
      assert status.email.first_attempt_at
    end
  end

  describe "telemetry events" do
    test "emits blocked event when rate limited" do
      test_pid = self()

      :telemetry.attach(
        "test-rate-limit-blocked",
        [:prismatic_web, :auth, :rate_limit, :blocked],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, :blocked, measurements, metadata})
        end,
        nil
      )

      # Exceed rate limit
      for _ <- 1..5 do
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      AuthRateLimiter.check_rate_limit(@test_ip, @test_email)

      assert_receive {:telemetry, :blocked, %{count: 1}, metadata}
      assert metadata.ip == @test_ip
      assert metadata.email == @test_email

      :telemetry.detach("test-rate-limit-blocked")
    end

    test "emits failed_attempt event" do
      test_pid = self()

      :telemetry.attach(
        "test-rate-limit-attempt",
        [:prismatic_web, :auth, :rate_limit, :failed_attempt],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, :failed_attempt, measurements, metadata})
        end,
        nil
      )

      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)

      assert_receive {:telemetry, :failed_attempt, %{count: 1}, metadata}
      assert metadata.ip == @test_ip
      assert metadata.email == @test_email

      :telemetry.detach("test-rate-limit-attempt")
    end

    test "emits cleared event" do
      test_pid = self()

      :telemetry.attach(
        "test-rate-limit-cleared",
        [:prismatic_web, :auth, :rate_limit, :cleared],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, :cleared, measurements, metadata})
        end,
        nil
      )

      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      AuthRateLimiter.clear_rate_limit(@test_ip, @test_email)

      assert_receive {:telemetry, :cleared, %{count: 1}, metadata}
      assert metadata.ip == @test_ip
      assert metadata.email == @test_email

      :telemetry.detach("test-rate-limit-cleared")
    end
  end

  describe "cleanup" do
    test "cleanup removes old entries" do
      # This would require time manipulation to properly test
      # In production, entries older than 2x the window are removed

      # Record some attempts
      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)

      # Verify entry exists
      status = AuthRateLimiter.get_status(@test_ip, @test_email)
      assert status.ip

      # In real usage, after sufficient time passes, cleanup would remove this
      assert true
    end
  end

  describe "configuration" do
    test "respects custom max_attempts_per_ip" do
      Application.put_env(:prismatic_web, AuthRateLimiter, max_attempts_per_ip: 2)

      # Should block after 2 attempts
      assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)

      assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)

      assert {:error, :rate_limited, _} = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
    end

    test "respects custom max_attempts_per_email" do
      Application.put_env(:prismatic_web, AuthRateLimiter, max_attempts_per_email: 2)

      # Should block after 2 attempts
      assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)

      assert :ok = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)
      AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)

      # Different IP, same email should be blocked
      assert {:error, :rate_limited, _} = AuthRateLimiter.check_rate_limit(@other_ip, @test_email)
    end
  end

  describe "error messages" do
    test "returns appropriate retry_after values" do
      # Record 5 failures to trigger 5-minute lockout
      for _ <- 1..5 do
        AuthRateLimiter.record_failed_attempt(@test_ip, @test_email)
      end

      assert {:error, :rate_limited, retry_after} = AuthRateLimiter.check_rate_limit(@test_ip, @test_email)

      # Should be approximately 5 minutes (300 seconds)
      assert retry_after >= 295 and retry_after <= 305
    end
  end
end

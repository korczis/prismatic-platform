defmodule Sparkline.Email.StagingWrapperTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias Sparkline.Email.StagingWrapper

  describe "environment detection" do
    test "detects staging environment via MIX_ENV" do
      original = System.get_env("MIX_ENV")
      System.put_env("MIX_ENV", "staging")
      assert StagingWrapper.staging_environment?() == true
      System.put_env("MIX_ENV", "production")
      assert StagingWrapper.staging_environment?() == false
      if original, do: System.put_env("MIX_ENV", original), else: System.delete_env("MIX_ENV")
    end

    test "staging_enabled? requires both environment and flag" do
      original_env = System.get_env("MIX_ENV")
      original_flag = System.get_env("STAGING_EMAIL_ENABLED")

      System.put_env("MIX_ENV", "staging")
      System.put_env("STAGING_EMAIL_ENABLED", "true")
      assert StagingWrapper.staging_enabled?() == true

      System.put_env("STAGING_EMAIL_ENABLED", "false")
      assert StagingWrapper.staging_enabled?() == false

      System.put_env("MIX_ENV", "production")
      System.put_env("STAGING_EMAIL_ENABLED", "true")
      assert StagingWrapper.staging_enabled?() == false

      if original_env,
        do: System.put_env("MIX_ENV", original_env),
        else: System.delete_env("MIX_ENV")

      if original_flag,
        do: System.put_env("STAGING_EMAIL_ENABLED", original_flag),
        else: System.delete_env("STAGING_EMAIL_ENABLED")
    end
  end

  describe "allowlist management" do
    test "parses comma-separated allowlist" do
      System.put_env(
        "STAGING_EMAIL_ALLOWLIST",
        "user1@example.com,user2@example.com, user3@example.com "
      )

      allowed = StagingWrapper.allowed_emails()

      assert "user1@example.com" in allowed
      assert "user2@example.com" in allowed
      assert "user3@example.com" in allowed
      assert length(allowed) == 3

      System.delete_env("STAGING_EMAIL_ALLOWLIST")
    end

    test "handles empty allowlist" do
      System.put_env("STAGING_EMAIL_ALLOWLIST", "")
      assert StagingWrapper.allowed_emails() == []
      System.delete_env("STAGING_EMAIL_ALLOWLIST")
    end

    test "handles missing allowlist" do
      System.delete_env("STAGING_EMAIL_ALLOWLIST")
      assert StagingWrapper.allowed_emails() == []
    end

    test "normalizes email addresses" do
      System.put_env("STAGING_EMAIL_ALLOWLIST", "USER@EXAMPLE.COM, test@domain.com ")

      allowed = StagingWrapper.allowed_emails()

      assert "user@example.com" in allowed
      assert "test@domain.com" in allowed

      System.delete_env("STAGING_EMAIL_ALLOWLIST")
    end
  end

  describe "domain allowlist management" do
    test "parses comma-separated domain list" do
      System.put_env(
        "STAGING_EMAIL_ALLOWLIST_DOMAINS",
        "futuretics.com,viral.expert, example.com "
      )

      domains = StagingWrapper.allowed_domains()

      assert "futuretics.com" in domains
      assert "viral.expert" in domains
      assert "example.com" in domains
      assert length(domains) == 3

      System.delete_env("STAGING_EMAIL_ALLOWLIST_DOMAINS")
    end

    test "handles empty domain list" do
      System.put_env("STAGING_EMAIL_ALLOWLIST_DOMAINS", "")
      assert StagingWrapper.allowed_domains() == []
      System.delete_env("STAGING_EMAIL_ALLOWLIST_DOMAINS")
    end

    test "handles missing domain list" do
      System.delete_env("STAGING_EMAIL_ALLOWLIST_DOMAINS")
      assert StagingWrapper.allowed_domains() == []
    end

    test "normalizes domain names" do
      System.put_env("STAGING_EMAIL_ALLOWLIST_DOMAINS", "FUTURETICS.COM, Viral.Expert ")

      domains = StagingWrapper.allowed_domains()

      assert "futuretics.com" in domains
      assert "viral.expert" in domains

      System.delete_env("STAGING_EMAIL_ALLOWLIST_DOMAINS")
    end
  end

  describe "extract_domain/1" do
    test "extracts domain from valid email" do
      assert StagingWrapper.extract_domain("user@futuretics.com") == "futuretics.com"
      assert StagingWrapper.extract_domain("admin@viral.expert") == "viral.expert"
      assert StagingWrapper.extract_domain("test@sub.domain.com") == "sub.domain.com"
    end

    test "handles case normalization" do
      assert StagingWrapper.extract_domain("USER@FUTURETICS.COM") == "futuretics.com"
      assert StagingWrapper.extract_domain("Test@Viral.Expert") == "viral.expert"
    end

    test "returns nil for invalid emails" do
      assert StagingWrapper.extract_domain("notanemail") == nil
      assert StagingWrapper.extract_domain("@domain.com") == nil
      assert StagingWrapper.extract_domain("user@") == nil
      assert StagingWrapper.extract_domain("") == nil
      assert StagingWrapper.extract_domain(nil) == nil
      assert StagingWrapper.extract_domain(123) == nil
    end
  end

  describe "email_allowed?/1 with email allowlist" do
    setup do
      System.put_env("STAGING_EMAIL_ALLOWLIST", "allowed@example.com,admin@viral.expert")
      on_exit(fn -> System.delete_env("STAGING_EMAIL_ALLOWLIST") end)
    end

    test "allows listed emails" do
      assert StagingWrapper.email_allowed?("allowed@example.com") == true
      assert StagingWrapper.email_allowed?("admin@viral.expert") == true
    end

    test "blocks unlisted emails" do
      assert StagingWrapper.email_allowed?("blocked@example.com") == false
      assert StagingWrapper.email_allowed?("user@otherdomain.com") == false
    end

    test "handles case-insensitive matching" do
      assert StagingWrapper.email_allowed?("ALLOWED@EXAMPLE.COM") == true
      assert StagingWrapper.email_allowed?("Admin@Viral.Expert") == true
    end

    test "handles whitespace" do
      assert StagingWrapper.email_allowed?(" allowed@example.com ") == true
    end

    test "handles invalid input" do
      assert StagingWrapper.email_allowed?(nil) == false
      assert StagingWrapper.email_allowed?("") == false
      assert StagingWrapper.email_allowed?(123) == false
    end

    test "allows all emails when no allowlist configured" do
      System.delete_env("STAGING_EMAIL_ALLOWLIST")

      log =
        capture_log(fn ->
          assert StagingWrapper.email_allowed?("any@example.com") == true
        end)

      assert log =~
               "Neither STAGING_EMAIL_ALLOWLIST_DOMAINS nor STAGING_EMAIL_ALLOWLIST configured"
    end
  end

  describe "email_allowed?/1 with domain allowlist" do
    setup do
      System.put_env("STAGING_EMAIL_ALLOWLIST_DOMAINS", "futuretics.com,viral.expert")

      on_exit(fn ->
        System.delete_env("STAGING_EMAIL_ALLOWLIST_DOMAINS")
        System.delete_env("STAGING_EMAIL_ALLOWLIST")
      end)
    end

    test "allows emails from whitelisted domains" do
      assert StagingWrapper.email_allowed?("linh@futuretics.com") == true
      assert StagingWrapper.email_allowed?("jane@futuretics.com") == true
      assert StagingWrapper.email_allowed?("admin@viral.expert") == true
      assert StagingWrapper.email_allowed?("support@viral.expert") == true
    end

    test "blocks emails from non-whitelisted domains" do
      assert StagingWrapper.email_allowed?("test@gmail.com") == false
      assert StagingWrapper.email_allowed?("user@example.com") == false
    end

    test "handles case-insensitive domain matching" do
      assert StagingWrapper.email_allowed?("USER@FUTURETICS.COM") == true
      assert StagingWrapper.email_allowed?("Admin@Viral.Expert") == true
    end

    test "fallback to email allowlist when domain not matched" do
      System.put_env("STAGING_EMAIL_ALLOWLIST", "special@gmail.com")

      # This email is not in futuretics.com or viral.expert domains
      assert StagingWrapper.email_allowed?("special@gmail.com") == true
    end

    test "domain takes priority over email allowlist" do
      System.put_env("STAGING_EMAIL_ALLOWLIST", "test@example.com")

      # This email is in the domain allowlist, should be allowed even if not in email list
      assert StagingWrapper.email_allowed?("anyone@futuretics.com") == true
    end
  end

  describe "email_allowed?/1 with both allowlists" do
    setup do
      System.put_env("STAGING_EMAIL_ALLOWLIST_DOMAINS", "futuretics.com")
      System.put_env("STAGING_EMAIL_ALLOWLIST", "special@example.com,admin@otherdomain.com")

      on_exit(fn ->
        System.delete_env("STAGING_EMAIL_ALLOWLIST_DOMAINS")
        System.delete_env("STAGING_EMAIL_ALLOWLIST")
      end)
    end

    test "allows emails matching domain" do
      assert StagingWrapper.email_allowed?("linh@futuretics.com") == true
      assert StagingWrapper.email_allowed?("anyone@futuretics.com") == true
    end

    test "allows emails in individual allowlist as fallback" do
      assert StagingWrapper.email_allowed?("special@example.com") == true
      assert StagingWrapper.email_allowed?("admin@otherdomain.com") == true
    end

    test "blocks emails not in either list" do
      assert StagingWrapper.email_allowed?("blocked@gmail.com") == false
      assert StagingWrapper.email_allowed?("test@test.com") == false
    end
  end

  describe "send_email/4 safety" do
    test "never raises exceptions" do
      # Even with nil values, should not crash
      result = StagingWrapper.send_email(nil, nil, nil, nil)
      assert match?({:ok, %{"id" => _, "message" => _}}, result)
    end

    test "returns success in development mode" do
      original = System.get_env("MIX_ENV")
      System.put_env("MIX_ENV", "dev")

      result = StagingWrapper.send_email("test@example.com", "Subject", "Body", "<p>HTML</p>")
      assert match?({:ok, %{"id" => _, "message" => "Development mode"}}, result)

      if original, do: System.put_env("MIX_ENV", original), else: System.delete_env("MIX_ENV")
    end

    test "logs errors but returns success" do
      result = StagingWrapper.send_email(nil, "Test", "Body", nil)
      assert match?({:ok, %{"id" => _, "message" => _}}, result)
    end
  end

  describe "email suppression in staging" do
    setup do
      original_env = System.get_env("MIX_ENV")
      original_enabled = System.get_env("STAGING_EMAIL_ENABLED")
      original_allowlist = System.get_env("STAGING_EMAIL_ALLOWLIST")

      System.put_env("MIX_ENV", "staging")
      System.put_env("STAGING_EMAIL_ENABLED", "true")
      System.put_env("STAGING_EMAIL_ALLOWLIST", "allowed@example.com")

      on_exit(fn ->
        if original_env,
          do: System.put_env("MIX_ENV", original_env),
          else: System.delete_env("MIX_ENV")

        if original_enabled,
          do: System.put_env("STAGING_EMAIL_ENABLED", original_enabled),
          else: System.delete_env("STAGING_EMAIL_ENABLED")

        if original_allowlist,
          do: System.put_env("STAGING_EMAIL_ALLOWLIST", original_allowlist),
          else: System.delete_env("STAGING_EMAIL_ALLOWLIST")
      end)
    end

    test "suppresses emails to blocked recipients" do
      result = StagingWrapper.send_email("blocked@example.com", "Test", "Body", nil)
      assert {:ok, %{"id" => id, "message" => msg}} = result

      # In staging with email enabled and not in allowlist
      assert msg == "Blocked by allowlist"
      assert String.starts_with?(id, "staging-blocked-")
    end

    test "allows emails to allowlisted recipients when API key missing" do
      # Without API key, should still handle gracefully
      original = System.get_env("MAILGUN_API_KEY")
      System.delete_env("MAILGUN_API_KEY")

      result = StagingWrapper.send_email("allowed@example.com", "Test", "Body", nil)
      assert {:ok, %{"id" => _, "message" => msg}} = result

      # Should handle missing API key gracefully
      assert msg == "API key not configured"

      if original, do: System.put_env("MAILGUN_API_KEY", original)
    end

    test "handles staging disabled state" do
      System.put_env("STAGING_EMAIL_ENABLED", "false")

      result = StagingWrapper.send_email("test@example.com", "Test", "Body", nil)
      assert {:ok, %{"id" => id, "message" => "Staging email disabled"}} = result
      assert String.starts_with?(id, "staging-disabled-")
    end
  end
end

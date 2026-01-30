defmodule PrismaticOsintCore.Infrastructure.SecurityAuditTest do
  @moduledoc """
  Tests for SecurityAudit production hardening module.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Infrastructure.SecurityAudit

  describe "validate_query/2 - domain validation" do
    test "accepts valid domains" do
      assert {:ok, "example.com"} = SecurityAudit.validate_query("example.com", :domain)
      assert {:ok, "sub.example.com"} = SecurityAudit.validate_query("sub.example.com", :domain)

      assert {:ok, "a.b.c.example.co.uk"} =
               SecurityAudit.validate_query("A.B.C.Example.Co.UK", :domain)
    end

    test "rejects nil and empty inputs" do
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query(nil, :domain)
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("", :domain)
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("   ", :domain)
    end

    test "rejects invalid domain formats" do
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("-example.com", :domain)
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("example-.com", :domain)
    end

    test "lowercases domains" do
      assert {:ok, "example.com"} = SecurityAudit.validate_query("EXAMPLE.COM", :domain)
    end
  end

  describe "validate_query/2 - IP address validation" do
    test "accepts valid IPv4 addresses" do
      assert {:ok, "8.8.8.8"} = SecurityAudit.validate_query("8.8.8.8", :ip_address)
      assert {:ok, "192.168.1.1"} = SecurityAudit.validate_query("192.168.1.1", :ip_address)
      assert {:ok, "10.0.0.1"} = SecurityAudit.validate_query("10.0.0.1", :ip_address)
    end

    test "accepts valid IPv6 addresses" do
      assert {:ok, "::1"} = SecurityAudit.validate_query("::1", :ip_address)
      assert {:ok, "2001:db8::1"} = SecurityAudit.validate_query("2001:db8::1", :ip_address)
    end

    test "rejects invalid IP addresses" do
      assert {:error, :invalid_input, _} =
               SecurityAudit.validate_query("999.999.999.999", :ip_address)

      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("not-an-ip", :ip_address)
    end
  end

  describe "validate_query/2 - email validation" do
    test "accepts valid emails" do
      assert {:ok, "user@example.com"} = SecurityAudit.validate_query("user@example.com", :email)

      assert {:ok, "user.name+tag@example.co.uk"} =
               SecurityAudit.validate_query("User.Name+Tag@Example.CO.UK", :email)
    end

    test "rejects invalid emails" do
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("not-an-email", :email)
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("@example.com", :email)
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("user@", :email)
    end
  end

  describe "validate_query/2 - company name validation" do
    test "accepts valid company names" do
      assert {:ok, _} = SecurityAudit.validate_query("Acme Corporation", :company_name)
      assert {:ok, _} = SecurityAudit.validate_query("O'Brien & Associates", :company_name)
      assert {:ok, _} = SecurityAudit.validate_query("Smith, Jones (UK)", :company_name)
    end

    test "strips dangerous characters" do
      {:ok, sanitized} =
        SecurityAudit.validate_query("Company <script>alert(1)</script>", :company_name)

      refute String.contains?(sanitized, "<script>")
    end

    test "rejects too-short names" do
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("A", :company_name)
    end
  end

  describe "validate_query/2 - LEI validation" do
    test "accepts valid LEI formats" do
      assert {:ok, "529900T8BM49AURSDO55"} =
               SecurityAudit.validate_query("529900T8BM49AURSDO55", :lei)
    end

    test "uppercases LEI" do
      assert {:ok, "529900T8BM49AURSDO55"} =
               SecurityAudit.validate_query("529900t8bm49aursdo55", :lei)
    end

    test "rejects invalid LEI formats" do
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("too-short", :lei)

      assert {:error, :invalid_input, _} =
               SecurityAudit.validate_query("529900T8BM49AURSDO5!", :lei)
    end
  end

  describe "validate_query/2 - CELEX number validation" do
    test "accepts valid CELEX numbers" do
      assert {:ok, "32025R1234"} = SecurityAudit.validate_query("32025R1234", :celex_number)
      assert {:ok, "62024CJ0123"} = SecurityAudit.validate_query("62024CJ0123", :celex_number)
    end

    test "rejects invalid CELEX formats" do
      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("invalid", :celex_number)
    end
  end

  describe "validate_query/2 - injection detection" do
    test "detects SQL injection attempts" do
      assert {:error, :invalid_input, msg} =
               SecurityAudit.validate_query("SELECT * FROM users", :search_query)

      assert String.contains?(msg, "SQL injection")

      assert {:error, :invalid_input, _} =
               SecurityAudit.validate_query("'; DROP TABLE users; --", :search_query)

      assert {:error, :invalid_input, _} = SecurityAudit.validate_query("1 OR 1=1", :search_query)
    end

    test "detects XSS attempts" do
      assert {:error, :invalid_input, msg} =
               SecurityAudit.validate_query("<script>alert('xss')</script>", :search_query)

      assert String.contains?(msg, "XSS")

      assert {:error, :invalid_input, _} =
               SecurityAudit.validate_query("javascript:void(0)", :search_query)
    end

    test "detects command injection attempts" do
      assert {:error, :invalid_input, msg} =
               SecurityAudit.validate_query("test; rm -rf /", :search_query)

      assert String.contains?(msg, "command injection")
    end

    test "allows legitimate search queries" do
      assert {:ok, _} =
               SecurityAudit.validate_query("artificial intelligence regulation", :search_query)

      assert {:ok, _} = SecurityAudit.validate_query("company name 2025", :search_query)
      assert {:ok, _} = SecurityAudit.validate_query("GDPR compliance", :search_query)
    end
  end

  describe "validate_params/2" do
    test "validates all parameters" do
      params = %{domain: "example.com", email: "user@example.com"}
      schema = %{domain: :domain, email: :email}

      assert {:ok, sanitized} = SecurityAudit.validate_params(params, schema)
      assert sanitized.domain == "example.com"
      assert sanitized.email == "user@example.com"
    end

    test "returns errors for invalid parameters" do
      params = %{domain: "<script>", email: "not-an-email"}
      schema = %{domain: :domain, email: :email}

      assert {:error, :invalid_input, errors} = SecurityAudit.validate_params(params, schema)
      assert Map.has_key?(errors, :domain)
      assert Map.has_key?(errors, :email)
    end
  end

  describe "mask_sensitive/1" do
    test "masks API keys" do
      data = %{api_key: "***REMOVED***", name: "Test"}
      masked = SecurityAudit.mask_sensitive(data)

      assert masked.name == "Test"
      refute masked.api_key == "***REMOVED***"
      assert String.contains?(masked.api_key, "***") or String.contains?(masked.api_key, "...")
    end

    test "masks passwords" do
      data = %{password: "supersecret123", username: "admin"}
      masked = SecurityAudit.mask_sensitive(data)

      assert masked.username == "admin"
      refute masked.password == "supersecret123"
    end

    test "masks nested sensitive data" do
      data = %{config: %{api_key: "secret", host: "localhost"}}
      masked = SecurityAudit.mask_sensitive(data)

      assert masked.config.host == "localhost"
      refute masked.config.api_key == "secret"
    end

    test "leaves non-sensitive data unchanged" do
      data = %{name: "Company", country: "CZ", count: 42}
      masked = SecurityAudit.mask_sensitive(data)

      assert masked == data
    end
  end

  describe "fingerprint/1" do
    test "generates consistent fingerprints" do
      request = %{source: "test", query: "example.com"}
      fp1 = SecurityAudit.fingerprint(request)
      fp2 = SecurityAudit.fingerprint(request)

      assert fp1 == fp2
      assert String.length(fp1) == 16
    end

    test "generates different fingerprints for different requests" do
      fp1 = SecurityAudit.fingerprint(%{source: "test1"})
      fp2 = SecurityAudit.fingerprint(%{source: "test2"})

      refute fp1 == fp2
    end
  end

  describe "validate_api_key/1" do
    test "accepts valid API keys" do
      assert :ok = SecurityAudit.validate_api_key("***REMOVED***")
      assert :ok = SecurityAudit.validate_api_key("abcdefgh")
    end

    test "rejects nil and short keys" do
      assert {:error, :invalid_api_key} = SecurityAudit.validate_api_key(nil)
      assert {:error, :invalid_api_key} = SecurityAudit.validate_api_key("short")
    end

    test "rejects keys with whitespace" do
      assert {:error, :invalid_api_key} = SecurityAudit.validate_api_key("key with spaces")
      assert {:error, :invalid_api_key} = SecurityAudit.validate_api_key("key\nwith\nnewlines")
    end
  end

  describe "log_event/2" do
    test "logs security events" do
      assert :ok = SecurityAudit.log_event(:investigation_started, %{source: "test"})
      assert :ok = SecurityAudit.log_event(:api_key_used, %{api_key: "secret123"})
    end

    test "masks sensitive data in logs" do
      # Should not crash even with sensitive data
      assert :ok =
               SecurityAudit.log_event(:sensitive_data_accessed, %{
                 password: "secret",
                 api_key: "sk-12345",
                 user: "admin"
               })
    end
  end
end

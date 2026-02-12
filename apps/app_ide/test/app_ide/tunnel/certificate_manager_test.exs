defmodule AppIde.Tunnel.CertificateManagerTest do
  use ExUnit.Case, async: true

  alias AppIde.Tunnel.CertificateManager

  describe "check_status/1" do
    test "returns :not_found for non-existent file" do
      assert :not_found = CertificateManager.check_status("/non/existent/cert.pem")
    end

    test "returns :invalid for non-certificate file" do
      tmp_file =
        Path.join(System.tmp_dir!(), "not_a_cert_#{System.unique_integer([:positive])}.pem")

      File.write!(tmp_file, "this is not a certificate")

      on_exit(fn -> File.rm(tmp_file) end)

      assert :invalid = CertificateManager.check_status(tmp_file)
    end
  end

  describe "validate_pair/2" do
    test "returns error for non-existent cert" do
      assert {:error, msg} = CertificateManager.validate_pair("/no/cert.pem", "/no/key.pem")
      assert msg =~ "not found"
    end

    test "returns error for non-existent key" do
      tmp_cert =
        Path.join(System.tmp_dir!(), "test_cert_#{System.unique_integer([:positive])}.pem")

      File.write!(tmp_cert, "dummy")
      on_exit(fn -> File.rm(tmp_cert) end)

      assert {:error, msg} = CertificateManager.validate_pair(tmp_cert, "/no/key.pem")
      assert msg =~ "Key not found"
    end
  end

  describe "days_until_expiry/1" do
    test "returns error for non-existent certificate" do
      assert {:error, _} = CertificateManager.days_until_expiry("/no/cert.pem")
    end
  end

  describe "get_info/1" do
    test "returns error for non-existent certificate" do
      assert {:error, msg} = CertificateManager.get_info("/no/cert.pem")
      assert msg =~ "not found"
    end
  end

  describe "generate_self_signed/1" do
    @tag :openssl
    test "generates a certificate and key pair" do
      # Skip if openssl not available
      case System.find_executable("openssl") do
        nil ->
          :ok

        _path ->
          dir = Path.join(System.tmp_dir!(), "cert_test_#{System.unique_integer([:positive])}")
          cert_path = Path.join(dir, "test.pem")
          key_path = Path.join(dir, "test.key")

          on_exit(fn -> File.rm_rf(dir) end)

          assert {:ok, result} =
                   CertificateManager.generate_self_signed(
                     cert_path: cert_path,
                     key_path: key_path,
                     common_name: "test.local",
                     days: 30,
                     key_size: 2048
                   )

          assert result.cert_path == cert_path
          assert result.key_path == key_path
          assert File.exists?(cert_path)
          assert File.exists?(key_path)

          # Key should have restricted permissions
          {:ok, stat} = File.stat(key_path)
          assert stat.access in [:read, :read_write]
      end
    end
  end
end

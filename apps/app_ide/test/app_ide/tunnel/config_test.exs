defmodule AppIde.Tunnel.ConfigTest do
  use ExUnit.Case, async: true

  alias AppIde.Tunnel.Config

  describe "new/1" do
    test "creates stunnel config with valid options" do
      assert {:ok, config} =
               Config.new(
                 provider: :stunnel,
                 listen_port: 4443,
                 connect_port: 4006,
                 cert_path: "/etc/stunnel/cert.pem",
                 key_path: "/etc/stunnel/key.pem"
               )

      assert config.provider == :stunnel
      assert config.listen_port == 4443
      assert config.connect_port == 4006
      assert config.cert_path == "/etc/stunnel/cert.pem"
      assert config.key_path == "/etc/stunnel/key.pem"
      assert config.auth_required == true
      assert config.tls_version == "TLSv1.2"
    end

    test "creates cloudflare config with valid options" do
      assert {:ok, config} =
               Config.new(
                 provider: :cloudflare,
                 cloudflare_token: "test-token-123",
                 cloudflare_hostname: "ide.example.com",
                 connect_port: 4006
               )

      assert config.provider == :cloudflare
      assert config.cloudflare_token == "test-token-123"
      assert config.cloudflare_hostname == "ide.example.com"
    end

    test "creates tailscale config with valid options" do
      assert {:ok, config} =
               Config.new(
                 provider: :tailscale,
                 tailscale_hostname: "appide",
                 listen_port: 443
               )

      assert config.provider == :tailscale
      assert config.tailscale_hostname == "appide"
    end

    test "uses default values for optional fields" do
      assert {:ok, config} =
               Config.new(
                 provider: :tailscale,
                 listen_port: 4443,
                 connect_port: 4006
               )

      assert config.listen_host == "0.0.0.0"
      assert config.connect_host == "127.0.0.1"
      assert config.auth_required == true
      assert config.verify_peer == true
      assert config.extra_opts == %{}
    end

    test "rejects missing provider" do
      assert {:error, msg} = Config.new(listen_port: 4443, connect_port: 4006)
      assert msg =~ "provider is required"
    end

    test "rejects invalid provider" do
      assert {:error, msg} =
               Config.new(
                 provider: :invalid,
                 listen_port: 4443,
                 connect_port: 4006
               )

      assert msg =~ "invalid provider"
    end

    test "rejects invalid port numbers" do
      assert {:error, msg} =
               Config.new(
                 provider: :tailscale,
                 listen_port: 0,
                 connect_port: 4006
               )

      assert msg =~ "listen_port"

      assert {:error, msg} =
               Config.new(
                 provider: :tailscale,
                 listen_port: 4443,
                 connect_port: 70_000
               )

      assert msg =~ "connect_port"
    end

    test "rejects stunnel without cert_path" do
      assert {:error, msg} =
               Config.new(
                 provider: :stunnel,
                 key_path: "/etc/stunnel/key.pem"
               )

      assert msg =~ "cert_path"
    end

    test "rejects stunnel without key_path" do
      assert {:error, msg} =
               Config.new(
                 provider: :stunnel,
                 cert_path: "/etc/stunnel/cert.pem"
               )

      assert msg =~ "key_path"
    end

    test "rejects cert_path with path traversal" do
      assert {:error, msg} =
               Config.new(
                 provider: :stunnel,
                 cert_path: "/etc/../../../etc/passwd",
                 key_path: "/etc/stunnel/key.pem"
               )

      assert msg =~ "path traversal"
    end

    test "rejects key_path with path traversal" do
      assert {:error, msg} =
               Config.new(
                 provider: :stunnel,
                 cert_path: "/etc/stunnel/cert.pem",
                 key_path: "/etc/../../../secret"
               )

      assert msg =~ "path traversal"
    end

    test "rejects cloudflare without token" do
      assert {:error, msg} = Config.new(provider: :cloudflare)
      assert msg =~ "cloudflare_token"
    end
  end

  describe "generate_stunnel_conf/1" do
    test "generates valid stunnel configuration" do
      {:ok, config} =
        Config.new(
          provider: :stunnel,
          listen_port: 4443,
          connect_port: 4006,
          cert_path: "/certs/dev.pem",
          key_path: "/certs/dev.key",
          listen_host: "0.0.0.0",
          connect_host: "127.0.0.1"
        )

      assert {:ok, conf} = Config.generate_stunnel_conf(config)

      assert conf =~ "accept = 0.0.0.0:4443"
      assert conf =~ "connect = 127.0.0.1:4006"
      assert conf =~ "cert = /certs/dev.pem"
      assert conf =~ "key = /certs/dev.key"
      assert conf =~ "sslVersion = TLSv1.2"
      assert conf =~ "NO_SSLv2"
      assert conf =~ "NO_SSLv3"
      assert conf =~ "[appide]"
    end

    test "includes CA file when configured" do
      {:ok, config} =
        Config.new(
          provider: :stunnel,
          cert_path: "/certs/dev.pem",
          key_path: "/certs/dev.key",
          ca_path: "/certs/ca.pem"
        )

      assert {:ok, conf} = Config.generate_stunnel_conf(config)
      assert conf =~ "CAfile = /certs/ca.pem"
    end

    test "returns error for non-stunnel provider" do
      {:ok, config} =
        Config.new(
          provider: :tailscale,
          listen_port: 443
        )

      assert {:error, msg} = Config.generate_stunnel_conf(config)
      assert msg =~ "requires stunnel provider"
    end
  end

  describe "generate_cloudflare_conf/1" do
    test "generates valid cloudflare configuration" do
      {:ok, config} =
        Config.new(
          provider: :cloudflare,
          cloudflare_token: "test-token",
          cloudflare_hostname: "ide.example.com",
          connect_port: 4006
        )

      assert {:ok, conf} = Config.generate_cloudflare_conf(config)

      assert conf =~ "hostname: ide.example.com"
      assert conf =~ "service: http://127.0.0.1:4006"
      assert conf =~ "tunnel: appide-tunnel"
      assert conf =~ "http_status:404"
    end

    test "returns error for non-cloudflare provider" do
      {:ok, config} = Config.new(provider: :tailscale)

      assert {:error, msg} = Config.generate_cloudflare_conf(config)
      assert msg =~ "requires cloudflare provider"
    end
  end

  describe "generate_tailscale_conf/1" do
    test "generates valid tailscale configuration" do
      {:ok, config} =
        Config.new(
          provider: :tailscale,
          tailscale_hostname: "my-ide",
          listen_port: 443,
          connect_port: 4006
        )

      assert {:ok, conf} = Config.generate_tailscale_conf(config)

      # JSON format
      parsed = Jason.decode!(conf)
      assert parsed["hostname"] == "my-ide"
      assert Map.has_key?(parsed, "serve")
      assert Map.has_key?(parsed, "funnel")
    end

    test "uses default hostname when not specified" do
      {:ok, config} = Config.new(provider: :tailscale, listen_port: 443)

      assert {:ok, conf} = Config.generate_tailscale_conf(config)
      parsed = Jason.decode!(conf)
      assert parsed["hostname"] == "appide"
    end

    test "returns error for non-tailscale provider" do
      {:ok, config} =
        Config.new(
          provider: :stunnel,
          cert_path: "/cert.pem",
          key_path: "/key.pem"
        )

      assert {:error, msg} = Config.generate_tailscale_conf(config)
      assert msg =~ "requires tailscale provider"
    end
  end

  describe "generate/1" do
    test "dispatches to correct generator based on provider" do
      {:ok, stunnel} =
        Config.new(provider: :stunnel, cert_path: "/c.pem", key_path: "/k.pem")

      {:ok, cloudflare} =
        Config.new(provider: :cloudflare, cloudflare_token: "tok")

      {:ok, tailscale} = Config.new(provider: :tailscale)

      assert {:ok, _} = Config.generate(stunnel)
      assert {:ok, _} = Config.generate(cloudflare)
      assert {:ok, _} = Config.generate(tailscale)
    end
  end

  describe "write_config/2" do
    test "writes configuration to file" do
      {:ok, config} = Config.new(provider: :tailscale, listen_port: 443)

      output_path =
        Path.join(System.tmp_dir!(), "appide_test_#{System.unique_integer([:positive])}.json")

      on_exit(fn -> File.rm(output_path) end)

      assert :ok = Config.write_config(config, output_path)
      assert File.exists?(output_path)

      content = File.read!(output_path)
      assert Jason.decode!(content)["hostname"] == "appide"
    end

    test "creates parent directories" do
      {:ok, config} = Config.new(provider: :tailscale)

      dir = Path.join(System.tmp_dir!(), "appide_test_deep_#{System.unique_integer([:positive])}")
      output_path = Path.join([dir, "sub", "config.json"])

      on_exit(fn -> File.rm_rf(dir) end)

      assert :ok = Config.write_config(config, output_path)
      assert File.exists?(output_path)
    end
  end
end

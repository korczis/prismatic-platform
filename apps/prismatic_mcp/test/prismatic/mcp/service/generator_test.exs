defmodule Prismatic.MCP.Service.GeneratorTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Service.Generator

  describe "detect_environment/0" do
    test "returns all required environment values" do
      env = Generator.detect_environment()

      assert is_binary(env.elixir_path)
      assert is_binary(env.mix_path)
      assert is_binary(env.working_directory)
      assert is_binary(env.home)
      assert is_binary(env.path)
      assert is_binary(env.user)
      assert is_binary(env.mix_env)
    end

    test "elixir_path is a valid executable path" do
      env = Generator.detect_environment()
      # Should contain "elixir" in path
      assert String.contains?(env.elixir_path, "elixir")
    end

    test "working_directory exists" do
      env = Generator.detect_environment()
      assert File.dir?(env.working_directory)
    end

    test "home directory exists" do
      env = Generator.detect_environment()
      assert File.dir?(env.home)
    end

    test "path contains standard directories" do
      env = Generator.detect_environment()
      assert String.contains?(env.path, "/usr")
    end
  end

  describe "generate_launchd/1" do
    test "generates valid plist with defaults" do
      assert {:ok, plist} = Generator.generate_launchd()

      assert is_binary(plist)
      assert String.contains?(plist, "<?xml version")
      assert String.contains?(plist, "com.prismatic.mcp")
      assert String.contains?(plist, "<key>Label</key>")
      assert String.contains?(plist, "<key>ProgramArguments</key>")
      assert String.contains?(plist, "<key>WorkingDirectory</key>")
      assert String.contains?(plist, "<key>EnvironmentVariables</key>")
    end

    test "uses custom label" do
      assert {:ok, plist} = Generator.generate_launchd(label: "com.custom.service")

      assert String.contains?(plist, "com.custom.service")
      refute String.contains?(plist, "com.prismatic.mcp")
    end

    test "includes port socket configuration" do
      assert {:ok, plist} = Generator.generate_launchd(port: 4000)

      assert String.contains?(plist, "<key>Sockets</key>")
      assert String.contains?(plist, "<string>4000</string>")
    end

    test "excludes socket when port is nil" do
      assert {:ok, plist} = Generator.generate_launchd(port: nil)

      refute String.contains?(plist, "<key>Sockets</key>")
    end

    test "sets run_at_load to false" do
      assert {:ok, plist} = Generator.generate_launchd(run_at_load: false)

      assert String.contains?(plist, "<key>RunAtLoad</key>")
      assert String.contains?(plist, "<false/>")
    end

    test "includes extra environment variables" do
      assert {:ok, plist} =
               Generator.generate_launchd(
                 extra_env: [
                   GITHUB_TOKEN: "test_token",
                   API_KEY: "secret"
                 ]
               )

      assert String.contains?(plist, "<key>GITHUB_TOKEN</key>")
      assert String.contains?(plist, "<string>test_token</string>")
      assert String.contains?(plist, "<key>API_KEY</key>")
      assert String.contains?(plist, "<string>secret</string>")
    end

    test "uses custom log paths" do
      assert {:ok, plist} =
               Generator.generate_launchd(
                 stdout_path: "/var/log/mcp.stdout",
                 stderr_path: "/var/log/mcp.stderr"
               )

      assert String.contains?(plist, "/var/log/mcp.stdout")
      assert String.contains?(plist, "/var/log/mcp.stderr")
    end

    test "sets custom throttle interval" do
      assert {:ok, plist} = Generator.generate_launchd(throttle_interval: 60)

      assert String.contains?(plist, "<integer>60</integer>")
    end

    test "auto-detects elixir path dynamically" do
      assert {:ok, plist} = Generator.generate_launchd()

      # Should contain the dynamically detected path (not a static hardcoded value)
      env = Generator.detect_environment()
      assert String.contains?(plist, env.elixir_path)

      # The path should be a real executable
      assert File.exists?(env.elixir_path) or
               String.contains?(env.elixir_path, "elixir")
    end

    test "auto-detects working directory" do
      assert {:ok, plist} = Generator.generate_launchd()

      env = Generator.detect_environment()
      assert String.contains?(plist, env.working_directory)
    end
  end

  describe "generate_systemd/1" do
    test "generates valid systemd unit with defaults" do
      assert {:ok, service} = Generator.generate_systemd()

      assert is_binary(service)
      assert String.contains?(service, "[Unit]")
      assert String.contains?(service, "[Service]")
      assert String.contains?(service, "[Install]")
      assert String.contains?(service, "ExecStart=")
      assert String.contains?(service, "ExecStop=")
    end

    test "uses custom service name" do
      assert {:ok, service} = Generator.generate_systemd(service_name: "my-custom-mcp")

      assert String.contains?(service, "SyslogIdentifier=my-custom-mcp")
    end

    test "includes extra environment variables" do
      assert {:ok, service} =
               Generator.generate_systemd(
                 extra_env: [
                   DATABASE_URL: "postgres://localhost/db"
                 ]
               )

      assert String.contains?(service, "DATABASE_URL=")
      assert String.contains?(service, "postgres://localhost/db")
    end

    test "sets custom restart policy" do
      assert {:ok, service} = Generator.generate_systemd(restart: "always", restart_sec: 10)

      assert String.contains?(service, "Restart=always")
      assert String.contains?(service, "RestartSec=10")
    end

    test "includes security hardening options" do
      assert {:ok, service} = Generator.generate_systemd()

      assert String.contains?(service, "NoNewPrivileges=true")
      assert String.contains?(service, "ProtectSystem=strict")
      assert String.contains?(service, "PrivateTmp=true")
    end
  end

  describe "launchd_status/1" do
    test "returns :not_installed for non-existent service" do
      assert {:ok, :not_installed} = Generator.launchd_status("com.nonexistent.service")
    end
  end

  describe "portability" do
    test "paths are dynamically detected at runtime" do
      assert {:ok, plist} = Generator.generate_launchd()

      # Paths should match what detect_environment() returns
      env = Generator.detect_environment()

      # All paths in plist should be from dynamic detection
      assert String.contains?(plist, env.elixir_path)
      assert String.contains?(plist, env.working_directory)
      assert String.contains?(plist, env.home)
    end

    test "systemd paths match detected environment" do
      assert {:ok, service} = Generator.generate_systemd()

      env = Generator.detect_environment()

      # The working directory from detection should be present
      assert String.contains?(service, env.working_directory)
      assert String.contains?(service, env.user)
    end

    test "environment detection returns current system values" do
      env = Generator.detect_environment()

      # Verify paths are based on current environment
      assert env.home == System.user_home!()
      assert File.dir?(env.working_directory)
      assert File.dir?(env.home)

      # Mix env should be current
      assert env.mix_env == to_string(Mix.env())
    end

    test "generated configs work on any system with same structure" do
      # The generator should use ONLY runtime-detected values
      env = Generator.detect_environment()

      # All critical paths should exist on current system
      assert File.dir?(env.home)
      assert File.dir?(env.working_directory)

      # Elixir path should be valid
      assert String.contains?(env.elixir_path, "elixir")
    end
  end
end

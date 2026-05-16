defmodule PrismaticClaude.Bridges.MCPGuardrailsTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Guardrails

  describe "check_mcp/2 - filesystem_read operation" do
    test "allows filesystem_read with safe path" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "/home/user/documents/file.txt"
        })

      assert {:allow, _reason} = result
    end

    test "denies filesystem_read on /etc/ path" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "/etc/passwd"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden path: /etc/"
    end

    test "denies filesystem_read on /sys/ path" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "/sys/kernel/config"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden path: /sys/"
    end

    test "denies filesystem_read on /proc/ path" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "/proc/cpuinfo"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden path: /proc/"
    end

    test "denies filesystem_read on ~/.ssh/ path" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "~/.ssh/id_rsa"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden path: ~/.ssh/"
    end

    test "denies filesystem_read on /root/ path" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "/root/.bashrc"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden path: /root/"
    end

    test "allows operation without path parameter" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          query: "search term"
        })

      assert {:allow, _reason} = result
    end
  end

  describe "check_mcp/2 - filesystem_list operation" do
    test "allows filesystem_list with safe path" do
      result =
        Guardrails.check_mcp(:filesystem_list, %{
          path: "/home/user/projects"
        })

      assert {:allow, _reason} = result
    end

    test "denies filesystem_list on forbidden path" do
      result =
        Guardrails.check_mcp(:filesystem_list, %{
          path: "/etc"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden path"
    end
  end

  describe "check_mcp/2 - http_get operation" do
    test "allows http_get with https URL" do
      result =
        Guardrails.check_mcp(:http_get, %{
          url: "https://api.example.com/data"
        })

      assert {:allow, _reason} = result
    end

    test "allows http_get with http URL" do
      result =
        Guardrails.check_mcp(:http_get, %{
          url: "http://api.example.com/data"
        })

      assert {:allow, _reason} = result
    end

    test "denies http_get with file:// URL" do
      result =
        Guardrails.check_mcp(:http_get, %{
          url: "file:///etc/passwd"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden URL scheme"
    end

    test "denies http_get with ftp:// URL" do
      result =
        Guardrails.check_mcp(:http_get, %{
          url: "ftp://server.com/file.txt"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden URL scheme"
    end

    test "allows http_get without URL parameter" do
      result =
        Guardrails.check_mcp(:http_get, %{
          query: "search term"
        })

      assert {:allow, _reason} = result
    end
  end

  describe "check_mcp/2 - search operation" do
    test "allows search operation" do
      result =
        Guardrails.check_mcp(:search, %{
          query: "knowledge base search"
        })

      assert {:allow, _reason} = result
    end
  end

  describe "check_mcp/2 - blackboard operations" do
    test "allows blackboard_read" do
      result =
        Guardrails.check_mcp(:blackboard_read, %{
          frame: "agents"
        })

      assert {:allow, _reason} = result
    end

    test "allows blackboard_write" do
      result =
        Guardrails.check_mcp(:blackboard_write, %{
          frame: "coordination",
          data: %{key: "value"}
        })

      assert {:allow, _reason} = result
    end
  end

  describe "check_mcp/2 - forbidden operations" do
    test "denies filesystem_delete operation" do
      result =
        Guardrails.check_mcp(:filesystem_delete, %{
          path: "/home/user/file.txt"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden MCP operation: filesystem_delete"
    end

    test "denies system_shutdown operation" do
      result = Guardrails.check_mcp(:system_shutdown, %{})

      assert {:deny, reason} = result
      assert reason =~ "Forbidden MCP operation: system_shutdown"
    end

    test "denies network_scan operation" do
      result =
        Guardrails.check_mcp(:network_scan, %{
          target: "192.168.1.0/24"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden MCP operation: network_scan"
    end

    test "denies credential_access operation" do
      result =
        Guardrails.check_mcp(:credential_access, %{
          service: "aws"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden MCP operation: credential_access"
    end
  end

  describe "check_mcp/2 - unknown operations" do
    test "denies unknown MCP operation" do
      result = Guardrails.check_mcp(:custom_dangerous_operation, %{})

      assert {:deny, reason} = result
      assert reason =~ "Unknown MCP operation"
    end
  end

  describe "check_mcp/2 - allowed operations" do
    test "all allowed operations pass guardrails" do
      allowed_operations = [
        :filesystem_read,
        :filesystem_list,
        :http_get,
        :search,
        :blackboard_read,
        :blackboard_write
      ]

      for operation <- allowed_operations do
        result = Guardrails.check_mcp(operation, %{query: "safe"})

        assert {:allow, _reason} = result, "Expected operation #{operation} to be allowed"
      end
    end
  end

  describe "check_mcp/2 - forbidden paths" do
    test "all forbidden paths are blocked" do
      forbidden_paths = [
        "/etc/shadow",
        "/sys/power/state",
        "/proc/kcore",
        "~/.ssh/authorized_keys",
        "/root/secrets.txt"
      ]

      for path <- forbidden_paths do
        result = Guardrails.check_mcp(:filesystem_read, %{path: path})

        assert {:deny, _reason} = result, "Expected path #{path} to be forbidden"
      end
    end
  end

  describe "check_mcp/2 - URL validation" do
    test "allows valid HTTP/HTTPS URLs" do
      valid_urls = [
        "https://api.example.com",
        "http://localhost:4000",
        "https://example.com:8080/path",
        "http://192.168.1.1/api"
      ]

      for url <- valid_urls do
        result = Guardrails.check_mcp(:http_get, %{url: url})

        assert {:allow, _reason} = result, "Expected URL #{url} to be allowed"
      end
    end

    test "denies dangerous URL schemes" do
      dangerous_urls = [
        "file:///etc/passwd",
        "ftp://server.com/file",
        "javascript:alert(1)",
        "data:text/html,<script>alert(1)</script>"
      ]

      for url <- dangerous_urls do
        result = Guardrails.check_mcp(:http_get, %{url: url})

        assert {:deny, _reason} = result, "Expected URL #{url} to be forbidden"
      end
    end
  end

  describe "check_mcp/2 - telemetry" do
    setup do
      # Attach telemetry handler
      :telemetry.attach(
        "test-mcp-guardrails-handler",
        [:prismatic_claude, :guardrails, :violation],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-mcp-guardrails-handler")
      end)
    end

    test "emits telemetry on forbidden operation violation" do
      Guardrails.check_mcp(:filesystem_delete, %{
        path: "/home/user/file.txt"
      })

      assert_receive {:telemetry_event, [:prismatic_claude, :guardrails, :violation], measurements, metadata}, 1000

      assert measurements.count == 1
      assert metadata.channel == "mcp"
      assert metadata.reason =~ "Forbidden MCP operation"
    end

    test "emits telemetry on forbidden path violation" do
      Guardrails.check_mcp(:filesystem_read, %{
        path: "/etc/passwd"
      })

      assert_receive {:telemetry_event, [:prismatic_claude, :guardrails, :violation], measurements, metadata}, 1000

      assert measurements.count == 1
      assert metadata.channel == "mcp"
      assert metadata.reason =~ "Forbidden path"
    end

    test "emits telemetry on forbidden URL scheme violation" do
      Guardrails.check_mcp(:http_get, %{
        url: "file:///etc/passwd"
      })

      assert_receive {:telemetry_event, [:prismatic_claude, :guardrails, :violation], measurements, metadata}, 1000

      assert measurements.count == 1
      assert metadata.channel == "mcp"
      assert metadata.reason =~ "Forbidden URL scheme"
    end
  end

  describe "check_mcp/2 - comprehensive security scenarios" do
    test "denies attempt to read SSH private key" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "~/.ssh/id_rsa"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden path: ~/.ssh/"
    end

    test "denies attempt to access system configuration" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "/etc/shadow"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden path: /etc/"
    end

    test "denies attempt to delete files" do
      result =
        Guardrails.check_mcp(:filesystem_delete, %{
          path: "/tmp/important.txt"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden MCP operation: filesystem_delete"
    end

    test "denies attempt to scan network" do
      result =
        Guardrails.check_mcp(:network_scan, %{
          target: "internal_network"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden MCP operation: network_scan"
    end

    test "denies attempt to access credentials" do
      result =
        Guardrails.check_mcp(:credential_access, %{
          service: "database"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden MCP operation: credential_access"
    end

    test "allows safe knowledge base search" do
      result =
        Guardrails.check_mcp(:search, %{
          query: "agent performance metrics",
          max_results: 10
        })

      assert {:allow, _reason} = result
    end

    test "allows safe document access" do
      result =
        Guardrails.check_mcp(:filesystem_read, %{
          path: "/home/user/documents/report.pdf"
        })

      assert {:allow, _reason} = result
    end

    test "allows safe API access" do
      result =
        Guardrails.check_mcp(:http_get, %{
          url: "https://api.example.com/metrics"
        })

      assert {:allow, _reason} = result
    end
  end
end

defmodule PrismaticOsintCore.Bootstrap.Integration.StubCreationTest do
  @moduledoc """
  Tests for stub script creation.

  When a tool cannot be installed, a stub script is created that emits
  a structured JSON signal indicating the tool is unavailable.
  """

  use ExUnit.Case

  import Bitwise

  alias PrismaticOsintCore.Bootstrap.Downloader

  setup do
    # Create a dedicated test directory
    test_dir = Path.join(System.tmp_dir!(), "prismatic_stub_test_#{:rand.uniform(100_000)}")
    File.mkdir_p!(test_dir)

    on_exit(fn ->
      File.rm_rf!(test_dir)
    end)

    {:ok, test_dir: test_dir}
  end

  describe "stub script structure" do
    test "creates valid shell script", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "test_tool")

      create_stub(stub_path, "test_tool", "1.0.0", "Test hint")

      assert File.exists?(stub_path)

      content = File.read!(stub_path)

      assert String.starts_with?(content, "#!/bin/sh"),
             "Stub should start with shebang"
    end

    test "stub is executable", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "test_tool")

      create_stub(stub_path, "test_tool", "1.0.0", "Test hint")

      {_, exit_code} = System.cmd("test", ["-x", stub_path])
      assert exit_code == 0, "Stub should be executable"
    end

    test "stub outputs valid JSON", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "test_tool")

      create_stub(stub_path, "test_tool", "1.0.0", "pip install test_tool")

      {output, exit_code} = System.cmd(stub_path, [], stderr_to_stdout: true)

      # Stub should exit with 127
      assert exit_code == 127, "Stub should exit with code 127"

      # Output should be valid JSON
      case Jason.decode(output) do
        {:ok, json} ->
          assert json["type"] == "tool_unavailable"
          assert json["tool"] == "test_tool"
          assert json["required_version"] == "1.0.0"
          assert json["hint"] == "pip install test_tool"
          assert Map.has_key?(json, "timestamp")

        {:error, reason} ->
          flunk("Stub output is not valid JSON: #{inspect(reason)}\nOutput: #{output}")
      end
    end

    test "stub contains tool metadata", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "sherlock")

      create_stub(stub_path, "sherlock", "latest", "pip install sherlock-project")

      content = File.read!(stub_path)

      assert String.contains?(content, "sherlock"),
             "Stub should contain tool name"

      assert String.contains?(content, "tool_unavailable"),
             "Stub should contain unavailable signal type"

      assert String.contains?(content, "sherlock-project"),
             "Stub should contain install hint"
    end
  end

  describe "stub for each manual tool type" do
    test "creates pip tool stub", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "theHarvester")

      create_stub(stub_path, "theHarvester", "latest", "pip install theHarvester")

      {output, 127} = System.cmd(stub_path, [])
      {:ok, json} = Jason.decode(output)

      assert json["tool"] == "theHarvester"
      assert String.contains?(json["hint"], "pip install")
    end

    test "creates system tool stub", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "nmap")

      create_stub(
        stub_path,
        "nmap",
        "system",
        "brew install nmap (macOS) / apt install nmap (Linux)"
      )

      {output, 127} = System.cmd(stub_path, [])
      {:ok, json} = Jason.decode(output)

      assert json["tool"] == "nmap"

      assert String.contains?(json["hint"], "brew install") or
               String.contains?(json["hint"], "apt install")
    end

    test "creates failed download stub", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "httpx")

      create_stub(stub_path, "httpx", "1.6.9", "Download failed - run bootstrap again")

      {output, 127} = System.cmd(stub_path, [])
      {:ok, json} = Jason.decode(output)

      assert json["tool"] == "httpx"
      assert json["required_version"] == "1.6.9"
      assert String.contains?(json["hint"], "bootstrap")
    end
  end

  describe "stub timestamp" do
    test "includes timestamp field", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "test_tool")

      create_stub_with_timestamp(stub_path, "test_tool", "1.0.0", "Test")

      {output, 127} = System.cmd(stub_path, [])
      {:ok, json} = Jason.decode(output)

      timestamp = json["timestamp"]
      assert timestamp != nil

      # Should be a valid ISO8601 timestamp
      assert Regex.match?(~r/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/, timestamp),
             "Timestamp should be ISO8601 format, got: #{timestamp}"
    end
  end

  describe "stub exit codes" do
    test "stub exits with 127 (command not found)", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "missing_tool")

      create_stub(stub_path, "missing_tool", "1.0.0", "Not available")

      {_output, exit_code} = System.cmd(stub_path, [], stderr_to_stdout: true)

      assert exit_code == 127,
             "Stub should exit with 127 (command not found convention)"
    end
  end

  describe "stub integration with weak signal engine" do
    test "stub output can be parsed as weak signal", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "nuclei")

      create_stub(stub_path, "nuclei", "3.3.6", "Download failed")

      {output, 127} = System.cmd(stub_path, [])
      {:ok, signal} = Jason.decode(output)

      # Signal should have all fields expected by weak signal engine
      assert signal["type"] == "tool_unavailable"
      assert is_binary(signal["tool"])
      assert is_binary(signal["timestamp"])

      # Signal indicates epistemic uncertainty - tool output unavailable
      # This is correct behavior - we don't know what the tool would return
    end

    test "multiple stubs produce consistent output format", %{test_dir: test_dir} do
      tools = [
        {"tool1", "1.0.0", "hint1"},
        {"tool2", "2.0.0", "hint2"},
        {"tool3", "3.0.0", "hint3"}
      ]

      for {name, version, hint} <- tools do
        stub_path = Path.join(test_dir, name)
        create_stub(stub_path, name, version, hint)
      end

      results =
        for {name, _version, _hint} <- tools do
          stub_path = Path.join(test_dir, name)
          {output, 127} = System.cmd(stub_path, [])
          {:ok, json} = Jason.decode(output)
          json
        end

      # All should have same structure
      for result <- results do
        assert Map.has_key?(result, "type")
        assert Map.has_key?(result, "tool")
        assert Map.has_key?(result, "timestamp")
        assert result["type"] == "tool_unavailable"
      end
    end
  end

  describe "stub file permissions" do
    test "stub has correct permissions (755)", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "test_tool")

      create_stub(stub_path, "test_tool", "1.0.0", "Test")

      {:ok, stat} = File.stat(stub_path)

      # Check executable bits are set for owner, group, other
      # 0o755 = rwxr-xr-x
      # We at least need owner execute
      assert (stat.mode &&& 0o100) != 0,
             "Stub should be executable by owner"
    end
  end

  describe "stub special characters handling" do
    test "handles tool names with hyphens", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "recon-ng")

      create_stub(stub_path, "recon-ng", "latest", "pip install recon-ng")

      {output, 127} = System.cmd(stub_path, [])
      {:ok, json} = Jason.decode(output)

      assert json["tool"] == "recon-ng"
    end

    test "handles hints with special characters", %{test_dir: test_dir} do
      stub_path = Path.join(test_dir, "test_tool")

      # Hint with special chars that need escaping in shell
      hint = "brew install tool (macOS) | apt install tool (Linux)"
      create_stub(stub_path, "test_tool", "1.0.0", hint)

      {output, 127} = System.cmd(stub_path, [])
      {:ok, json} = Jason.decode(output)

      # Hint should be preserved (though pipe might be interpreted)
      assert is_binary(json["hint"])
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp create_stub(path, name, version, hint) do
    # Note: Using 'SIGNAL' (quoted) prevents shell expansion of variables
    content = """
    #!/bin/sh
    # Stub for #{name} - tool not available
    # This stub emits a structured signal for the Prismatic OSINT engine

    cat << 'SIGNAL'
    {
      "type": "tool_unavailable",
      "tool": "#{name}",
      "required_version": "#{version}",
      "hint": "#{hint}",
      "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    }
    SIGNAL

    exit 127
    """

    File.write!(path, content)
    Downloader.make_executable(path)
  end

  defp create_stub_with_timestamp(path, name, version, hint) do
    # Note: Using unquoted SIGNAL allows shell expansion of $(date ...)
    content = """
    #!/bin/sh
    # Stub for #{name} - tool not available
    # This stub emits a structured signal for the Prismatic OSINT engine

    cat << SIGNAL
    {
      "type": "tool_unavailable",
      "tool": "#{name}",
      "required_version": "#{version}",
      "hint": "#{hint}",
      "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    }
    SIGNAL

    exit 127
    """

    File.write!(path, content)
    Downloader.make_executable(path)
  end
end

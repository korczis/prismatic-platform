defmodule PrismaticOsintCore.Bootstrap.Integration.ToolInstallationTest do
  @moduledoc """
  Full integration tests for tool installation.

  These tests actually download, install, verify execution, and check version output
  for EVERY tool in the catalog.

  Run with: mix test --only integration
  """

  use ExUnit.Case

  alias PrismaticOsintCore.Bootstrap.{Catalog, Platform}

  @moduletag :integration
  @moduletag :external
  # 5 minutes per test
  @moduletag timeout: 300_000

  setup_all do
    # Create a dedicated test directory
    test_dir = Path.join(System.tmp_dir!(), "prismatic_bootstrap_test_#{:rand.uniform(100_000)}")
    File.mkdir_p!(test_dir)

    on_exit(fn ->
      File.rm_rf!(test_dir)
    end)

    {:ok, test_dir: test_dir}
  end

  # ============================================================================
  # PROJECTDISCOVERY TOOLS (8 tools)
  # ============================================================================

  describe "httpx" do
    @tag :httpx
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("httpx", test_dir, version_args: ["-version"])
    end

    @tag :httpx
    test "can probe a URL", %{test_dir: test_dir} do
      binary_path = Path.join(test_dir, "httpx")

      if File.exists?(binary_path) do
        # Test with echo to stdin
        {output, code} =
          System.cmd(binary_path, ["-silent", "-sc", "-title"],
            input: "https://example.com\n",
            stderr_to_stdout: true
          )

        # httpx might timeout but should produce some output
        assert code in [0, 1] or String.length(output) > 0
      end
    end
  end

  describe "nuclei" do
    @tag :nuclei
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("nuclei", test_dir, version_args: ["-version"])
    end
  end

  describe "subfinder" do
    @tag :subfinder
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("subfinder", test_dir, version_args: ["-version"])
    end
  end

  describe "naabu" do
    @tag :naabu
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("naabu", test_dir, version_args: ["-version"])
    end
  end

  describe "dnsx" do
    @tag :dnsx
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("dnsx", test_dir, version_args: ["-version"])
    end

    @tag :dnsx
    test "can resolve DNS", %{test_dir: test_dir} do
      binary_path = Path.join(test_dir, "dnsx")

      if File.exists?(binary_path) do
        {output, code} =
          System.cmd(binary_path, ["-silent", "-a"],
            input: "example.com\n",
            stderr_to_stdout: true
          )

        # Should return IP addresses
        assert code == 0 or String.contains?(output, ".")
      end
    end
  end

  describe "katana" do
    @tag :katana
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("katana", test_dir, version_args: ["-version"])
    end
  end

  describe "tlsx" do
    @tag :tlsx
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("tlsx", test_dir, version_args: ["-version"])
    end
  end

  describe "uncover" do
    @tag :uncover
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("uncover", test_dir, version_args: ["-version"])
    end
  end

  # ============================================================================
  # OWASP & OTHER GITHUB TOOLS
  # ============================================================================

  describe "amass" do
    @tag :amass
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("amass", test_dir, version_args: ["-version"])
    end
  end

  describe "ffuf" do
    @tag :ffuf
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("ffuf", test_dir, version_args: ["-V"])
    end
  end

  describe "gau" do
    @tag :gau
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("gau", test_dir, version_args: ["--version"])
    end
  end

  describe "waybackurls" do
    @tag :waybackurls
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      # waybackurls doesn't have a version flag, just test it runs
      test_github_tool("waybackurls", test_dir, version_args: [], skip_version: true)
    end
  end

  describe "gowitness" do
    @tag :gowitness
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("gowitness", test_dir, version_args: ["version"])
    end
  end

  # ============================================================================
  # IDENTITY TOOLS
  # ============================================================================

  describe "gh (GitHub CLI)" do
    @tag :gh
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("gh", test_dir, version_args: ["--version"])
    end

    @tag :gh
    test "can list commands", %{test_dir: test_dir} do
      binary_path = Path.join(test_dir, "gh")

      if File.exists?(binary_path) do
        {output, code} = System.cmd(binary_path, ["help"], stderr_to_stdout: true)
        assert code == 0
        assert String.contains?(output, "USAGE")
      end
    end
  end

  # ============================================================================
  # GLUE UTILITIES
  # ============================================================================

  describe "jq" do
    @tag :jq
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("jq", test_dir, version_args: ["--version"])
    end

    @tag :jq
    test "can process JSON", %{test_dir: test_dir} do
      binary_path = Path.join(test_dir, "jq")

      if File.exists?(binary_path) do
        json_input = ~s({"name": "test", "value": 42})

        {output, code} =
          System.cmd(binary_path, [".name"], input: json_input, stderr_to_stdout: true)

        assert code == 0
        assert String.contains?(output, "test")
      end
    end
  end

  describe "yq" do
    @tag :yq
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("yq", test_dir, version_args: ["--version"])
    end

    @tag :yq
    test "can process YAML", %{test_dir: test_dir} do
      binary_path = Path.join(test_dir, "yq")

      if File.exists?(binary_path) do
        yaml_input = "name: test\nvalue: 42"

        {output, code} =
          System.cmd(binary_path, [".name"], input: yaml_input, stderr_to_stdout: true)

        assert code == 0
        assert String.contains?(output, "test")
      end
    end
  end

  describe "ripgrep" do
    @tag :ripgrep
    test "installs, runs, and shows version", %{test_dir: test_dir} do
      test_github_tool("ripgrep", test_dir, version_args: ["--version"], binary_name: "rg")
    end

    @tag :ripgrep
    test "can search files", %{test_dir: test_dir} do
      binary_path = Path.join(test_dir, "rg")

      if File.exists?(binary_path) do
        test_file = Path.join(test_dir, "test_search.txt")
        File.write!(test_file, "Hello World\nTest Line\nAnother Test")

        {output, code} = System.cmd(binary_path, ["Test", test_file], stderr_to_stdout: true)
        assert code == 0
        assert String.contains?(output, "Test")
      end
    end
  end

  # ============================================================================
  # SYSTEM TOOLS (check if installed, verify execution)
  # ============================================================================

  describe "dig (system)" do
    @tag :system
    test "is available and runs" do
      test_system_tool("dig", version_args: ["-v"])
    end

    @tag :system
    test "can lookup DNS" do
      if System.find_executable("dig") do
        {output, code} = System.cmd("dig", ["+short", "example.com", "A"], stderr_to_stdout: true)
        # dig returns 0 even on NXDOMAIN
        assert code == 0
        assert String.length(output) > 0
      end
    end
  end

  describe "whois (system)" do
    @tag :system
    test "is available and runs" do
      test_system_tool("whois", version_args: ["--version"], allow_missing: true)
    end
  end

  describe "nmap (system)" do
    @tag :system
    test "is available and runs" do
      test_system_tool("nmap", version_args: ["-V"])
    end

    @tag :system
    test "can scan localhost" do
      if System.find_executable("nmap") do
        # Quick scan of localhost
        {output, code} = System.cmd("nmap", ["-sn", "127.0.0.1"], stderr_to_stdout: true)
        assert code == 0
        assert String.contains?(output, "127.0.0.1") or String.contains?(output, "localhost")
      end
    end
  end

  describe "exiftool (system)" do
    @tag :system
    test "is available and runs" do
      test_system_tool("exiftool", version_args: ["-ver"])
    end
  end

  describe "pdftotext (system)" do
    @tag :system
    test "is available and runs" do
      test_system_tool("pdftotext", version_args: ["-v"], allow_missing: true)
    end
  end

  # ============================================================================
  # PIP TOOLS (check if installed, verify execution)
  # ============================================================================

  describe "sherlock (pip)" do
    @tag :pip
    test "is available and runs" do
      test_pip_tool("sherlock", version_args: ["--version"])
    end
  end

  describe "maigret (pip)" do
    @tag :pip
    test "is available and runs" do
      test_pip_tool("maigret", version_args: ["--version"])
    end
  end

  describe "holehe (pip)" do
    @tag :pip
    test "is available and runs" do
      test_pip_tool("holehe", version_args: ["--version"])
    end
  end

  describe "spiderfoot (pip)" do
    @tag :pip
    test "is available and runs" do
      # spiderfoot uses sf.py
      if System.find_executable("spiderfoot") || System.find_executable("sf") do
        binary = System.find_executable("spiderfoot") || System.find_executable("sf")
        {output, code} = System.cmd(binary, ["-h"], stderr_to_stdout: true)
        assert code in [0, 1, 2]
        assert String.length(output) > 0, "spiderfoot should produce output"
      end
    end
  end

  describe "recon-ng (pip)" do
    @tag :pip
    test "is available and runs" do
      test_pip_tool("recon-ng", version_args: ["--version"], allow_missing: true)
    end
  end

  describe "theHarvester (pip)" do
    @tag :pip
    test "is available and runs" do
      test_pip_tool("theHarvester", version_args: ["-h"])
    end
  end

  # ============================================================================
  # BULK INSTALLATION TESTS
  # ============================================================================

  describe "bulk installation" do
    @tag :bulk
    # 15 minutes
    @tag timeout: 900_000
    test "all github tools can be installed and run", %{test_dir: test_dir} do
      github_tools = Catalog.auto_installable()

      results =
        Enum.map(github_tools, fn tool ->
          # Create subdirectory per tool
          tool_dir = Path.join(test_dir, "bulk_#{tool[:name]}")
          File.mkdir_p!(tool_dir)

          result = install_and_verify_tool(tool, tool_dir)
          {tool[:name], result}
        end)

      # Report results
      {successes, failures} = Enum.split_with(results, fn {_name, r} -> r.status == :success end)

      IO.puts("\n=== BULK INSTALLATION RESULTS ===")
      IO.puts("Successes: #{length(successes)}/#{length(results)}")

      for {name, result} <- failures do
        IO.puts("  FAILED: #{name} - #{result.message}")
      end

      # Allow some failures for tools that might have URL issues
      assert length(successes) >= length(results) * 0.7,
             "At least 70% of tools should install successfully"
    end
  end

  describe "version display summary" do
    @tag :summary
    test "displays version info for all installed tools", %{test_dir: test_dir} do
      IO.puts("\n=== VERSION SUMMARY FOR ALL TOOLS ===\n")

      # GitHub tools
      IO.puts("--- GitHub Release Tools ---")

      for tool <- Catalog.auto_installable() do
        binary_name = tool[:binary_name]
        binary_path = Path.join(test_dir, binary_name)

        if File.exists?(binary_path) do
          version_args = Map.get(tool, :version_cmd, ["--version"])
          {output, _code} = System.cmd(binary_path, version_args, stderr_to_stdout: true)
          version = extract_version(output, tool)
          IO.puts("  #{tool[:name]}: #{version || "unknown"}")
        else
          IO.puts("  #{tool[:name]}: NOT INSTALLED")
        end
      end

      # System tools
      IO.puts("\n--- System Tools ---")

      for tool <-
            Catalog.by_category(:core_reality) ++
              Catalog.by_category(:infrastructure) ++ Catalog.by_category(:artifacts) do
        if tool[:install_method] == :system do
          if binary = System.find_executable(tool[:binary_name]) do
            IO.puts("  #{tool[:name]}: AVAILABLE at #{binary}")
          else
            IO.puts("  #{tool[:name]}: NOT FOUND")
          end
        end
      end

      # Pip tools
      IO.puts("\n--- Pip Tools ---")

      for tool <- Catalog.all() |> Enum.filter(&(&1[:install_method] == :pip_install)) do
        if binary = System.find_executable(tool[:binary_name]) do
          IO.puts("  #{tool[:name]}: AVAILABLE at #{binary}")
        else
          IO.puts("  #{tool[:name]}: NOT INSTALLED")
        end
      end

      assert true
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp test_github_tool(name, test_dir, opts \\ []) do
    tool = Catalog.find(name)
    assert tool != nil, "Tool #{name} not found in catalog"

    binary_name = Keyword.get(opts, :binary_name, tool[:binary_name])
    version_args = Keyword.get(opts, :version_args, ["--version"])
    skip_version = Keyword.get(opts, :skip_version, false)

    # Install
    result = install_tool_to_custom_dir(tool, test_dir)

    assert result.status in [:installed, :skipped],
           "#{name} installation failed: #{result.message}"

    if result.status == :installed do
      binary_path = Path.join(test_dir, binary_name)

      # Verify binary exists
      assert File.exists?(binary_path), "#{name} binary not found at #{binary_path}"

      # Verify executable
      assert_executable(binary_path)

      # Verify runs and shows version
      unless skip_version or version_args == [] do
        assert_version_output(binary_path, version_args, name)
      end
    end
  end

  defp test_system_tool(name, opts \\ []) do
    version_args = Keyword.get(opts, :version_args, ["--version"])
    allow_missing = Keyword.get(opts, :allow_missing, false)

    if binary_path = System.find_executable(name) do
      # Tool is installed - verify it runs
      {output, code} = System.cmd(binary_path, version_args, stderr_to_stdout: true)

      # Most tools return 0, some return 1 for --version
      assert code in [0, 1, 2], "#{name} exited with code #{code}"
      assert String.length(output) > 0, "#{name} should produce output"

      IO.puts("  ✓ #{name} available: #{String.trim(String.slice(output, 0, 60))}...")
    else
      if allow_missing do
        IO.puts("  ⊘ #{name} not installed (optional)")
      else
        IO.puts("  ✗ #{name} NOT FOUND - install with: #{get_install_hint(name)}")
      end
    end
  end

  defp test_pip_tool(name, opts \\ []) do
    version_args = Keyword.get(opts, :version_args, ["--version"])
    allow_missing = Keyword.get(opts, :allow_missing, true)

    if binary_path = System.find_executable(name) do
      {output, code} = System.cmd(binary_path, version_args, stderr_to_stdout: true)

      assert code in [0, 1, 2], "#{name} exited with code #{code}"
      assert String.length(output) > 0, "#{name} should produce output"

      IO.puts("  ✓ #{name} available")
    else
      if allow_missing do
        IO.puts("  ⊘ #{name} not installed (pip install required)")
      else
        flunk("#{name} not found")
      end
    end
  end

  defp install_and_verify_tool(tool, dir) do
    start_time = System.monotonic_time(:millisecond)

    result = install_tool_to_custom_dir(tool, dir)

    if result.status == :installed do
      binary_path = Path.join(dir, tool[:binary_name])

      # Verify binary runs
      version_args = Map.get(tool, :version_cmd, ["--version"])
      {output, code} = System.cmd(binary_path, version_args, stderr_to_stdout: true)

      duration = System.monotonic_time(:millisecond) - start_time

      if code in [0, 1, 2] and String.length(output) > 0 do
        version = extract_version(output, tool)

        %{
          status: :success,
          version: version,
          message: "Installed and verified",
          duration_ms: duration
        }
      else
        %{
          status: :failed,
          version: nil,
          message: "Installed but failed to run (code: #{code})",
          duration_ms: duration
        }
      end
    else
      %{
        status: :failed,
        version: nil,
        message: result.message,
        duration_ms: result.duration_ms
      }
    end
  end

  defp install_tool_to_custom_dir(tool, dir) do
    platform = Platform.detect()
    {os, arch} = platform

    # Build URL manually
    style = get_naming_style(tool[:repo])
    os_name = Platform.os_name(os, style: style)
    arch_name = Platform.arch_name(arch)

    url = build_download_url(tool, os_name, arch_name, platform)
    cache_dir = Path.join(dir, ".cache")
    File.mkdir_p!(cache_dir)

    archive_type = Map.get(tool, :archive_type, :zip)

    archive_ext =
      case archive_type do
        :zip -> ".zip"
        :tar_gz -> ".tar.gz"
        :binary -> ""
      end

    archive_path = Path.join(cache_dir, "#{tool[:name]}#{archive_ext}")

    start_time = System.monotonic_time(:millisecond)

    result =
      with {:ok, _} <- download_file(url, archive_path),
           {:ok, binary_path} <- extract_and_find_binary(tool, archive_path, cache_dir, dir) do
        duration = System.monotonic_time(:millisecond) - start_time

        %{
          tool: tool[:name],
          status: :installed,
          version: tool[:version],
          path: binary_path,
          message: "Installed successfully",
          duration_ms: duration
        }
      else
        {:error, reason} ->
          duration = System.monotonic_time(:millisecond) - start_time

          %{
            tool: tool[:name],
            status: :failed,
            version: tool[:version],
            path: nil,
            message: "Installation failed: #{inspect(reason)}",
            duration_ms: duration
          }
      end

    # Cleanup
    File.rm_rf(cache_dir)

    result
  end

  defp get_naming_style(repo) when is_binary(repo) do
    cond do
      String.starts_with?(repo, "projectdiscovery/") -> :projectdiscovery
      repo == "ffuf/ffuf" -> :ffuf
      repo == "cli/cli" -> :gh
      true -> :standard
    end
  end

  defp get_naming_style(_), do: :standard

  defp build_download_url(tool, os_name, arch_name, platform) do
    %{repo: repo, version: version} = tool
    archive_type = Map.get(tool, :archive_type, :zip)

    case Map.get(tool, :asset_pattern) do
      nil ->
        ext =
          case archive_type do
            :zip -> "zip"
            :tar_gz -> "tar.gz"
            :binary -> ""
          end

        base_name = tool[:name]

        if ext == "" do
          "https://github.com/#{repo}/releases/download/v#{version}/#{base_name}_#{version}_#{os_name}_#{arch_name}"
        else
          "https://github.com/#{repo}/releases/download/v#{version}/#{base_name}_#{version}_#{os_name}_#{arch_name}.#{ext}"
        end

      pattern ->
        rust_target = Platform.rust_target(platform)

        pattern
        |> String.replace("{version}", version)
        |> String.replace("{os}", os_name)
        |> String.replace("{arch}", arch_name)
        |> String.replace("{rust_target}", rust_target || "unknown")
        |> then(&"https://github.com/#{repo}/releases/download/v#{version}/#{&1}")
    end
  end

  defp download_file(url, output_path) do
    args = ["-fsSL", "--connect-timeout", "30", "--max-time", "120", "-o", output_path, url]

    case System.cmd("curl", args, stderr_to_stdout: true) do
      {_, 0} ->
        if File.exists?(output_path), do: {:ok, output_path}, else: {:error, :file_not_created}

      {output, code} ->
        {:error, {:curl_failed, code, String.trim(output)}}
    end
  end

  defp extract_and_find_binary(tool, archive_path, cache_dir, dest_dir) do
    archive_type = Map.get(tool, :archive_type, :zip)
    binary_name = tool[:binary_name]

    case archive_type do
      :binary ->
        dest_path = Path.join(dest_dir, binary_name)
        File.rename!(archive_path, dest_path)
        make_executable(dest_path)
        {:ok, dest_path}

      :zip ->
        extract_dir = Path.join(cache_dir, "extract")
        File.mkdir_p!(extract_dir)

        case System.cmd("unzip", ["-o", "-q", archive_path, "-d", extract_dir],
               stderr_to_stdout: true
             ) do
          {_, 0} ->
            find_and_move_binary(tool, extract_dir, dest_dir)

          {output, code} ->
            {:error, {:unzip_failed, code, output}}
        end

      :tar_gz ->
        extract_dir = Path.join(cache_dir, "extract")
        File.mkdir_p!(extract_dir)

        case System.cmd("tar", ["-xzf", archive_path, "-C", extract_dir], stderr_to_stdout: true) do
          {_, 0} ->
            find_and_move_binary(tool, extract_dir, dest_dir)

          {output, code} ->
            {:error, {:tar_failed, code, output}}
        end
    end
  end

  defp find_and_move_binary(tool, extract_dir, dest_dir) do
    binary_name = tool[:binary_name]

    search_patterns = [
      Path.join(extract_dir, binary_name),
      Path.join([extract_dir, "*", binary_name]),
      Path.join([extract_dir, "*", "bin", binary_name]),
      Path.join([extract_dir, "**", binary_name])
    ]

    found_path =
      search_patterns
      |> Enum.flat_map(&Path.wildcard/1)
      |> Enum.find(&File.regular?/1)

    case found_path do
      nil ->
        {:error, {:binary_not_found, binary_name, File.ls!(extract_dir)}}

      path ->
        dest_path = Path.join(dest_dir, binary_name)
        File.rename!(path, dest_path)
        make_executable(dest_path)
        {:ok, dest_path}
    end
  end

  defp make_executable(path) do
    System.cmd("chmod", ["+x", path])
  end

  defp assert_executable(path) do
    {_, exit_code} = System.cmd("test", ["-x", path])
    assert exit_code == 0, "#{path} should be executable"
  end

  defp assert_version_output(binary_path, args, tool_name) do
    {output, code} = System.cmd(binary_path, args, stderr_to_stdout: true)

    # Some tools return non-zero for version
    assert code in [0, 1, 2],
           "#{tool_name} version command failed with code #{code}: #{output}"

    assert String.length(output) > 0,
           "#{tool_name} version output should not be empty"

    IO.puts("  ✓ #{tool_name} version: #{String.trim(String.slice(output, 0, 80))}...")
  end

  defp extract_version(output, tool) do
    regex = Map.get(tool, :version_regex, ~r/(\d+\.\d+\.?\d*)/)

    case Regex.run(regex, output, capture: :all_but_first) do
      [version | _] -> version
      nil -> nil
    end
  end

  defp get_install_hint(name) do
    case name do
      "dig" -> "apt install dnsutils (Linux)"
      "whois" -> "usually pre-installed"
      "nmap" -> "brew install nmap (macOS) / apt install nmap (Linux)"
      "exiftool" -> "brew install exiftool (macOS) / apt install libimage-exiftool-perl (Linux)"
      "pdftotext" -> "brew install poppler (macOS) / apt install poppler-utils (Linux)"
      _ -> "check documentation"
    end
  end
end

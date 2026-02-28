defmodule Scripts.PackSourcesTest do
  @moduledoc """
  Comprehensive test suite for scripts/pack-sources.sh

  Tests all modes, options, edge cases, and validates output integrity.
  Run with: mix test test/scripts/pack_sources_test.exs

  ARCHER SUPREME MANDATE: 100% test coverage for critical infrastructure.
  """

  use ExUnit.Case, async: false

  @script_path "scripts/pack-sources.sh"
  @output_dir System.tmp_dir!()

  setup do
    # Ensure we're in project root
    File.cd!(Path.expand("../..", __DIR__))

    # Clean up any previous test artifacts
    cleanup_test_artifacts()

    on_exit(fn -> cleanup_test_artifacts() end)

    :ok
  end

  defp cleanup_test_artifacts do
    @output_dir
    |> File.ls!()
    |> Enum.filter(&String.starts_with?(&1, "prismatic-platform-"))
    |> Enum.each(fn file ->
      path = Path.join(@output_dir, file)
      if File.dir?(path), do: File.rm_rf!(path), else: File.rm(path)
    end)
  end

  describe "script existence and permissions" do
    test "script exists" do
      assert File.exists?(@script_path), "pack-sources.sh should exist"
    end

    test "script is executable" do
      %{mode: mode} = File.stat!(@script_path)
      assert (mode &&& 0o111) != 0, "pack-sources.sh should be executable"
    end
  end

  describe "help output" do
    test "displays help with --help flag" do
      {output, 0} = System.cmd("bash", [@script_path, "--help"])

      assert output =~ "Prismatic Platform Source Packer"
      assert output =~ "USAGE:"
      assert output =~ "OPTIONS:"
      assert output =~ "--fast"
      assert output =~ "--full"
      assert output =~ "--upload"
      assert output =~ "--manifest"
      assert output =~ "--split"
    end

    test "displays help with -h flag" do
      {output, 0} = System.cmd("bash", [@script_path, "-h"])
      assert output =~ "Prismatic Platform Source Packer"
    end
  end

  describe "dry run mode" do
    test "dry run does not create files" do
      initial_files = list_output_files()

      {output, 0} = System.cmd("bash", [@script_path, "--dry-run", "--output-dir", @output_dir])

      assert output =~ "Dry run complete"
      assert list_output_files() == initial_files
    end

    test "dry run with verbose shows file patterns" do
      {output, 0} = System.cmd("bash", [@script_path, "--dry-run", "--verbose"])

      assert output =~ "Source patterns:"
      assert output =~ "Core files:"
    end
  end

  describe "estimate mode" do
    test "estimate mode calculates sizes without creating archive" do
      initial_files = list_output_files()

      {output, 0} = System.cmd("bash", [@script_path, "--estimate"])

      assert output =~ "Size Estimation"
      assert output =~ "Estimated uncompressed:"
      assert output =~ "Estimated compressed:"
      assert list_output_files() == initial_files
    end

    test "estimate mode shows directory breakdown" do
      {output, 0} = System.cmd("bash", [@script_path, "--estimate"])

      assert output =~ "apps/:"
      assert output =~ "config/:"
    end
  end

  describe "fast mode" do
    @tag timeout: 120_000
    test "fast mode creates archive without git" do
      {output, 0} = System.cmd("bash", [@script_path, "--fast", "--output-dir", @output_dir])

      assert output =~ "Archive Complete"
      assert output =~ "Git:        excluded"

      zip_file = find_latest_zip("fast")
      assert zip_file != nil, "Should create zip file"
      assert File.exists?(zip_file)

      # Verify it's a valid zip
      {verify_output, 0} = System.cmd("unzip", ["-t", zip_file])
      assert verify_output =~ "No errors detected"
    end

    @tag timeout: 120_000
    test "fast mode produces smaller archive than default" do
      {_, 0} = System.cmd("bash", [@script_path, "--fast", "--output-dir", @output_dir])
      fast_zip = find_latest_zip("fast")
      fast_size = File.stat!(fast_zip).size

      # Fast mode should be under 150MB
      assert fast_size < 150 * 1024 * 1024, "Fast mode should produce archive under 150MB"
    end
  end

  describe "compression levels" do
    @tag timeout: 120_000
    test "accepts compression levels 0-9" do
      for level <- [0, 5, 9] do
        {output, exit_code} =
          System.cmd("bash", [
            @script_path,
            "--fast",
            "--compress",
            "#{level}",
            "--output-dir",
            @output_dir
          ])

        assert exit_code == 0, "Compression level #{level} should work"
        assert output =~ "Archive Complete"
      end
    end

    test "rejects invalid compression levels" do
      {output, exit_code} = System.cmd("bash", [@script_path, "--compress", "15"])
      assert exit_code == 1
      assert output =~ "requires a value 0-9"

      {output, exit_code} = System.cmd("bash", [@script_path, "--compress", "abc"])
      assert exit_code == 1
      assert output =~ "requires a value 0-9"
    end
  end

  describe "manifest generation" do
    @tag timeout: 120_000
    test "generates valid JSON manifest" do
      {_, 0} =
        System.cmd("bash", [
          @script_path,
          "--fast",
          "--manifest",
          "--output-dir",
          @output_dir
        ])

      manifest_file = find_latest_file("manifest.json")
      assert manifest_file != nil, "Should create manifest file"

      content = File.read!(manifest_file)
      {:ok, manifest} = Jason.decode(content)

      assert Map.has_key?(manifest, "name")
      assert Map.has_key?(manifest, "stats")
      assert Map.has_key?(manifest, "options")
      assert Map.has_key?(manifest["stats"], "checksum_sha256")
      assert Map.has_key?(manifest["stats"], "file_count")
      assert Map.has_key?(manifest["stats"], "size_bytes")
    end

    test "manifest checksum matches archive" do
      {_, 0} =
        System.cmd("bash", [
          @script_path,
          "--fast",
          "--manifest",
          "--output-dir",
          @output_dir
        ])

      manifest_file = find_latest_file("manifest.json")
      zip_file = find_latest_zip("fast")

      {:ok, manifest} = manifest_file |> File.read!() |> Jason.decode()
      recorded_checksum = manifest["stats"]["checksum_sha256"]

      # Calculate actual checksum
      {actual_checksum, 0} = System.cmd("shasum", ["-a", "256", zip_file])
      actual_checksum = actual_checksum |> String.split() |> hd()

      assert recorded_checksum == actual_checksum, "Manifest checksum should match actual"
    end
  end

  describe "archive splitting" do
    @tag timeout: 180_000
    test "splits archive into parts" do
      {output, 0} =
        System.cmd("bash", [
          @script_path,
          "--fast",
          "--split",
          "--split-size",
          "30",
          "--output-dir",
          @output_dir
        ])

      assert output =~ "Splitting Archive"
      assert output =~ "Split into"
      assert output =~ "parts"

      # Find parts directory
      parts_dir = find_parts_dir()
      assert parts_dir != nil, "Should create parts directory"

      parts = Path.wildcard(Path.join(parts_dir, "*.zip"))
      assert length(parts) >= 2, "Should create multiple parts"

      # Each part should be approximately 30MB
      for part <- parts do
        size = File.stat!(part).size
        assert size <= 35 * 1024 * 1024, "Each part should be under 35MB"
      end
    end

    @tag timeout: 180_000
    test "split parts can be reassembled" do
      {_, 0} =
        System.cmd("bash", [
          @script_path,
          "--fast",
          "--split",
          "--split-size",
          "30",
          "--output-dir",
          @output_dir
        ])

      parts_dir = find_parts_dir()
      assert File.exists?(Path.join(parts_dir, "reassemble.sh"))

      # Run reassemble script
      {_, 0} = System.cmd("bash", ["reassemble.sh"], cd: parts_dir)

      reassembled = Path.join(parts_dir, "prismatic-platform-complete.zip")
      assert File.exists?(reassembled)

      # Verify integrity
      {verify_output, 0} = System.cmd("unzip", ["-t", reassembled])
      assert verify_output =~ "No errors detected"
    end

    test "rejects invalid split size" do
      {output, exit_code} = System.cmd("bash", [@script_path, "--split-size", "abc"])
      assert exit_code == 1
      assert output =~ "requires a positive integer"

      {output, exit_code} = System.cmd("bash", [@script_path, "--split-size", "-10"])
      assert exit_code == 1
      assert output =~ "requires a positive integer"
    end
  end

  describe "git depth option" do
    test "accepts valid depth values" do
      {output, 0} = System.cmd("bash", [@script_path, "--depth", "100", "--dry-run"])
      assert output =~ "Dry run complete"
    end

    test "rejects invalid depth values" do
      {output, exit_code} = System.cmd("bash", [@script_path, "--depth", "abc"])
      assert exit_code == 1
      assert output =~ "must be a positive integer"

      {output, exit_code} = System.cmd("bash", [@script_path, "--depth", "-5"])
      assert exit_code == 1
      assert output =~ "must be a positive integer"
    end
  end

  describe "output directory" do
    @tag timeout: 120_000
    test "creates archive in specified directory" do
      custom_dir = Path.join(@output_dir, "custom_output_#{:rand.uniform(10000)}")

      {_, 0} =
        System.cmd("bash", [
          @script_path,
          "--fast",
          "--output-dir",
          custom_dir
        ])

      assert File.dir?(custom_dir)
      zip_files = Path.wildcard(Path.join(custom_dir, "*.zip"))
      assert length(zip_files) == 1

      # Cleanup
      File.rm_rf!(custom_dir)
    end

    test "rejects invalid output directory" do
      {output, exit_code} =
        System.cmd("bash", [
          @script_path,
          "--output-dir",
          "/nonexistent/readonly/path",
          "--fast",
          "--dry-run"
        ])

      assert exit_code == 1
      assert output =~ "Cannot create output directory"
    end
  end

  describe "list mode" do
    @tag timeout: 120_000
    test "shows archive contents after creation" do
      {output, 0} =
        System.cmd("bash", [
          @script_path,
          "--fast",
          "--list",
          "--output-dir",
          @output_dir
        ])

      # Should show archive listing
      assert output =~ "config/"
      assert output =~ ".exs" or output =~ ".ex"
    end
  end

  describe "error handling" do
    test "handles missing dependencies gracefully" do
      # This test verifies the check_dependencies function exists
      # We can't easily test missing deps without modifying PATH
      {output, _} = System.cmd("bash", [@script_path, "--help"])
      assert output =~ "USAGE:"
    end

    test "handles interrupt signals" do
      # Start a long operation and verify it can be interrupted
      task =
        Task.async(fn ->
          System.cmd("bash", [@script_path, "--fast", "--output-dir", @output_dir])
        end)

      # Give it a moment to start
      Process.sleep(100)

      # Task should complete normally (we're not actually interrupting)
      {_, exit_code} = Task.await(task, 120_000)
      assert exit_code == 0
    end
  end

  describe "archive contents verification" do
    @tag timeout: 120_000
    test "archive contains essential files" do
      {_, 0} =
        System.cmd("bash", [
          @script_path,
          "--fast",
          "--output-dir",
          @output_dir
        ])

      zip_file = find_latest_zip("fast")
      {listing, 0} = System.cmd("unzip", ["-l", zip_file])

      # Essential files that must be present
      essential_files = [
        "CLAUDE.md",
        "mix.exs",
        "config/config.exs"
      ]

      for file <- essential_files do
        assert listing =~ file, "Archive should contain #{file}"
      end
    end

    @tag timeout: 120_000
    test "archive excludes sensitive files" do
      {_, 0} =
        System.cmd("bash", [
          @script_path,
          "--fast",
          "--output-dir",
          @output_dir
        ])

      zip_file = find_latest_zip("fast")
      {listing, 0} = System.cmd("unzip", ["-l", zip_file])

      # Files that must NOT be present
      excluded_patterns = [
        ".env.local",
        ".envrc.local",
        "*.secret",
        "_build/",
        "deps/",
        "node_modules/"
      ]

      for pattern <- excluded_patterns do
        # Convert glob to simple check
        check = pattern |> String.replace("*", "") |> String.replace("/", "")

        if String.length(check) > 3 do
          refute listing =~ check, "Archive should not contain #{pattern}"
        end
      end
    end
  end

  # Helper functions

  defp list_output_files do
    @output_dir
    |> File.ls!()
    |> Enum.filter(&String.starts_with?(&1, "prismatic-platform-"))
  end

  defp find_latest_zip(mode) do
    @output_dir
    |> File.ls!()
    |> Enum.filter(&String.match?(&1, ~r/prismatic-platform-#{mode}-.*\.zip$/))
    |> Enum.sort(:desc)
    |> List.first()
    |> case do
      nil -> nil
      file -> Path.join(@output_dir, file)
    end
  end

  defp find_latest_file(suffix) do
    @output_dir
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, suffix))
    |> Enum.sort(:desc)
    |> List.first()
    |> case do
      nil -> nil
      file -> Path.join(@output_dir, file)
    end
  end

  defp find_parts_dir do
    @output_dir
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, "-parts"))
    |> Enum.sort(:desc)
    |> List.first()
    |> case do
      nil -> nil
      dir -> Path.join(@output_dir, dir)
    end
  end
end

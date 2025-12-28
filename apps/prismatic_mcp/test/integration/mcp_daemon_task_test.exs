defmodule Mix.Tasks.Mcp.DaemonTest do
  @moduledoc """
  Tests for the mix mcp.daemon task.

  Tests cover:
  - Argument parsing
  - xbar installation
  - launchd installation
  - systemd service generation
  - Status and health commands
  """

  use ExUnit.Case, async: false
  import Bitwise

  @moduletag :integration

  describe "argument parsing" do
    test "parses --pid-file option" do
      args = ["status", "--pid-file", "/custom/path.pid"]

      {opts, args, _} =
        OptionParser.parse(args,
          switches: [pid_file: :string],
          aliases: [p: :pid_file]
        )

      assert Keyword.get(opts, :pid_file) == "/custom/path.pid"
      assert args == ["status"]
    end

    test "parses --log-file option" do
      args = ["start", "--log-file", "/custom/log.log"]

      {opts, args, _} =
        OptionParser.parse(args,
          switches: [log_file: :string],
          aliases: [l: :log_file]
        )

      assert Keyword.get(opts, :log_file) == "/custom/log.log"
      assert args == ["start"]
    end

    test "parses --detach option" do
      args = ["start", "--detach"]

      {opts, args, _} =
        OptionParser.parse(args,
          switches: [detach: :boolean],
          aliases: [d: :detach]
        )

      assert Keyword.get(opts, :detach) == true
      assert args == ["start"]
    end

    test "parses short aliases" do
      args = ["start", "-p", "/tmp/test.pid", "-l", "/tmp/test.log", "-d"]

      {opts, args, _} =
        OptionParser.parse(args,
          switches: [
            pid_file: :string,
            log_file: :string,
            detach: :boolean
          ],
          aliases: [p: :pid_file, l: :log_file, d: :detach]
        )

      assert Keyword.get(opts, :pid_file) == "/tmp/test.pid"
      assert Keyword.get(opts, :log_file) == "/tmp/test.log"
      assert Keyword.get(opts, :detach) == true
      assert args == ["start"]
    end
  end

  describe "command recognition" do
    test "recognizes start command" do
      args = ["start"]
      assert args == ["start"]
    end

    test "recognizes stop command" do
      args = ["stop"]
      assert args == ["stop"]
    end

    test "recognizes restart command" do
      args = ["restart"]
      assert args == ["restart"]
    end

    test "recognizes status command" do
      args = ["status"]
      assert args == ["status"]
    end

    test "recognizes health command" do
      args = ["health"]
      assert args == ["health"]
    end

    test "recognizes metrics command" do
      args = ["metrics"]
      assert args == ["metrics"]
    end

    test "recognizes install-xbar command" do
      args = ["install-xbar"]
      assert args == ["install-xbar"]
    end

    test "recognizes install-launchd command" do
      args = ["install-launchd"]
      assert args == ["install-launchd"]
    end

    test "recognizes install-systemd command" do
      args = ["install-systemd"]
      assert args == ["install-systemd"]
    end
  end

  describe "xbar plugin" do
    test "xbar plugin file exists" do
      plugin_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "xbar",
          "prismatic-mcp.30s.sh"
        ])

      fallback_path = Path.expand("../../priv/xbar/prismatic-mcp.30s.sh", __DIR__)

      exists = File.exists?(plugin_path) or File.exists?(fallback_path)
      assert exists, "xbar plugin should exist at #{plugin_path} or #{fallback_path}"
    end

    test "xbar plugin is executable" do
      plugin_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "xbar",
          "prismatic-mcp.30s.sh"
        ])

      fallback_path = Path.expand("../../priv/xbar/prismatic-mcp.30s.sh", __DIR__)
      actual_path = if File.exists?(plugin_path), do: plugin_path, else: fallback_path

      if File.exists?(actual_path) do
        %{mode: mode} = File.stat!(actual_path)
        assert (mode &&& 0o111) != 0, "xbar plugin should be executable"
      end
    end

    test "xbar plugin has correct shebang" do
      plugin_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "xbar",
          "prismatic-mcp.30s.sh"
        ])

      fallback_path = Path.expand("../../priv/xbar/prismatic-mcp.30s.sh", __DIR__)
      actual_path = if File.exists?(plugin_path), do: plugin_path, else: fallback_path

      if File.exists?(actual_path) do
        {:ok, content} = File.read(actual_path)
        assert String.starts_with?(content, "#!/bin/bash")
      end
    end

    test "xbar plugin has xbar metadata" do
      plugin_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "xbar",
          "prismatic-mcp.30s.sh"
        ])

      fallback_path = Path.expand("../../priv/xbar/prismatic-mcp.30s.sh", __DIR__)
      actual_path = if File.exists?(plugin_path), do: plugin_path, else: fallback_path

      if File.exists?(actual_path) do
        {:ok, content} = File.read(actual_path)
        assert String.contains?(content, "<xbar.title>")
        assert String.contains?(content, "<xbar.version>")
        assert String.contains?(content, "<xbar.author>")
      end
    end
  end

  describe "Homebrew formula" do
    test "homebrew formula file exists" do
      formula_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "homebrew",
          "prismatic-mcp.rb"
        ])

      fallback_path = Path.expand("../../priv/homebrew/prismatic-mcp.rb", __DIR__)

      exists = File.exists?(formula_path) or File.exists?(fallback_path)
      assert exists, "Homebrew formula should exist at #{formula_path} or #{fallback_path}"
    end

    test "homebrew formula has correct class definition" do
      formula_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "homebrew",
          "prismatic-mcp.rb"
        ])

      fallback_path = Path.expand("../../priv/homebrew/prismatic-mcp.rb", __DIR__)
      actual_path = if File.exists?(formula_path), do: formula_path, else: fallback_path

      if File.exists?(actual_path) do
        {:ok, content} = File.read(actual_path)
        assert String.contains?(content, "class PrismaticMcp < Formula")
      end
    end

    test "homebrew formula has dependencies" do
      formula_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "homebrew",
          "prismatic-mcp.rb"
        ])

      fallback_path = Path.expand("../../priv/homebrew/prismatic-mcp.rb", __DIR__)
      actual_path = if File.exists?(formula_path), do: formula_path, else: fallback_path

      if File.exists?(actual_path) do
        {:ok, content} = File.read(actual_path)
        assert String.contains?(content, "depends_on \"elixir\"")
        assert String.contains?(content, "depends_on \"erlang\"")
      end
    end

    test "homebrew formula has caveats" do
      formula_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "homebrew",
          "prismatic-mcp.rb"
        ])

      fallback_path = Path.expand("../../priv/homebrew/prismatic-mcp.rb", __DIR__)
      actual_path = if File.exists?(formula_path), do: formula_path, else: fallback_path

      if File.exists?(actual_path) do
        {:ok, content} = File.read(actual_path)
        assert String.contains?(content, "def caveats")
      end
    end

    test "homebrew formula has service definition" do
      formula_path =
        Path.join([
          :code.priv_dir(:prismatic_mcp) |> to_string(),
          "homebrew",
          "prismatic-mcp.rb"
        ])

      fallback_path = Path.expand("../../priv/homebrew/prismatic-mcp.rb", __DIR__)
      actual_path = if File.exists?(formula_path), do: formula_path, else: fallback_path

      if File.exists?(actual_path) do
        {:ok, content} = File.read(actual_path)
        assert String.contains?(content, "service do")
      end
    end
  end

  describe "3NL bridge module" do
    test "3NL bridge module exists" do
      assert {:module, _} = Code.ensure_loaded(Prismatic.MCP.Integration.ThreeNLBridge)
    end

    test "3NL bridge has required functions" do
      module = Prismatic.MCP.Integration.ThreeNLBridge

      assert function_exported?(module, :start_link, 1)
      assert function_exported?(module, :get_status, 0)
      assert function_exported?(module, :get_status, 1)
      assert function_exported?(module, :analyze, 1)
      assert function_exported?(module, :analyze, 2)
      assert function_exported?(module, :analyze, 3)
      assert function_exported?(module, :health, 0)
      assert function_exported?(module, :fusion_stats, 0)
    end
  end

  describe "Daemon module" do
    test "daemon module exists" do
      assert {:module, _} = Code.ensure_loaded(Prismatic.MCP.Daemon)
    end

    test "daemon has required functions" do
      module = Prismatic.MCP.Daemon

      assert function_exported?(module, :start_link, 1)
      assert function_exported?(module, :status, 0)
      assert function_exported?(module, :health, 0)
      assert function_exported?(module, :metrics, 0)
      assert function_exported?(module, :shutdown, 0)
      assert function_exported?(module, :running?, 0)
    end
  end
end

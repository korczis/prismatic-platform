class PrismaticMcpCluster < Formula
  desc "Standalone MCP Server with Cluster Coordination"
  homepage "https://github.com/korczis/prismatic-mcp-cluster"
  url "https://github.com/korczis/prismatic-mcp-cluster/releases/download/v1.0.0/prismatic-mcp-cluster-1.0.0.tar.gz"
  sha256 "TBD"  # Will be calculated during release
  license "Apache-2.0"

  depends_on "erlang@27"
  depends_on "elixir"

  def install
    # Install binary release
    libexec.install Dir["*"]

    # Create symlinks for executables
    bin.install_symlink libexec/"bin/prismatic_mcp_cluster"

    # Install configuration
    (etc/"prismatic-mcp-cluster").install libexec/"config/releases.exs"

    # Create log directory
    (var/"log/prismatic-mcp-cluster").mkpath

    # Create data directory
    (var/"lib/prismatic-mcp-cluster").mkpath
  end

  def post_install
    # Set proper permissions
    (var/"log/prismatic-mcp-cluster").chmod 0755
    (var/"lib/prismatic-mcp-cluster").chmod 0755

    # Create default configuration if it doesn't exist
    unless (etc/"prismatic-mcp-cluster/config.exs").exist?
      (etc/"prismatic-mcp-cluster/config.exs").write default_config
    end
  end

  service do
    run [opt_bin/"prismatic_mcp_cluster", "start"]
    environment_variables PRISMATIC_MCP_CLUSTER_LOG_DIR: var/"log/prismatic-mcp-cluster"
    environment_variables PRISMATIC_MCP_CLUSTER_DATA_DIR: var/"lib/prismatic-mcp-cluster"
    environment_variables PRISMATIC_MCP_CLUSTER_HTTP_PORT: "3000"
    environment_variables PRISMATIC_MCP_CLUSTER_NODE_NAME: "prismatic_mcp_cluster@localhost"
    keep_alive true
    log_path var/"log/prismatic-mcp-cluster/stdout.log"
    error_log_path var/"log/prismatic-mcp-cluster/stderr.log"
  end

  test do
    # Check that the binary exists and is executable
    assert_predicate bin/"prismatic_mcp_cluster", :exist?
    assert_predicate bin/"prismatic_mcp_cluster", :executable?

    # Test version command
    output = shell_output("#{bin}/prismatic_mcp_cluster version")
    assert_match "1.0.0", output

    # Test that it can start and stop cleanly
    ENV["PRISMATIC_MCP_CLUSTER_HTTP_PORT"] = "0"  # Random port
    ENV["PRISMATIC_MCP_CLUSTER_NODE_NAME"] = "test_node@localhost"

    begin
      pid = spawn("#{bin}/prismatic_mcp_cluster", "start")
      sleep 5

      # Check that the process is running
      assert Process.kill(0, pid) == 1

      # Stop cleanly
      system "#{bin}/prismatic_mcp_cluster", "stop"
      Process.wait(pid)
    rescue => e
      # Cleanup in case of test failure
      system "pkill", "-f", "prismatic_mcp_cluster"
      raise e
    end
  end

  private

  def default_config
    <<~EOS
      import Config

      # Prismatic MCP Cluster Configuration
      config :prismatic_mcp_cluster,
        # HTTP server configuration
        http: [port: System.get_env("PRISMATIC_MCP_CLUSTER_HTTP_PORT", "3000") |> String.to_integer()],

        # Clustering configuration
        cluster: [
          strategy: :local,  # Change to :dns, :kubernetes, etc. for production
          node_name: System.get_env("PRISMATIC_MCP_CLUSTER_NODE_NAME", "prismatic_mcp_cluster@localhost")
        ]

      # Logging configuration
      config :logger,
        level: :info,
        backends: [:console, {LoggerFileBackend, :file}]

      config :logger, :file,
        path: System.get_env("PRISMATIC_MCP_CLUSTER_LOG_DIR", "/tmp") <> "/prismatic-mcp-cluster.log",
        level: :info
    EOS
  end
end
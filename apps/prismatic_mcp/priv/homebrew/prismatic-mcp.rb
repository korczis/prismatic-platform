# Homebrew Formula for Prismatic MCP
# Install: brew install --build-from-source ./prismatic-mcp.rb
# Or add tap: brew tap korczis/prismatic && brew install prismatic-mcp

class PrismaticMcp < Formula
  desc "Model Context Protocol daemon for Claude Code integration"
  homepage "https://gitlab.com/korczis/prismatic-platform"
  version "1.0.0"

  # For local development, use the local path
  # url "file://#{HOMEBREW_CACHE}/prismatic-mcp-1.0.0.tar.gz"
  # For release, use GitLab releases
  url "https://gitlab.com/korczis/prismatic-platform/-/archive/main/prismatic-platform-main.tar.gz"
  sha256 "PLACEHOLDER_SHA256"

  license "MIT"
  head "https://gitlab.com/korczis/prismatic-platform.git", branch: "main"

  # Dependencies
  depends_on "elixir" => "1.15"
  depends_on "erlang" => "26"
  depends_on "postgresql@15"

  # Optional dependencies
  uses_from_macos "curl"

  def install
    # Set build environment
    ENV["MIX_ENV"] = "prod"
    ENV["MIX_HOME"] = "#{buildpath}/.mix"
    ENV["HEX_HOME"] = "#{buildpath}/.hex"

    # Install Hex and Rebar if not present
    system "mix", "local.hex", "--force"
    system "mix", "local.rebar", "--force"

    # Get dependencies
    system "mix", "deps.get", "--only", "prod"
    system "mix", "deps.compile"

    # Compile the application
    system "mix", "compile"

    # Build release
    system "mix", "release", "prismatic_mcp"

    # Install the release
    prefix.install Dir["_build/prod/rel/prismatic_mcp/*"]

    # Install the CLI wrapper
    (bin/"prismatic-mcp").write <<~EOS
      #!/bin/bash
      export RELEASE_NODE="prismatic_mcp@127.0.0.1"
      export RELEASE_COOKIE="prismatic_mcp_cookie"
      exec "#{prefix}/bin/prismatic_mcp" "$@"
    EOS

    # Install xbar plugin
    (share/"xbar").mkpath
    cp "apps/prismatic_mcp/priv/xbar/prismatic-mcp.30s.sh", share/"xbar/"

    # Install launchd plist
    (prefix/"LaunchAgents").mkpath
    (prefix/"LaunchAgents/com.prismatic.mcp.plist").write <<~EOS
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <dict>
          <key>Label</key>
          <string>com.prismatic.mcp</string>
          <key>ProgramArguments</key>
          <array>
              <string>#{opt_bin}/prismatic-mcp</string>
              <string>start</string>
          </array>
          <key>RunAtLoad</key>
          <true/>
          <key>KeepAlive</key>
          <dict>
              <key>SuccessfulExit</key>
              <false/>
          </dict>
          <key>StandardOutPath</key>
          <string>#{var}/log/prismatic-mcp.log</string>
          <key>StandardErrorPath</key>
          <string>#{var}/log/prismatic-mcp.error.log</string>
      </dict>
      </plist>
    EOS
  end

  def post_install
    # Create log directory
    (var/"log").mkpath

    # Create data directory
    (var/"prismatic-mcp").mkpath
  end

  def caveats
    <<~EOS
      Prismatic MCP has been installed!

      To start the daemon manually:
        prismatic-mcp start

      To start as a background service:
        brew services start prismatic-mcp

      To install the xbar plugin:
        cp #{share}/xbar/prismatic-mcp.30s.sh ~/Library/Application\\ Support/xbar/plugins/
        chmod +x ~/Library/Application\\ Support/xbar/plugins/prismatic-mcp.30s.sh

      Configuration files are stored in:
        #{var}/prismatic-mcp/

      Log files are stored in:
        #{var}/log/prismatic-mcp.log

      For Claude Code integration, add to your MCP config:
        {
          "mcpServers": {
            "prismatic-mcp": {
              "command": "#{opt_bin}/prismatic-mcp",
              "args": ["rpc", "--stdio"]
            }
          }
        }
    EOS
  end

  service do
    run [opt_bin/"prismatic-mcp", "start"]
    keep_alive true
    log_path var/"log/prismatic-mcp.log"
    error_log_path var/"log/prismatic-mcp.error.log"
    working_dir var/"prismatic-mcp"
  end

  test do
    # Test that the binary runs
    assert_match "Prismatic MCP", shell_output("#{bin}/prismatic-mcp version 2>&1", 0)

    # Test daemon status check
    output = shell_output("#{bin}/prismatic-mcp status 2>&1", 0)
    assert_match(/Status:/, output)
  end
end

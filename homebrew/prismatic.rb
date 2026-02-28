# Prismatic Platform - Homebrew Formula
# File: homebrew/prismatic.rb
# Usage: brew tap your-org/prismatic && brew install prismatic

class Prismatic < Formula
  desc "Intelligence & OSINT Platform with 192 AI agents"
  homepage "https://github.com/your-org/prismatic-platform"
  url "https://github.com/your-org/prismatic-platform/archive/v0.3.0.tar.gz"
  sha256 "YOUR_SHA256_HERE"  # Generate with: shasum -a 256 prismatic-v0.3.0.tar.gz
  license "MIT"
  version "0.3.0"

  depends_on "elixir"
  depends_on "node"
  depends_on "postgresql@14"
  depends_on "redis"
  depends_on "fswatch"  # For hot reload

  def install
    # Set production environment
    ENV["MIX_ENV"] = "prod"

    # Install Elixir dependencies
    system "mix", "deps.get", "--only", "prod"

    # Install Node.js dependencies for assets
    if Dir.exist?("apps/prismatic_web/assets")
      cd "apps/prismatic_web/assets" do
        system "npm", "ci", "--production"
        system "npm", "run", "build"
      end
    end

    # Compile application
    system "mix", "compile", "--warnings-as-errors"

    # Build release
    system "mix", "release", "prismatic", "--path", "#{prefix}/lib/prismatic"

    # Install binary wrapper
    (bin/"prismatic").write <<~EOS
      #!/bin/bash
      export MIX_ENV=prod
      export RELEASE_DISTRIBUTION=none
      exec "#{prefix}/lib/prismatic/bin/prismatic" "$@"
    EOS

    # Install service management scripts
    bin.install "scripts/service-management.sh" => "prismatic-service"
    bin.install "scripts/hot-reload-watcher.sh" => "prismatic-watch"

    # Install configuration templates
    (etc/"prismatic").mkpath
    (etc/"prismatic").install ".env.mcp.template" => "env.mcp.template" if File.exist?(".env.mcp.template")
    (etc/"prismatic").install "config/runtime.exs" => "runtime.exs" if File.exist?("config/runtime.exs")

    # Install LaunchAgent for macOS service
    (prefix/"LaunchAgents").mkpath
    (prefix/"LaunchAgents").install "macos/com.prismatic.platform.plist"
  end

  def post_install
    puts ""
    puts "🚀 Prismatic Platform installed successfully!"
    puts ""
    puts "📋 Next steps:"
    puts ""
    puts "1. Initialize configuration:"
    puts "   prismatic-service init"
    puts ""
    puts "2. Start services (PostgreSQL, Redis):"
    puts "   brew services start postgresql@14"
    puts "   brew services start redis"
    puts ""
    puts "3. Setup database:"
    puts "   createdb prismatic_prod"
    puts ""
    puts "4. Configure environment:"
    puts "   cp #{etc}/prismatic/env.mcp.template ~/.prismatic.env"
    puts "   # Edit ~/.prismatic.env with your settings"
    puts ""
    puts "5. Start Prismatic Platform:"
    puts "   brew services start prismatic"
    puts "   # OR for development:"
    puts "   prismatic-watch &  # Start hot reload watcher"
    puts "   prismatic start    # Start application"
    puts ""
    puts "📊 Web Interface:"
    puts "   http://localhost:4000"
    puts ""
    puts "🔍 Health Check:"
    puts "   curl http://localhost:4000/api/health"
    puts ""
  end

  service do
    run [opt_bin/"prismatic", "start"]
    working_dir var/"prismatic"
    log_path var/"log/prismatic.log"
    error_log_path var/"log/prismatic_error.log"
    environment_variables PATH: std_service_path_env, MIX_ENV: "prod"
    keep_alive true
    restart_delay 10
  end

  test do
    # Test binary exists and is executable
    assert_predicate bin/"prismatic", :exist?
    assert_predicate bin/"prismatic", :executable?

    # Test service management script
    assert_predicate bin/"prismatic-service", :exist?
    assert_predicate bin/"prismatic-service", :executable?

    # Test hot reload watcher
    assert_predicate bin/"prismatic-watch", :exist?
    assert_predicate bin/"prismatic-watch", :executable?

    # Test help commands
    system bin/"prismatic-service", "--help"
    system bin/"prismatic-watch", "--help"
  end
end
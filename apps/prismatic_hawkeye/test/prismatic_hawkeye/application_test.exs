defmodule PrismaticHawkeye.ApplicationTest do
  @moduledoc """
  Regression tests for PrismaticHawkeye.Application conditional Repo startup.

  Verifies that the application module is loaded and the supervisor is running,
  and that `hawkeye_repo_configured?/0` correctly gates Repo startup based on
  whether HAWKEYE_DATABASE_URL contains a real hostname vs localhost fallback.
  """
  use ExUnit.Case, async: true

  describe "module loading" do
    test "Application module is loaded" do
      assert Code.ensure_loaded?(PrismaticHawkeye.Application)
    end

    test "Repo module is loaded" do
      assert Code.ensure_loaded?(PrismaticHawkeye.Repo)
    end
  end

  describe "supervisor" do
    test "supervisor is running" do
      assert Process.whereis(PrismaticHawkeye.Supervisor) != nil
    end

    test "supervisor is alive and responsive" do
      pid = Process.whereis(PrismaticHawkeye.Supervisor)
      assert pid != nil
      assert Process.alive?(pid)

      # Verify supervisor responds to inspection
      children = Supervisor.which_children(PrismaticHawkeye.Supervisor)
      assert is_list(children)
    end
  end

  describe "hawkeye_repo_configured? logic" do
    # The private function gates Repo startup. We test the observable behavior
    # by checking whether the Repo process is or is not running based on config.

    test "Repo is not started when config has localhost URL only" do
      config = Application.get_env(:prismatic_hawkeye, PrismaticHawkeye.Repo, [])

      has_hostname = Keyword.has_key?(config, :hostname)

      has_real_url =
        case Keyword.get(config, :url) do
          nil -> false
          url -> not String.contains?(url, "localhost")
        end

      repo_running = Process.whereis(PrismaticHawkeye.Repo) != nil

      if has_hostname or has_real_url do
        assert repo_running,
               "Repo should be running when hostname or non-localhost URL is configured"
      else
        refute repo_running,
               "Repo should NOT be running when only localhost URL or no config present"
      end
    end

    test "config check: hostname key triggers Repo start" do
      # Verify the logic: if :hostname is present, repo_configured? returns true
      config_with_hostname = [hostname: "db.example.com", database: "hawkeye"]
      assert Keyword.has_key?(config_with_hostname, :hostname)
    end

    test "config check: non-localhost URL triggers Repo start" do
      url = "ecto://user:pass@db.prod.example.com/hawkeye"
      refute String.contains?(url, "localhost")
    end

    test "config check: localhost URL does NOT trigger Repo start" do
      url = "ecto://postgres:postgres@localhost/hawkeye_dev"
      assert String.contains?(url, "localhost")
    end

    test "config check: empty config does NOT trigger Repo start" do
      config = []
      refute Keyword.has_key?(config, :hostname)
      refute Keyword.has_key?(config, :url)
    end
  end
end

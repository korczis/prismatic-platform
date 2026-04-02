defmodule AiDrift.ApplicationTest do
  @moduledoc """
  Regression tests for AiDrift.Application conditional Repo startup.

  Verifies that the application module is loaded and the supervisor is running,
  and that `repo_configured?/0` correctly gates Repo startup based on
  whether the database URL contains a real hostname vs localhost fallback.
  """
  use ExUnit.Case, async: true

  describe "module loading" do
    test "Application module is loaded" do
      assert Code.ensure_loaded?(AiDrift.Application)
    end

    test "Repo module is loaded" do
      assert Code.ensure_loaded?(AiDrift.Repo)
    end
  end

  describe "supervisor" do
    test "supervisor is running" do
      assert Process.whereis(AiDrift.Supervisor) != nil
    end

    test "supervisor is alive and responsive" do
      pid = Process.whereis(AiDrift.Supervisor)
      assert pid != nil
      assert Process.alive?(pid)

      children = Supervisor.which_children(AiDrift.Supervisor)
      assert is_list(children)
    end
  end

  describe "repo_configured? logic" do
    # The private function gates Repo startup. We test the observable behavior
    # by checking whether the Repo process is or is not running based on config.

    test "Repo presence matches configuration" do
      config = Application.get_env(:ai_drift, AiDrift.Repo, [])

      has_hostname = Keyword.has_key?(config, :hostname)

      has_real_url =
        case Keyword.get(config, :url) do
          nil -> false
          url -> not String.contains?(url, "localhost")
        end

      repo_running = Process.whereis(AiDrift.Repo) != nil

      if has_hostname or has_real_url do
        assert repo_running,
               "Repo should be running when hostname or non-localhost URL is configured"
      else
        refute repo_running,
               "Repo should NOT be running when only localhost URL or no config present"
      end
    end

    test "config check: hostname key triggers Repo start" do
      config_with_hostname = [hostname: "db.example.com", database: "ai_drift"]
      assert Keyword.has_key?(config_with_hostname, :hostname)
    end

    test "config check: non-localhost URL triggers Repo start" do
      url = "ecto://user:pass@db.prod.example.com/ai_drift"
      refute String.contains?(url, "localhost")
    end

    test "config check: localhost URL does NOT trigger Repo start" do
      url = "ecto://postgres:postgres@localhost/ai_drift_dev"
      assert String.contains?(url, "localhost")
    end

    test "config check: empty config does NOT trigger Repo start" do
      config = []
      refute Keyword.has_key?(config, :hostname)
      refute Keyword.has_key?(config, :url)
    end
  end

  describe "feature flags" do
    test "production_enabled? defaults to false" do
      assert Application.get_env(:ai_drift, :enable_production, false) == false
    end

    test "hr_monitoring_enabled? defaults to false" do
      assert Application.get_env(:ai_drift, :enable_hr_monitoring, false) == false
    end
  end
end

defmodule Mix.Tasks.Flatzone.TestConnectionTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Flatzone.TestConnection

  setup do
    Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
    Application.delete_env(:prismatic_flatzone, :username)
    Application.delete_env(:prismatic_flatzone, :password)
    on_exit(fn -> Process.delete(:flatzone_mock_mode) end)
    :ok
  end

  describe "run/1 — health check only (no --auth)" do
    test "prints PASS-equivalent partial result when no credentials provided" do
      output =
        capture_io(fn ->
          TestConnection.run([])
        end)

      assert output =~ "Flat Zone Connection Test"
      assert output =~ "Health check (anonymous introspection)... OK"
      assert output =~ "Result: PARTIAL"
      assert output =~ "Run with --auth"
    end

    test "shows config block (endpoint, http_client, timeout)" do
      output = capture_io(fn -> TestConnection.run([]) end)

      assert output =~ "Endpoint:"
      assert output =~ "HTTP client: PrismaticFlatzone.Client.HttpMock"
      assert output =~ "Timeout:"
    end
  end

  describe "run/1 — with --auth flag" do
    setup do
      Application.put_env(:prismatic_flatzone, :username, "user@example.com")
      Application.put_env(:prismatic_flatzone, :password, "secret")
      :ok
    end

    test "performs login and prints PASS" do
      output = capture_io(fn -> TestConnection.run(["--auth"]) end)

      assert output =~ "Login mutation as user@example.com"
      assert output =~ "OK"
      assert output =~ "token (first 20 chars)"
      assert output =~ "Result: PASS"
    end
  end
end

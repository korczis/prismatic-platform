defmodule Prismatic.Core.SelfTestAdapterTest do
  use ExUnit.Case, async: false

  alias Prismatic.Core.SelfTestAdapter

  describe "prismatization adapter contract" do
    test "init/1 returns initial state" do
      res = SelfTestAdapter.init(%{})
      assert match?({:ok, %{last_result: nil, opts: %{}}}, res)
    end

    test "execute/2 triggers self-test run and returns result" do
      {:ok, result} = SelfTestAdapter.execute(nil, %{})
      assert is_map(result)
      assert Map.has_key?(result, :verdict)
      assert result.verdict in [:green, :yellow, :red]
      assert Map.has_key?(result, :timestamp)
      assert is_list(result.checks)

      Enum.each(result.checks, fn check ->
        assert Map.has_key?(check, :name)
        assert Map.has_key?(check, :ok?)
        assert Map.has_key?(check, :duration_ms)
      end)
    end

    test "check/0 returns introspection verdict and structure" do
      # ensure recent result
      _ = SelfTestAdapter.execute(nil, %{})
      info = SelfTestAdapter.check()
      assert is_map(info)
      assert Map.has_key?(info, :status)
      assert info.status in [:green, :yellow, :red]
      assert is_map(info.details)
      assert Map.has_key?(info.details, :checks)
      assert is_list(info.details.checks)
      assert Map.has_key?(info.details, :timestamp)
    end

    test "write_evidence_artifact/1 writes JSON artifact file" do
      {:ok, result} = SelfTestAdapter.execute(nil, %{})
      path = SelfTestAdapter.write_evidence_artifact(result)
      assert is_binary(path)
      assert String.ends_with?(path, ".json")
      assert File.exists?(path)
      content = File.read!(path)
      assert String.contains?(content, "\"verdict\"")
      assert String.contains?(content, "\"timestamp\"")
      File.rm!(path)
    end

    test "shutdown/1 returns :ok" do
      assert SelfTestAdapter.shutdown(%{}) == :ok
    end
  end
end

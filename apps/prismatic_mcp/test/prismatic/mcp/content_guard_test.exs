defmodule Prismatic.MCP.ContentGuardTest do
  @moduledoc """
  Unit tests for Prismatic.MCP.ContentGuard.

  Integration coverage with the Foundation file tools lives in
  foundation_13_17_test.exs and foundation_file_tools_test.exs.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.ContentGuard

  describe "validate_content/2" do
    test "accepts a normal Elixir source body" do
      content = "defmodule MyApp do\n  def hello, do: :world\nend\n"
      assert {:ok, ^content} = ContentGuard.validate_content(content, "lib/my_app.ex")
    end

    test "rejects binary content for a text file extension" do
      binary = <<0, 1, 2, 3, 4, 5, 6, 7>>
      assert {:error, _} = ContentGuard.validate_content(binary, "lib/app.ex")
    end
  end

  describe "sanitize_content/2" do
    test "returns same content when nothing to sanitize" do
      content = "regular text"
      assert {:ok, _} = ContentGuard.sanitize_content(content, "docs/notes.md")
    end
  end

  describe "check_sensitive_content/1" do
    test "returns :clean for benign text" do
      assert {:clean, []} = ContentGuard.check_sensitive_content("hello world")
    end

    test "flags an explicit private key block as sensitive" do
      key_blob = "-----BEGIN RSA PRIVATE KEY-----\nfake==\n-----END RSA PRIVATE KEY-----"
      {tag, findings} = ContentGuard.check_sensitive_content(key_blob)
      assert tag == :sensitive
      assert is_list(findings)
      refute findings == []
    end
  end

  describe "validation_stats/0" do
    test "returns a map" do
      stats = ContentGuard.validation_stats()
      assert is_map(stats)
    end
  end
end

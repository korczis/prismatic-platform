defmodule PrismaticCodeComponentsTest do
  use ExUnit.Case
  doctest PrismaticCodeComponents

  describe "version/0" do
    test "returns a version string" do
      version = PrismaticCodeComponents.version()
      assert is_binary(version)
      assert String.length(version) > 0
    end
  end

  describe "supported_themes/0" do
    test "returns list of supported themes" do
      themes = PrismaticCodeComponents.supported_themes()

      assert is_list(themes)
      assert "github-dark" in themes
      assert "github-light" in themes
      assert "prismatic-purple" in themes
      assert "high-contrast" in themes
    end
  end

  describe "supported_features/0" do
    test "returns list of supported features" do
      features = PrismaticCodeComponents.supported_features()

      assert is_list(features)
      assert :copy in features
      assert :line_numbers in features
      assert :badge in features
      assert :highlight_lines in features
    end
  end

  describe "validate_language/1" do
    test "validates supported languages" do
      assert {:ok, "elixir"} = PrismaticCodeComponents.validate_language("elixir")
      assert {:ok, "typescript"} = PrismaticCodeComponents.validate_language("TypeScript")
      assert {:ok, "javascript"} = PrismaticCodeComponents.validate_language("JAVASCRIPT")
      assert {:ok, "python"} = PrismaticCodeComponents.validate_language("python")
    end

    test "rejects unsupported languages" do
      assert {:error, _} = PrismaticCodeComponents.validate_language("cobol")
      assert {:error, _} = PrismaticCodeComponents.validate_language("fortran")
    end

    test "handles invalid input types" do
      assert {:error, _} = PrismaticCodeComponents.validate_language(nil)
      assert {:error, _} = PrismaticCodeComponents.validate_language(123)
      assert {:error, _} = PrismaticCodeComponents.validate_language(%{})
    end
  end

  describe "validate_theme/1" do
    test "validates supported themes" do
      assert {:ok, "github-dark"} = PrismaticCodeComponents.validate_theme("github-dark")
      assert {:ok, "prismatic-purple"} = PrismaticCodeComponents.validate_theme("prismatic-purple")
    end

    test "rejects unsupported themes" do
      assert {:error, _} = PrismaticCodeComponents.validate_theme("invalid-theme")
      assert {:error, _} = PrismaticCodeComponents.validate_theme("custom-theme")
    end

    test "handles invalid input types" do
      assert {:error, _} = PrismaticCodeComponents.validate_theme(nil)
      assert {:error, _} = PrismaticCodeComponents.validate_theme(123)
    end
  end

  describe "validate_features/1" do
    test "validates supported features" do
      assert {:ok, [:copy]} = PrismaticCodeComponents.validate_features([:copy])
      assert {:ok, [:copy, :line_numbers]} = PrismaticCodeComponents.validate_features([:copy, :line_numbers])
      assert {:ok, []} = PrismaticCodeComponents.validate_features([])
    end

    test "rejects unsupported features" do
      assert {:error, _} = PrismaticCodeComponents.validate_features([:invalid_feature])
      assert {:error, _} = PrismaticCodeComponents.validate_features([:copy, :invalid])
    end

    test "handles invalid input types" do
      assert {:error, _} = PrismaticCodeComponents.validate_features(nil)
      assert {:error, _} = PrismaticCodeComponents.validate_features("copy")
      assert {:error, _} = PrismaticCodeComponents.validate_features(%{copy: true})
    end
  end
end
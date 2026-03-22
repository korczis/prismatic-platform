defmodule PrismaticWeb.SEO.StructuredDataBreadcrumbsTest do
  @moduledoc """
  Regression tests for SEO StructuredData.breadcrumbs/1.

  Bug: breadcrumbs/1 expected maps but callers passed tuples,
  causing BadMapError (500) on Academy case and Blog pages.
  Fix: Accept both tuples {name, url} and maps %{name: ..., url: ...}.
  """
  use ExUnit.Case, async: true

  alias PrismaticWeb.SEO.StructuredData

  describe "breadcrumbs/1" do
    test "accepts tuple items {name, url}" do
      result =
        StructuredData.breadcrumbs([
          {"Home", "/"},
          {"Academy", "/academy"},
          {"Cases", "/academy/cases"}
        ])

      assert result["@context"] == "https://schema.org"
      assert result["@type"] == "BreadcrumbList"
      assert length(result["itemListElement"]) == 3

      [first, second, third] = result["itemListElement"]
      assert first["name"] == "Home"
      assert first["item"] == "/"
      assert first["position"] == 1
      assert second["name"] == "Academy"
      assert second["item"] == "/academy"
      assert second["position"] == 2
      assert third["name"] == "Cases"
      assert third["item"] == "/academy/cases"
      assert third["position"] == 3
    end

    test "accepts map items %{name: ..., url: ...}" do
      result =
        StructuredData.breadcrumbs([
          %{name: "Home", url: "/"},
          %{name: "Blog", url: "/blog"}
        ])

      assert result["@type"] == "BreadcrumbList"
      [first, second] = result["itemListElement"]
      assert first["name"] == "Home"
      assert first["item"] == "/"
      assert second["name"] == "Blog"
      assert second["item"] == "/blog"
    end

    test "handles single tuple item" do
      result = StructuredData.breadcrumbs([{"Home", "/"}])
      assert length(result["itemListElement"]) == 1
      assert hd(result["itemListElement"])["name"] == "Home"
    end

    test "handles empty list" do
      result = StructuredData.breadcrumbs([])
      assert result["itemListElement"] == []
    end

    test "regression: Academy case_live.ex breadcrumb pattern does not crash" do
      # Exact pattern from case_live.ex:237-242
      result =
        StructuredData.breadcrumbs([
          {"Home", "/"},
          {"Academy", "/academy"},
          {"Cases", "/academy/cases"},
          {"Test Case", "/academy/cases/test-case"}
        ])

      assert result["@type"] == "BreadcrumbList"
      assert length(result["itemListElement"]) == 4
    end

    test "regression: Blog show_live.ex breadcrumb pattern does not crash" do
      # Exact pattern from blog/show_live.ex:44-48
      result =
        StructuredData.breadcrumbs([
          {"Home", "/"},
          {"Blog", "/blog"},
          {"Test Article", "/blog/test-article"}
        ])

      assert result["@type"] == "BreadcrumbList"
      assert length(result["itemListElement"]) == 3
    end
  end
end

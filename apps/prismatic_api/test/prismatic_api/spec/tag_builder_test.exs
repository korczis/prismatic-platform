defmodule PrismaticApi.Spec.TagBuilderTest do
  use ExUnit.Case, async: true

  alias OpenApiSpex.Tag
  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.Spec.TagBuilder

  describe "build_tags/1" do
    test "builds tags from endpoint list" do
      endpoints = [
        %EndpointDef{
          module: PrismaticStorage,
          function: :get,
          arity: 2,
          app_name: "storage",
          action_name: "get",
          http_method: :get
        },
        %EndpointDef{
          module: PrismaticPerimeter,
          function: :discover,
          arity: 1,
          app_name: "perimeter",
          action_name: "discover",
          http_method: :post
        },
        %EndpointDef{
          module: PrismaticStorage,
          function: :put,
          arity: 3,
          app_name: "storage",
          action_name: "put",
          http_method: :post
        }
      ]

      tags = TagBuilder.build_tags(endpoints)

      assert length(tags) == 2
      assert Enum.all?(tags, &match?(%Tag{}, &1))

      tag_names = Enum.map(tags, & &1.name)
      assert "Perimeter" in tag_names
      assert "Storage" in tag_names
    end

    test "returns empty list for empty endpoints" do
      assert [] = TagBuilder.build_tags([])
    end

    test "sorts tags alphabetically" do
      endpoints = [
        %EndpointDef{
          module: PrismaticZebra,
          function: :run,
          arity: 0,
          app_name: "zebra",
          action_name: "run",
          http_method: :get
        },
        %EndpointDef{
          module: PrismaticAlpha,
          function: :run,
          arity: 0,
          app_name: "alpha",
          action_name: "run",
          http_method: :get
        }
      ]

      tags = TagBuilder.build_tags(endpoints)
      tag_names = Enum.map(tags, & &1.name)
      assert tag_names == ["Alpha", "Zebra"]
    end
  end

  describe "build_tag/1" do
    test "builds tag with known description for storage" do
      tag = TagBuilder.build_tag("storage")

      assert %Tag{name: "Storage", description: description} = tag
      assert String.contains?(description, "PrismaticStorage")
      assert String.contains?(description, "multi-adapter")
    end

    test "builds tag with known description for perimeter" do
      tag = TagBuilder.build_tag("perimeter")

      assert %Tag{name: "Perimeter", description: description} = tag
      assert String.contains?(description, "EASM")
    end

    test "builds tag with generated description for unknown module" do
      tag = TagBuilder.build_tag("unknown_module")

      assert %Tag{name: "Unknown Module", description: description} = tag
      assert String.contains?(description, "PrismaticUnknownModule")
      assert String.contains?(description, "Auto-discovered")
    end
  end

  describe "humanize_tag_name/1" do
    test "capitalizes single word" do
      assert "Storage" = TagBuilder.humanize_tag_name("storage")
    end

    test "capitalizes multiple words separated by underscores" do
      assert "Visitor Intelligence" = TagBuilder.humanize_tag_name("visitor_intelligence")
    end

    test "handles already capitalized input" do
      assert "Storage" = TagBuilder.humanize_tag_name("Storage")
    end
  end

  describe "tag_name_for_endpoint/1" do
    test "returns humanized app name" do
      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage_core",
        action_name: "get",
        http_method: :get
      }

      assert "Storage Core" = TagBuilder.tag_name_for_endpoint(endpoint)
    end
  end

  describe "extract_app_names/1" do
    test "extracts unique app names" do
      endpoints = [
        %EndpointDef{
          module: PrismaticStorage,
          function: :get,
          arity: 2,
          app_name: "storage",
          action_name: "get",
          http_method: :get
        },
        %EndpointDef{
          module: PrismaticStorage,
          function: :put,
          arity: 3,
          app_name: "storage",
          action_name: "put",
          http_method: :post
        },
        %EndpointDef{
          module: PrismaticLabs,
          function: :run,
          arity: 1,
          app_name: "labs",
          action_name: "run",
          http_method: :post
        }
      ]

      app_names = TagBuilder.extract_app_names(endpoints)
      assert Enum.sort(app_names) == ["labs", "storage"]
    end
  end

  describe "get_tag_description/1" do
    test "returns curated description for known modules" do
      description = TagBuilder.get_tag_description("storage")
      assert String.contains?(description, "PrismaticStorage")
    end

    test "returns curated description for labs" do
      description = TagBuilder.get_tag_description("labs")
      assert String.contains?(description, "sandboxed")
    end

    test "returns curated description for perimeter" do
      description = TagBuilder.get_tag_description("perimeter")
      assert String.contains?(description, "EASM")
    end

    test "returns generated description for unknown modules" do
      description = TagBuilder.get_tag_description("my_custom_module")
      assert String.contains?(description, "PrismaticMyCustomModule")
    end
  end
end

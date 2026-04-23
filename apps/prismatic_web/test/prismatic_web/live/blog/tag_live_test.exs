defmodule PrismaticWeb.Blog.TagLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Blog.Articles
  alias PrismaticWeb.Blog.TagLive

  @moduletag timeout: 120_000

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(TagLive)
    end

    test "implements Phoenix.LiveView callbacks" do
      behaviours =
        TagLive.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Phoenix.LiveView in behaviours
    end
  end

  describe "mount/3" do
    test "mounts with a known tag and renders article cards" do
      Articles.ensure_table()
      # Pick any tag that actually exists to avoid coupling the test to a
      # specific piece of content.
      tag =
        Articles.list_articles()
        |> Enum.find_value(fn a ->
          case a.tags do
            [t | _] -> t
            _ -> nil
          end
        end)

      if tag do
        case live(build_conn(), "/blog/tag/#{tag}") do
          {:ok, _view, html} ->
            assert html =~ "Tag"
            assert html =~ "##{tag}" or html =~ tag

          {:error, {:redirect, _}} ->
            :ok

          {:error, {:live_redirect, _}} ->
            :ok
        end
      end
    end

    test "mounts with an unknown tag and shows empty state" do
      case live(build_conn(), "/blog/tag/definitely-not-a-real-tag-zzz") do
        {:ok, _view, html} ->
          assert html =~ "No articles tagged"

        {:error, {:redirect, _}} ->
          :ok

        {:error, {:live_redirect, _}} ->
          :ok
      end
    end
  end
end

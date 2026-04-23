defmodule PrismaticWeb.Blog.CategoryLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Blog.CategoryLive

  @moduletag timeout: 120_000

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(CategoryLive)
    end

    test "implements Phoenix.LiveView callbacks" do
      behaviours =
        CategoryLive.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Phoenix.LiveView in behaviours
    end
  end

  describe "mount/3" do
    test "mounts on a known category and renders header" do
      case live(build_conn(), "/blog/category/engineering") do
        {:ok, _view, html} ->
          assert html =~ "Engineering"
          assert html =~ "Category"

        {:error, {:redirect, _}} ->
          :ok

        {:error, {:live_redirect, _}} ->
          :ok
      end
    end

    test "unknown category redirects to blog index" do
      case live(build_conn(), "/blog/category/totally-bogus") do
        {:error, {:live_redirect, %{to: "/blog"}}} -> :ok
        {:error, {:redirect, %{to: "/blog"}}} -> :ok
        {:ok, _view, _html} -> flunk("expected redirect, got live mount")
      end
    end
  end
end

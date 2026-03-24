defmodule PrismaticWeb.LocaleHookTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.LocaleHook

  describe "on_mount/4" do
    test "sets locale from session" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      session = %{"locale" => "cs"}

      {:cont, socket} = LocaleHook.on_mount(:default, %{}, session, socket)

      assert socket.assigns.locale == "cs"
      assert Gettext.get_locale(PrismaticWeb.Gettext) == "cs"
    end

    test "defaults to en when session has no locale" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      session = %{}

      {:cont, socket} = LocaleHook.on_mount(:default, %{}, session, socket)

      assert socket.assigns.locale == "en"
      assert Gettext.get_locale(PrismaticWeb.Gettext) == "en"
    end

    test "defaults to en for invalid session locale" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      session = %{"locale" => "xx"}

      {:cont, socket} = LocaleHook.on_mount(:default, %{}, session, socket)

      assert socket.assigns.locale == "en"
    end
  end
end

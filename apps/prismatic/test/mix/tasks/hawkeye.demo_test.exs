defmodule Mix.Tasks.Hawkeye.DemoTest do
  @moduledoc """
  Regression tests for the demo task's admin role assignment (#2070).

  `PrismaticWeb.Accounts` keeps roles predefined: `assign_role/2` takes a role
  name and returns `:ok` or `{:error, reason}`, and `create_role/1` always
  returns `{:error, :roles_are_predefined}`. The task used to pass a role map
  to `assign_role/2` and match `{:ok, _}`, so it could never assign the role,
  and the compiler's type check reported the impossible `{:ok, role} =` match,
  which `mix compile.strict` fails on.

  The accounts module is injected, so no repository or web app is needed. The
  task's `run/1` entry point is not exercised here: it starts the web
  repository and writes a demo user.
  """

  # Mix.shell/1 is global, so these tests do not run concurrently.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Hawkeye.Demo

  # Mirrors the contract of PrismaticWeb.Accounts: a role is named by a binary,
  # and creating one is refused.
  defmodule AccountsStub do
    @moduledoc false

    def assign_role(user, role) when is_binary(role) do
      send(self(), {:assign_role, user, role})
      Process.get(:assign_role_result, :ok)
    end

    def get_role_by_name("admin"), do: %{name: "admin", permissions: [:admin]}
    def get_role_by_name(_name), do: nil

    def create_role(_attrs), do: {:error, :roles_are_predefined}
  end

  setup do
    previous = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous) end)
    :ok
  end

  describe "assign_admin_role/2" do
    test "assigns the predefined admin role by name" do
      user = %{id: 1, email: "demo@hawkeye.app"}

      assert :ok = Demo.assign_admin_role(user, AccountsStub)

      assert_received {:assign_role, ^user, "admin"}
      assert_received {:mix_shell, :info, ["   👑 Admin role assigned"]}
    end

    test "reports a refused assignment instead of claiming the role is assigned" do
      Process.put(:assign_role_result, {:error, :invalid_role})

      assert {:error, :invalid_role} =
               Demo.assign_admin_role(%{id: 2}, AccountsStub)

      assert_received {:mix_shell, :error, [message]}
      assert message =~ "Admin role not assigned: :invalid_role"
      refute_received {:mix_shell, :info, _}
    end
  end
end

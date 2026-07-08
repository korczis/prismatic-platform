defmodule PrismaticDd.RETest do
  @moduledoc """
  Tests for the `PrismaticDd.RE` context facade.

  No DB: exercises the configurable `repo/0` resolution and verifies the public
  CRUD surface is exported at the expected arity (the persistence delegation
  itself is covered by repo-backed integration tests).
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE

  setup_all do
    Code.ensure_loaded!(PrismaticDd.RE)
    :ok
  end

  describe "repo/0" do
    test "defaults to Prismatic.Repo" do
      assert RE.repo() == Prismatic.Repo
    end

    test "honors the :prismatic_dd, :repo override" do
      original = Application.get_env(:prismatic_dd, :repo)

      try do
        Application.put_env(:prismatic_dd, :repo, __MODULE__.FakeRepo)
        assert RE.repo() == __MODULE__.FakeRepo
      after
        if original do
          Application.put_env(:prismatic_dd, :repo, original)
        else
          Application.delete_env(:prismatic_dd, :repo)
        end
      end
    end
  end

  describe "public CRUD surface" do
    test "exposes Project CRUD at expected arity" do
      assert function_exported?(RE, :list_projects, 1)
      assert function_exported?(RE, :get_project, 1)
      assert function_exported?(RE, :create_project, 1)
      assert function_exported?(RE, :update_project, 2)
      assert function_exported?(RE, :delete_project, 1)
    end

    test "exposes BP assumption CRUD at expected arity" do
      assert function_exported?(RE, :list_assumptions, 2)
      assert function_exported?(RE, :get_assumption, 1)
      assert function_exported?(RE, :create_assumption, 1)
      assert function_exported?(RE, :update_assumption, 2)
      assert function_exported?(RE, :delete_assumption, 1)
    end

    test "exposes market observation CRUD at expected arity" do
      assert function_exported?(RE, :list_market_observations, 1)
      assert function_exported?(RE, :get_market_observation, 1)
      assert function_exported?(RE, :create_market_observation, 1)
      assert function_exported?(RE, :update_market_observation, 2)
      assert function_exported?(RE, :delete_market_observation, 1)
    end
  end

  defmodule FakeRepo do
    @moduledoc false
  end
end

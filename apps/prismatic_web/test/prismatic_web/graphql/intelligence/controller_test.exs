defmodule PrismaticWeb.GraphQL.Intelligence.ControllerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.GraphQL.Intelligence.Controller

  test "module is loaded" do
    assert Code.ensure_loaded?(Controller)
  end

  test "module defines execute/2 function" do
    assert function_exported?(Controller, :execute, 2)
  end

  test "module defines schema/2 function" do
    assert function_exported?(Controller, :schema, 2)
  end

  test "module defines playground/2 function" do
    assert function_exported?(Controller, :playground, 2)
  end

  test "module defines subscriptions/2 function" do
    assert function_exported?(Controller, :subscriptions, 2)
  end
end

defmodule SparklineWeb.ErrorJSONTest do
  use SparklineWeb.ConnCase, async: true

  test "renders 404" do
    assert SparklineWeb.ErrorJSON.render("404.json", %{}) ==
             %{error: %{code: "not_found", message: "Resource not found"}}
  end

  test "renders 500" do
    assert SparklineWeb.ErrorJSON.render("500.json", %{}) ==
             %{error: %{code: "internal_server_error", message: "Internal server error"}}
  end
end

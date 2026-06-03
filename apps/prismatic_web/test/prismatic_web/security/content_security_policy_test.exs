defmodule PrismaticWeb.Security.ContentSecurityPolicyTest do
  use ExUnit.Case, async: true

  test "content_security_policy module exists" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.ContentSecurityPolicy)
  end
end

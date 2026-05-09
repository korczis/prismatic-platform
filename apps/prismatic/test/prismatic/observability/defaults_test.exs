defmodule Prismatic.Observability.DefaultsTest do
  @moduledoc """
  Smoke tests for Prismatic.Observability.Defaults thin delegate.

  After the logger substrate consolidation in B3 (this session), Defaults
  is a thin pass-through over Prismatic.Logger. These tests verify the
  module loads and exposes the canonical `metadata_keys/0` contract.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Observability.Defaults

  test "module loads successfully" do
    assert Code.ensure_loaded?(Defaults)
  end

  test "metadata_keys/0 returns a list of atoms" do
    keys = Defaults.metadata_keys()
    assert is_list(keys)
    assert Enum.all?(keys, &is_atom/1)
  end

  test "metadata_keys/0 contains canonical request-tracing keys" do
    keys = Defaults.metadata_keys()
    # These are the keys the platform-wide config/config.exs pins for
    # :logger, :console + :default_formatter — drift would silently
    # break log aggregator filtering.
    assert :request_id in keys
    assert :trace_id in keys
  end
end

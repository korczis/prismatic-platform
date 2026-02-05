defmodule PrismaticPerimeterWeb.AttackSurface.ChangeDetectorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.AttackSurface.ChangeDetector.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.AttackSurface.ChangeDetector

  # Generator helpers for surface maps
  defp surface_generator do
    StreamData.one_of([
      StreamData.constant(nil),
      StreamData.constant(%{}),
      StreamData.fixed_map(%{
        assets: StreamData.fixed_map(%{
          domains: StreamData.list_of(StreamData.string(:alphanumeric, min_length: 1)),
          subdomains: StreamData.list_of(StreamData.string(:alphanumeric, min_length: 1)),
          ips: StreamData.list_of(StreamData.string(:alphanumeric, min_length: 1))
        })
      })
    ])
  end

  defp change_generator do
    StreamData.fixed_map(%{
      type: StreamData.member_of([:new_domain, :removed_domain, :new_ip, :new_service]),
      severity: StreamData.member_of([:minimal, :low, :medium, :high, :critical]),
      asset: StreamData.string(:alphanumeric, min_length: 1),
      details: StreamData.constant(%{}),
      detected_at: StreamData.constant(DateTime.utc_now())
    })
  end

  @tag :property
  property "detect/2 returns list for valid map inputs" do
    check all old_surface <- surface_generator(),
              new_surface <- surface_generator() do
      result = ChangeDetector.detect(old_surface, new_surface)
      assert is_list(result)
    end
  end

  @tag :property
  property "detect/2 returns empty list for nil inputs" do
    check all surface <- surface_generator() do
      assert ChangeDetector.detect(nil, surface) == []
      assert ChangeDetector.detect(surface, nil) == []
    end
  end

  @tag :property
  property "summarize/1 returns valid summary structure" do
    check all changes <- StreamData.list_of(change_generator()) do
      result = ChangeDetector.summarize(changes)

      assert is_map(result)
      assert Map.has_key?(result, :total)
      assert Map.has_key?(result, :by_severity)
      assert Map.has_key?(result, :by_type)
      assert Map.has_key?(result, :critical_count)
      assert Map.has_key?(result, :high_count)
      assert result.total == length(changes)
    end
  end
end

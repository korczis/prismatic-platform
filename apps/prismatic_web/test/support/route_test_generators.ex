defmodule PrismaticWeb.RouteTestGenerators do
  @moduledoc """
  StreamData generators for property-based route testing.

  This module provides comprehensive generators for testing all 636 routes
  in the Prismatic Platform with property-based testing support.

  ## Features

  - **ID Generators**: Generate valid IDs (integers, UUIDs, slugs)
  - **Email Generators**: Generate valid email addresses
  - **Path Generators**: Generate valid path segments and parameters
  - **Request Generators**: Generate complete request payloads
  - **Auth Generators**: Generate authentication credentials
  - **Route Generators**: Generate route specifications

  ## Usage

  ### Basic Property Testing

      use ExUnitProperties
      import PrismaticWeb.RouteTestGenerators

      property "all IDs are valid" do
        check all id <- id_generator() do
          assert valid_id?(id)
        end
      end

  ### Route-Specific Testing

      property "all email routes handle valid emails" do
        check all email <- email_generator() do
          conn = get(conn, "/osint/email/\#{email}")
          assert conn.status in [200, 400, 404]
        end
      end

  ## Generator Composition

      property "complex route testing" do
        check all id <- id_generator(),
                  email <- email_generator(),
                  action <- action_generator() do
          # Test with generated data
        end
      end
  """

  use ExUnitProperties

  alias PrismaticWeb.RouteTestTypes
  alias PrismaticWeb.RouteTestTypes.RouteSpec

  # ============================================
  # ID GENERATORS
  # ============================================

  @typedoc """
  Generated ID type (integer, UUID string, or slug string).
  """
  @type generated_id :: pos_integer() | String.t()

  @doc """
  Generates valid ID values for route testing.

  Produces: positive integers, UUIDs, or slug-style IDs.

  ## Examples

      check all id <- id_generator() do
        assert is_integer(id) or is_binary(id)
      end
  """
  @spec id_generator() :: StreamData.t(generated_id())
  def id_generator do
    StreamData.one_of([
      positive_integer_generator(),
      uuid_generator(),
      slug_id_generator()
    ])
  end

  @doc """
  Generates positive integer IDs.

  ## Examples

      check all id <- positive_integer_generator() do
        assert id > 0
      end
  """
  @spec positive_integer_generator() :: StreamData.t(pos_integer())
  def positive_integer_generator do
    StreamData.filter(StreamData.positive_integer(), &(&1 > 0 and &1 < 1_000_000_000))
  end

  @doc """
  Generates valid UUID v4 strings.

  ## Examples

      check all uuid <- uuid_generator() do
        assert String.match?(uuid, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i)
      end
  """
  @spec uuid_generator() :: StreamData.t(String.t())
  def uuid_generator do
    nil
    |> StreamData.constant()
    |> StreamData.map(fn _ -> UUID.uuid4() end)
  end

  @doc """
  Generates slug-style ID strings.

  Format: `word-word-number` (e.g., "test-item-123")

  ## Examples

      check all slug <- slug_id_generator() do
        assert String.match?(slug, ~r/^[a-z]+-[a-z]+-\d+$/)
      end
  """
  @spec slug_id_generator() :: StreamData.t(String.t())
  def slug_id_generator do
    words = ~w[test item sample data record entry document report analysis result]

    {
      StreamData.member_of(words),
      StreamData.member_of(words),
      StreamData.integer(1..9999)
    }
    |> StreamData.tuple()
    |> StreamData.map(fn {w1, w2, num} -> "#{w1}-#{w2}-#{num}" end)
  end

  # ============================================
  # EMAIL GENERATORS
  # ============================================

  @doc """
  Generates valid email addresses for testing.

  ## Examples

      check all email <- email_generator() do
        assert String.contains?(email, "@")
        assert String.contains?(email, ".")
      end
  """
  @spec email_generator() :: StreamData.t(String.t())
  def email_generator do
    {
      local_part_generator(),
      domain_generator()
    }
    |> StreamData.tuple()
    |> StreamData.map(fn {local, domain} -> "#{local}@#{domain}" end)
  end

  @doc """
  Generates the local part of an email address.

  ## Examples

      check all local <- local_part_generator() do
        assert String.length(local) >= 1
        assert String.match?(local, ~r/^[a-z0-9._+-]+$/)
      end
  """
  @spec local_part_generator() :: StreamData.t(String.t())
  def local_part_generator do
    :alphanumeric
    |> StreamData.string(min_length: 3, max_length: 20)
    |> StreamData.map(&String.downcase/1)
    |> StreamData.filter(&(String.length(&1) >= 1))
  end

  @doc """
  Generates email domain names.

  ## Examples

      check all domain <- domain_generator() do
        assert String.contains?(domain, ".")
      end
  """
  @spec domain_generator() :: StreamData.t(String.t())
  def domain_generator do
    StreamData.member_of([
      "example.com",
      "test.org",
      "demo.net",
      "sample.io",
      "mock.dev",
      "prismatic.test"
    ])
  end

  @doc """
  Generates invalid email addresses for negative testing.

  ## Examples

      check all invalid <- invalid_email_generator() do
        refute valid_email?(invalid)
      end
  """
  @spec invalid_email_generator() :: StreamData.t(String.t())
  def invalid_email_generator do
    StreamData.one_of([
      StreamData.constant("not-an-email"),
      StreamData.constant("@nodomain"),
      StreamData.constant("noat.example.com"),
      StreamData.constant("spaces in@email.com"),
      StreamData.constant("double@@at.com"),
      StreamData.string(:alphanumeric, min_length: 5, max_length: 20)
    ])
  end

  # ============================================
  # SLUG GENERATORS
  # ============================================

  @doc """
  Generates valid URL slugs.

  Format: lowercase alphanumeric with hyphens (e.g., "my-test-slug")

  ## Examples

      check all slug <- slug_generator() do
        assert String.match?(slug, ~r/^[a-z0-9-]+$/)
      end
  """
  @spec slug_generator() :: StreamData.t(String.t())
  def slug_generator do
    words = ~w[test sample demo example trial preview staging development production]

    words
    |> StreamData.member_of()
    |> StreamData.list_of(min_length: 1, max_length: 4)
    |> StreamData.map(&Enum.join(&1, "-"))
  end

  @doc """
  Generates invalid slugs for negative testing.

  ## Examples

      check all invalid <- invalid_slug_generator() do
        refute valid_slug?(invalid)
      end
  """
  @spec invalid_slug_generator() :: StreamData.t(String.t())
  def invalid_slug_generator do
    StreamData.one_of([
      StreamData.constant("UPPERCASE"),
      StreamData.constant("has spaces"),
      StreamData.constant("special!chars@here"),
      StreamData.constant("../path-traversal"),
      StreamData.constant("")
    ])
  end

  # ============================================
  # PATH SEGMENT GENERATORS
  # ============================================

  @doc """
  Generates valid path segments.

  ## Examples

      check all segment <- path_segment_generator() do
        refute String.contains?(segment, "/")
      end
  """
  @spec path_segment_generator() :: StreamData.t(String.t())
  def path_segment_generator do
    StreamData.one_of([
      slug_generator(),
      StreamData.map(id_generator(), &to_string/1)
    ])
  end

  @doc """
  Generates a complete URL path with segments.

  ## Parameters

  - `segment_count` - Number of path segments (default: 1-4)

  ## Examples

      check all path <- path_generator(3) do
        assert String.starts_with?(path, "/")
      end
  """
  @spec path_generator(pos_integer()) :: StreamData.t(String.t())
  def path_generator(segment_count \\ 3) do
    path_segment_generator()
    |> StreamData.list_of(length: segment_count)
    |> StreamData.map(fn segments -> "/" <> Enum.join(segments, "/") end)
  end

  @doc """
  Generates query parameters as a map.

  ## Examples

      check all params <- query_params_generator() do
        assert is_map(params)
      end
  """
  @spec query_params_generator() :: StreamData.t(map())
  def query_params_generator do
    :alphanumeric
    |> StreamData.atom()
    |> StreamData.map_of(
      StreamData.one_of([
        StreamData.string(:printable, max_length: 50),
        StreamData.integer(),
        StreamData.map(StreamData.boolean(), &to_string/1)
      ]),
      min_length: 0,
      max_length: 5
    )
    |> StreamData.map(fn map ->
      Map.new(map, fn {k, v} -> {to_string(k), v} end)
    end)
  end

  # ============================================
  # HTTP REQUEST GENERATORS
  # ============================================

  @doc """
  Generates HTTP method atoms.

  ## Examples

      check all method <- http_method_generator() do
        assert method in [:get, :post, :put, :patch, :delete]
      end
  """
  @spec http_method_generator() :: StreamData.t(atom())
  def http_method_generator do
    StreamData.member_of([:get, :post, :put, :patch, :delete])
  end

  @doc """
  Generates HTTP headers as a list of tuples.

  ## Examples

      check all headers <- http_headers_generator() do
        assert is_list(headers)
        Enum.each(headers, fn {k, v} ->
          assert is_binary(k)
          assert is_binary(v)
        end)
      end
  """
  @spec http_headers_generator() :: StreamData.t([{String.t(), String.t()}])
  def http_headers_generator do
    common_headers = [
      {"content-type", "application/json"},
      {"accept", "application/json"},
      {"user-agent", "PrismaticTest/1.0"},
      {"x-request-id", UUID.uuid4()},
      {"cache-control", "no-cache"}
    ]

    StreamData.list_of(
      StreamData.member_of(common_headers),
      min_length: 0,
      max_length: 3
    )
  end

  @doc """
  Generates JSON request bodies.

  ## Examples

      check all body <- json_body_generator() do
        assert is_map(body)
        assert {:ok, _} = Jason.encode(body)
      end
  """
  @spec json_body_generator() :: StreamData.t(map())
  def json_body_generator do
    StreamData.map_of(
      StreamData.string(:alphanumeric, min_length: 1, max_length: 20),
      json_value_generator(),
      min_length: 0,
      max_length: 10
    )
  end

  @doc """
  Generates JSON-compatible values.

  ## Examples

      check all value <- json_value_generator() do
        assert {:ok, _} = Jason.encode(value)
      end
  """
  @spec json_value_generator() :: StreamData.t(any())
  def json_value_generator do
    StreamData.one_of([
      StreamData.string(:printable, max_length: 100),
      StreamData.integer(),
      StreamData.float(),
      StreamData.boolean(),
      StreamData.constant(nil),
      StreamData.list_of(StreamData.string(:printable, max_length: 20), max_length: 5)
    ])
  end

  # ============================================
  # AUTHENTICATION GENERATORS
  # ============================================

  @doc """
  Generates Bearer token strings.

  ## Examples

      check all token <- bearer_token_generator() do
        assert String.length(token) >= 20
      end
  """
  @spec bearer_token_generator() :: StreamData.t(String.t())
  def bearer_token_generator do
    nil
    |> StreamData.constant()
    |> StreamData.map(fn _ ->
      32
      |> :crypto.strong_rand_bytes()
      |> Base.url_encode64(padding: false)
    end)
  end

  @doc """
  Generates API key strings.

  ## Examples

      check all key <- api_key_generator() do
        assert String.starts_with?(key, "pk_") or String.starts_with?(key, "sk_")
      end
  """
  @spec api_key_generator() :: StreamData.t(String.t())
  def api_key_generator do
    {
      StreamData.member_of(["pk_", "sk_"]),
      StreamData.constant(nil)
    }
    |> StreamData.tuple()
    |> StreamData.map(fn {prefix, _} ->
      random = 24 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
      "#{prefix}#{random}"
    end)
  end

  @doc """
  Generates MCP API key strings.

  ## Examples

      check all key <- mcp_api_key_generator() do
        assert String.starts_with?(key, "mcp_")
      end
  """
  @spec mcp_api_key_generator() :: StreamData.t(String.t())
  def mcp_api_key_generator do
    nil
    |> StreamData.constant()
    |> StreamData.map(fn _ ->
      random = 32 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
      "mcp_#{random}"
    end)
  end

  @doc """
  Generates CER API key strings.

  ## Examples

      check all key <- cer_api_key_generator() do
        assert String.starts_with?(key, "cer_")
      end
  """
  @spec cer_api_key_generator() :: StreamData.t(String.t())
  def cer_api_key_generator do
    nil
    |> StreamData.constant()
    |> StreamData.map(fn _ ->
      random = 32 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
      "cer_#{random}"
    end)
  end

  @doc """
  Generates webhook signature strings.

  ## Examples

      check all sig <- webhook_signature_generator() do
        assert String.length(sig) == 64  # SHA256 hex
      end
  """
  @spec webhook_signature_generator() :: StreamData.t(String.t())
  def webhook_signature_generator do
    nil
    |> StreamData.constant()
    |> StreamData.map(fn _ ->
      32
      |> :crypto.strong_rand_bytes()
      |> Base.encode16(case: :lower)
    end)
  end

  # ============================================
  # USER DATA GENERATORS
  # ============================================

  @doc """
  Generates user data maps for testing.

  ## Examples

      check all user <- user_generator() do
        assert Map.has_key?(user, :id)
        assert Map.has_key?(user, :email)
      end
  """
  @spec user_generator() :: StreamData.t(map())
  def user_generator do
    StreamData.fixed_map(%{
      id: positive_integer_generator(),
      email: email_generator(),
      role: role_generator(),
      confirmed_at: datetime_generator(),
      inserted_at: datetime_generator(),
      updated_at: datetime_generator()
    })
  end

  @doc """
  Generates admin user data maps.

  ## Examples

      check all admin <- admin_generator() do
        assert admin.role == :admin
      end
  """
  @spec admin_generator() :: StreamData.t(map())
  def admin_generator do
    StreamData.map(user_generator(), &Map.put(&1, :role, :admin))
  end

  @doc """
  Generates user role atoms.

  ## Examples

      check all role <- role_generator() do
        assert role in [:user, :admin, :moderator, :viewer]
      end
  """
  @spec role_generator() :: StreamData.t(atom())
  def role_generator do
    StreamData.member_of([:user, :admin, :moderator, :viewer])
  end

  @doc """
  Generates DateTime values.

  ## Examples

      check all dt <- datetime_generator() do
        assert %DateTime{} = dt
      end
  """
  @spec datetime_generator() :: StreamData.t(DateTime.t())
  def datetime_generator do
    nil
    |> StreamData.constant()
    |> StreamData.map(fn _ -> DateTime.utc_now() end)
  end

  # ============================================
  # ROUTE SPECIFICATION GENERATORS
  # ============================================

  @doc """
  Generates RouteSpec structs for property testing.

  ## Examples

      check all spec <- route_spec_generator() do
        assert %RouteSpec{} = spec
        assert :ok = RouteTestTypes.validate_route_spec(spec)
      end
  """
  @spec route_spec_generator() :: StreamData.t(RouteSpec.t())
  def route_spec_generator do
    %{
      method: http_method_generator(),
      path: path_generator(),
      action: action_generator(),
      auth_level: auth_level_generator(),
      test_category: test_category_generator()
    }
    |> StreamData.fixed_map()
    |> StreamData.map(fn attrs ->
      struct(RouteSpec, attrs)
    end)
  end

  @doc """
  Generates controller action atoms.

  ## Examples

      check all action <- action_generator() do
        assert is_atom(action)
      end
  """
  @spec action_generator() :: StreamData.t(atom())
  def action_generator do
    StreamData.member_of([
      :index,
      :show,
      :new,
      :create,
      :edit,
      :update,
      :delete,
      :health,
      :status,
      :search,
      :export
    ])
  end

  @doc """
  Generates authentication level atoms.

  ## Examples

      check all level <- auth_level_generator() do
        assert level in [:public, :authenticated, :admin, :api_key, :mcp, :cer, :webhook]
      end
  """
  @spec auth_level_generator() :: StreamData.t(atom())
  def auth_level_generator do
    StreamData.member_of([:public, :authenticated, :admin, :api_key, :mcp, :cer, :webhook])
  end

  @doc """
  Generates test category atoms.

  ## Examples

      check all cat <- test_category_generator() do
        assert cat in [:public_browser, :authenticated_browser, :admin_browser, :public_api, :authenticated_api, :protected_api, :mcp_api, :cer_api, :webhook, :sse]
      end
  """
  @spec test_category_generator() :: StreamData.t(atom())
  def test_category_generator do
    StreamData.member_of([
      :public_browser,
      :authenticated_browser,
      :admin_browser,
      :public_api,
      :authenticated_api,
      :protected_api,
      :mcp_api,
      :cer_api,
      :webhook,
      :sse
    ])
  end

  # ============================================
  # DOMAIN-SPECIFIC GENERATORS
  # ============================================

  @doc """
  Generates OSINT target identifiers.

  ## Examples

      check all target <- osint_target_generator() do
        assert is_binary(target)
      end
  """
  @spec osint_target_generator() :: StreamData.t(String.t())
  def osint_target_generator do
    StreamData.one_of([
      email_generator(),
      domain_generator(),
      ip_address_generator(),
      company_name_generator()
    ])
  end

  @doc """
  Generates IP address strings.

  ## Examples

      check all ip <- ip_address_generator() do
        assert String.match?(ip, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/)
      end
  """
  @spec ip_address_generator() :: StreamData.t(String.t())
  def ip_address_generator do
    {
      StreamData.integer(1..255),
      StreamData.integer(0..255),
      StreamData.integer(0..255),
      StreamData.integer(1..254)
    }
    |> StreamData.tuple()
    |> StreamData.map(fn {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}" end)
  end

  @doc """
  Generates company name strings.

  ## Examples

      check all name <- company_name_generator() do
        assert is_binary(name)
        assert String.length(name) > 0
      end
  """
  @spec company_name_generator() :: StreamData.t(String.t())
  def company_name_generator do
    prefixes = ~w[Global Tech Cyber Data Cloud Smart Digital]
    suffixes = ~w[Solutions Systems Corp Inc Ltd GmbH]

    {
      StreamData.member_of(prefixes),
      StreamData.member_of(suffixes)
    }
    |> StreamData.tuple()
    |> StreamData.map(fn {prefix, suffix} -> "#{prefix} #{suffix}" end)
  end

  @doc """
  Generates Czech IO (company identification number).

  ## Examples

      check all ico <- ico_generator() do
        assert String.match?(ico, ~r/^\d{8}$/)
      end
  """
  @spec ico_generator() :: StreamData.t(String.t())
  def ico_generator do
    10_000_000..99_999_999
    |> StreamData.integer()
    |> StreamData.map(&to_string/1)
  end

  @doc """
  Generates investigation type atoms.

  ## Examples

      check all type <- investigation_type_generator() do
        assert type in [:legal, :comprehensive, :profile, :email, :domain, :company]
      end
  """
  @spec investigation_type_generator() :: StreamData.t(atom())
  def investigation_type_generator do
    StreamData.member_of([:legal, :comprehensive, :profile, :email, :domain, :company])
  end

  @doc """
  Generates investigation request maps.

  ## Examples

      check all request <- investigation_request_generator() do
        assert Map.has_key?(request, "target")
        assert Map.has_key?(request, "type")
      end
  """
  @spec investigation_request_generator() :: StreamData.t(map())
  def investigation_request_generator do
    StreamData.fixed_map(%{
      "target" => osint_target_generator(),
      "type" => StreamData.map(investigation_type_generator(), &to_string/1),
      "options" =>
        StreamData.map_of(
          StreamData.string(:alphanumeric, min_length: 3, max_length: 15),
          StreamData.boolean(),
          max_length: 3
        )
    })
  end

  # ============================================
  # VALIDATION HELPERS
  # ============================================

  @doc """
  Validates an email address format.

  ## Examples

      iex> valid_email?("test@example.com")
      true

      iex> valid_email?("not-an-email")
      false
  """
  @spec valid_email?(String.t()) :: boolean()
  def valid_email?(email) when is_binary(email) do
    String.match?(email, ~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/)
  end

  def valid_email?(_), do: false

  @doc """
  Validates a URL slug format.

  ## Examples

      iex> valid_slug?("my-test-slug")
      true

      iex> valid_slug?("UPPERCASE")
      false
  """
  @spec valid_slug?(String.t()) :: boolean()
  def valid_slug?(slug) when is_binary(slug) do
    String.match?(slug, ~r/^[a-z0-9-]+$/) and String.length(slug) > 0
  end

  def valid_slug?(_), do: false

  @doc """
  Validates an ID value.

  ## Examples

      iex> valid_id?(123)
      true

      iex> valid_id?("abc-123")
      true

      iex> valid_id?(nil)
      false
  """
  @spec valid_id?(any()) :: boolean()
  def valid_id?(id) when is_integer(id) and id > 0, do: true
  def valid_id?(id) when is_binary(id) and byte_size(id) > 0, do: true
  def valid_id?(_), do: false
end

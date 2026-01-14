defmodule SparklineWeb.DevSparklineConsoleControllerVisionTest do
  use SparklineWeb.ConnCase, async: false

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Vision.Limits

  setup %{conn: conn} do
    # Enable dev console for tests
    System.put_env("DEV_CONSOLE_ENABLED", "true")
    original_env = Application.get_env(:sparkline, :environment)
    Application.put_env(:sparkline, :environment, :dev)

    on_exit(fn ->
      System.delete_env("DEV_CONSOLE_ENABLED")
      Application.put_env(:sparkline, :environment, original_env)
    end)

    # Create test user and workspace
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Grant credits
    {:ok, _} = CreditLedgerRepository.add_credit(workspace.id, 100, "Test credits")

    # Setup session
    conn =
      conn
      |> init_test_session(%{})
      |> put_session(:dev_user_id, user.id)
      |> put_session(:dev_workspace_id, workspace.id)

    {:ok, conn: conn, user: user, workspace: workspace}
  end

  describe "vision safety limits enforcement" do
    test "accepts valid small image", %{conn: conn} do
      # Create a small valid PNG (100x100)
      # 1KB size
      image_data = create_test_png(100, 100, 1024)

      upload = %Plug.Upload{
        path: write_temp_file(image_data),
        content_type: "image/png",
        filename: "test.png"
      }

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          "content" => "Test analysis",
          "platform" => "linkedin",
          "image" => upload
        })

      assert html = html_response(conn, 200)
      # Should complete successfully without warnings
      refute html =~ "Image file too large"
      refute html =~ "Image dimensions too large"
      refute html =~ "Vision Rejected"
      assert html =~ "Analysis Results"
    end

    test "rejects image over 10MB size limit", %{conn: conn} do
      # Create an 11MB PNG
      image_data = create_test_png(100, 100, 11 * 1024 * 1024)

      upload = %Plug.Upload{
        path: write_temp_file(image_data),
        content_type: "image/png",
        filename: "large.png"
      }

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          "content" => "Test analysis",
          "platform" => "linkedin",
          "image" => upload
        })

      assert html = html_response(conn, 200)
      # Should show file size error and proceed with text-only
      assert html =~ "Image file too large"
      assert html =~ "Proceeding with text-only analysis"
      assert html =~ "Analysis Results"
    end

    test "handles image needing downscale (2048-4096px range)", %{conn: conn} do
      # Create a 3000x2000 PNG (needs downscaling)
      image_data = create_test_png(3000, 2000, 100_000)

      upload = %Plug.Upload{
        path: write_temp_file(image_data),
        content_type: "image/png",
        filename: "medium.png"
      }

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          "content" => "Test analysis",
          "platform" => "linkedin",
          "image" => upload
        })

      assert html = html_response(conn, 200)
      # Should process successfully (downscaling handled internally)
      refute html =~ "Image dimensions too large"
      assert html =~ "Analysis Results"
    end

    test "rejects image over 4096px dimension limit", %{conn: conn} do
      # Create a 5000x3000 PNG (exceeds max dimension)
      image_data = create_test_png(5000, 3000, 100_000)

      upload = %Plug.Upload{
        path: write_temp_file(image_data),
        content_type: "image/png",
        filename: "huge.png"
      }

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          "content" => "Test analysis",
          "platform" => "linkedin",
          "image" => upload
        })

      assert html = html_response(conn, 200)
      # Should show dimension error and proceed with text-only
      assert html =~ "Image dimensions too large"
      assert html =~ "Maximum dimension is 4096px"
      assert html =~ "Proceeding with text-only analysis"
    end

    test "rejects unsupported image format", %{conn: conn} do
      # Create a fake GIF file
      image_data = "GIF89a" <> :binary.copy(<<0>>, 100)

      upload = %Plug.Upload{
        path: write_temp_file(image_data),
        content_type: "image/gif",
        filename: "test.gif"
      }

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          "content" => "Test analysis",
          "platform" => "linkedin",
          "image" => upload
        })

      assert html = html_response(conn, 200)
      # Should show format error and proceed with text-only
      assert html =~ "Invalid image format"
      assert html =~ "Supported formats"
      assert html =~ "PNG, JPEG, WebP"
      assert html =~ "Proceeding with text-only analysis"
    end

    test "displays vision rejection in UI when limits violated", %{conn: conn} do
      # Create a 5000x5000 PNG that will be rejected
      image_data = create_test_png(5000, 5000, 100_000)

      upload = %Plug.Upload{
        path: write_temp_file(image_data),
        content_type: "image/png",
        filename: "rejected.png"
      }

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          "content" => "Test with rejected image",
          "platform" => "linkedin",
          "image" => upload
        })

      assert html = html_response(conn, 200)
      # Check that rejection info is properly displayed
      assert html =~ "Image dimensions too large (5000x5000)"
      assert html =~ "Maximum dimension is 4096px"
      # Text analysis should still work
      assert html =~ "Analysis Results"
    end

    test "accepts all supported formats", %{conn: conn} do
      # Test each supported format
      formats = [
        {"image/png", create_test_png(100, 100, 1024)},
        {"image/jpeg", create_test_jpeg(100, 100)},
        {"image/webp", create_test_webp(100, 100)}
      ]

      for {content_type, image_data} <- formats do
        upload = %Plug.Upload{
          path: write_temp_file(image_data),
          content_type: content_type,
          filename: "test.#{content_type |> String.split("/") |> List.last()}"
        }

        conn =
          post(conn, ~p"/dev/sparkline_console/analyze", %{
            "content" => "Test #{content_type}",
            "platform" => "linkedin",
            "image" => upload
          })

        assert html = html_response(conn, 200)
        # Should process successfully
        assert html =~ "Analysis Results"
        refute html =~ "Invalid image format"
      end
    end
  end

  describe "UI hint text" do
    test "shows correct 10MB limit in upload field", %{conn: conn} do
      conn = get(conn, ~p"/dev/sparkline_console")
      assert html = html_response(conn, 200)

      # Check that UI shows 10MB (not 12MB)
      assert html =~ "max 10MB"
      assert html =~ "max 4096px"
      refute html =~ "max 12MB"
    end
  end

  # Helper functions

  defp create_test_png(width, height, target_size_bytes) do
    # Create a minimal valid PNG with specified dimensions
    ihdr = <<
      width::32,
      height::32,
      # bit depth
      8::8,
      # color type (RGB)
      2::8,
      # compression
      0::8,
      # filter
      0::8,
      # interlace
      0::8
    >>

    # PNG structure
    png_header = <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>
    ihdr_chunk = create_png_chunk("IHDR", ihdr)

    # Calculate padding needed to reach target size
    # +12 for IEND
    current_size = byte_size(png_header) + byte_size(ihdr_chunk) + 12
    padding_size = max(0, target_size_bytes - current_size)
    idat_data = :binary.copy(<<0>>, padding_size)
    idat_chunk = create_png_chunk("IDAT", idat_data)

    iend_chunk = create_png_chunk("IEND", <<>>)

    png_header <> ihdr_chunk <> idat_chunk <> iend_chunk
  end

  defp create_png_chunk(type, data) do
    length = byte_size(data)
    crc = :erlang.crc32(type <> data)
    <<length::32, type::binary, data::binary, crc::32>>
  end

  defp create_test_jpeg(width, height) do
    # Create a minimal valid JPEG with specified dimensions
    <<
      # SOI
      0xFF,
      0xD8,
      # SOF0
      0xFF,
      0xC0,
      # Length
      0x00,
      0x11,
      # Precision
      0x08,
      # Height
      height::16,
      # Width
      width::16,
      # Components
      0x03,
      # Component 1
      0x01,
      0x22,
      0x00,
      # Component 2
      0x02,
      0x11,
      0x01,
      # Component 3
      0x03,
      0x11,
      0x01,
      # EOI
      0xFF,
      0xD9
    >>
  end

  defp create_test_webp(width, height) do
    # Create a minimal valid WebP with specified dimensions
    vp8_data = <<
      # Frame tag
      0x00,
      0x00,
      0x00,
      # Width - 1
      width - 1::14-little,
      0::2,
      # Height - 1
      height - 1::14-little,
      0::2
    >>

    chunk_size = byte_size(vp8_data)
    # "WEBP" + VP8 header + data
    file_size = 4 + 8 + chunk_size

    <<
      "RIFF",
      file_size::32-little,
      "WEBP",
      "VP8 ",
      chunk_size::32-little,
      vp8_data::binary
    >>
  end

  defp write_temp_file(data) do
    path = Path.join(System.tmp_dir!(), "test_image_#{:rand.uniform(1_000_000)}")
    File.write!(path, data)
    path
  end
end

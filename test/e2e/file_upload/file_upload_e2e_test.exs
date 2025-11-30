defmodule PrismaticWeb.E2E.FileUploadTest do
  @moduledoc """
  Comprehensive E2E tests for File Upload functionality.

  Tests cover:
  - Drag and drop upload
  - File input upload
  - Multiple file upload
  - File type validation
  - Size limits
  - Progress indicators
  - Upload cancellation
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :upload

  describe "File Upload - Interface" do
    @tag :authenticated
    test "upload area visible", %{session: session} do
      session
      |> visit("/import")
      |> assert_has(css(".upload-dropzone"))
      |> assert_has(css(".file-input"))
    end

    @tag :authenticated
    test "drag and drop hint visible", %{session: session} do
      session
      |> visit("/import")
      |> assert_has(css(".dropzone-hint", text: "Drag and drop"))
    end

    @tag :authenticated
    test "click opens file dialog", %{session: session} do
      session
      |> visit("/import")
      |> click(css(".upload-dropzone"))
      # File dialog opens (browser behavior)
    end

    @tag :authenticated
    test "accepted file types displayed", %{session: session} do
      session
      |> visit("/import")
      |> assert_has(css(".accepted-types"))
    end
  end

  describe "File Upload - Validation" do
    @tag :authenticated
    test "invalid file type rejected", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        dt.items.add(new File(['test'], 'test.exe', {type: 'application/x-msdownload'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> assert_has(css(".file-error", text: "File type not allowed"))
    end

    @tag :authenticated
    test "file size limit enforced", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        const largeContent = new Array(1024 * 1024 * 51).join('x'); // 51MB
        dt.items.add(new File([largeContent], 'large.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> assert_has(css(".file-error", text: "File too large"))
    end

    @tag :authenticated
    test "max files limit enforced", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        for(let i = 0; i < 15; i++) {
          dt.items.add(new File(['test'], `file${i}.csv`, {type: 'text/csv'}));
        }
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> assert_has(css(".file-error", text: "Maximum 10 files"))
    end
  end

  describe "File Upload - Progress" do
    @tag :authenticated
    test "progress bar displayed during upload", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        dt.items.add(new File(['test'], 'test.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> assert_has(css(".upload-progress"))
      |> assert_has(css(".progress-bar"))
    end

    @tag :authenticated
    test "progress percentage updates", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        dt.items.add(new File(['test'], 'test.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> assert_has(css(".progress-percentage"))
    end

    @tag :authenticated
    test "file name shown during upload", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        dt.items.add(new File(['test'], 'myfile.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> assert_has(css(".file-name", text: "myfile.csv"))
    end
  end

  describe "File Upload - Multiple Files" do
    @tag :authenticated
    test "can upload multiple files", %{session: session} do
      session
      |> visit("/import")
      |> assert_has(css(".file-input[multiple]"))
    end

    @tag :authenticated
    test "file list shows all selected files", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        dt.items.add(new File(['test1'], 'file1.csv', {type: 'text/csv'}));
        dt.items.add(new File(['test2'], 'file2.csv', {type: 'text/csv'}));
        dt.items.add(new File(['test3'], 'file3.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> assert_has(css(".file-item", count: 3))
    end

    @tag :authenticated
    test "can remove individual file before upload", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        dt.items.add(new File(['test1'], 'file1.csv', {type: 'text/csv'}));
        dt.items.add(new File(['test2'], 'file2.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> click(css(".file-item:first-child .remove-file-button"))
      |> assert_has(css(".file-item", count: 1))
    end
  end

  describe "File Upload - Cancellation" do
    @tag :authenticated
    test "can cancel upload", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        const content = new Array(1024 * 1024 * 10).join('x'); // 10MB for slow upload
        dt.items.add(new File([content], 'large.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> wait_for(css(".cancel-upload-button"), timeout: 5_000)
      |> click(css(".cancel-upload-button"))
      |> assert_has(css(".upload-cancelled"))
    end
  end

  describe "File Upload - Success" do
    @tag :authenticated
    @tag timeout: 30_000
    test "success message after upload", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        dt.items.add(new File(['test'], 'test.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> wait_for(css(".upload-success"), timeout: 20_000)
    end

    @tag :authenticated
    test "uploaded file shown in list", %{session: session} do
      session
      |> visit("/import")
      |> execute_script("""
        const dt = new DataTransfer();
        dt.items.add(new File(['test'], 'test.csv', {type: 'text/csv'}));
        const input = document.querySelector('.file-input');
        input.files = dt.files;
        input.dispatchEvent(new Event('change'));
      """)
      |> wait_for(css(".uploaded-file"), timeout: 20_000)
    end
  end

  describe "File Upload - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "upload area keyboard accessible", %{session: session} do
      session
      |> visit("/import")
      |> send_keys([:tab])
      |> assert_has(css(".upload-dropzone:focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "file input has accessible label", %{session: session} do
      session
      |> visit("/import")
      |> assert_has(css("label[for]"))
      |> assert_has(css(".file-input[id]"))
    end

    @tag :authenticated
    @tag :a11y
    test "progress announced to screen readers", %{session: session} do
      session
      |> visit("/import")
      |> assert_has(css("[aria-live]"))
    end
  end
end

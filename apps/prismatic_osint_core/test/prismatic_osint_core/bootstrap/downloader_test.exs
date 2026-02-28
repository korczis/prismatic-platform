defmodule PrismaticOsintCore.Bootstrap.DownloaderTest do
  use ExUnit.Case

  alias PrismaticOsintCore.Bootstrap.Downloader

  @moduletag :external

  setup do
    # Create a temporary directory for tests
    tmp_dir = Path.join(System.tmp_dir!(), "bootstrap_test_#{:rand.uniform(10000)}")
    File.mkdir_p!(tmp_dir)

    on_exit(fn ->
      File.rm_rf!(tmp_dir)
    end)

    {:ok, tmp_dir: tmp_dir}
  end

  describe "download/3" do
    @tag :external
    test "downloads file from valid URL", %{tmp_dir: tmp_dir} do
      url = "https://raw.githubusercontent.com/projectdiscovery/httpx/main/README.md"
      output = Path.join(tmp_dir, "readme.md")

      result = Downloader.download(url, output, timeout: 30_000)

      assert {:ok, ^output} = result
      assert File.exists?(output)
      content = File.read!(output)
      assert String.length(content) > 0
    end

    test "returns error for invalid URL", %{tmp_dir: tmp_dir} do
      url = "https://github.com/nonexistent/nonexistent/releases/download/v0.0.0/nothing.zip"
      output = Path.join(tmp_dir, "nothing.zip")

      result = Downloader.download(url, output, timeout: 10_000, retries: 1)

      assert {:error, _reason} = result
      refute File.exists?(output)
    end

    test "creates parent directories", %{tmp_dir: tmp_dir} do
      url = "https://raw.githubusercontent.com/projectdiscovery/httpx/main/README.md"
      output = Path.join([tmp_dir, "deep", "nested", "dir", "readme.md"])

      refute File.exists?(Path.dirname(output))

      result = Downloader.download(url, output, timeout: 30_000)

      assert {:ok, ^output} = result
      assert File.exists?(output)
    end
  end

  describe "extract/2" do
    test "extracts tar.gz archives", %{tmp_dir: tmp_dir} do
      # Create a test tar.gz file
      source_file = Path.join(tmp_dir, "test.txt")
      File.write!(source_file, "test content")

      archive = Path.join(tmp_dir, "test.tar.gz")
      {_, 0} = System.cmd("tar", ["-czf", archive, "-C", tmp_dir, "test.txt"])

      extract_dir = Path.join(tmp_dir, "extracted")
      result = Downloader.extract(archive, extract_dir)

      assert {:ok, ^extract_dir} = result
      assert File.exists?(Path.join(extract_dir, "test.txt"))
    end

    test "extracts zip archives", %{tmp_dir: tmp_dir} do
      # Create a test zip file
      source_file = Path.join(tmp_dir, "test.txt")
      File.write!(source_file, "test content")

      archive = Path.join(tmp_dir, "test.zip")
      {_, 0} = System.cmd("zip", ["-j", archive, source_file], cd: tmp_dir)

      extract_dir = Path.join(tmp_dir, "extracted_zip")
      result = Downloader.extract(archive, extract_dir)

      assert {:ok, ^extract_dir} = result
      assert File.exists?(Path.join(extract_dir, "test.txt"))
    end

    test "returns error for unsupported format", %{tmp_dir: tmp_dir} do
      archive = Path.join(tmp_dir, "test.rar")
      File.write!(archive, "not a real archive")

      extract_dir = Path.join(tmp_dir, "extracted")
      result = Downloader.extract(archive, extract_dir)

      assert {:error, :unsupported_archive_format} = result
    end
  end

  describe "make_executable/1" do
    test "makes file executable", %{tmp_dir: tmp_dir} do
      script = Path.join(tmp_dir, "test.sh")
      File.write!(script, "#!/bin/sh\necho hello")

      # Verify not executable initially (depends on umask)
      result = Downloader.make_executable(script)

      assert :ok = result

      # Verify now executable
      {output, 0} = System.cmd(script, [])
      assert String.trim(output) == "hello"
    end

    test "handles already executable files", %{tmp_dir: tmp_dir} do
      script = Path.join(tmp_dir, "test.sh")
      File.write!(script, "#!/bin/sh\necho hello")
      System.cmd("chmod", ["+x", script])

      result = Downloader.make_executable(script)
      assert :ok = result
    end
  end

  describe "move/2" do
    test "moves file to new location", %{tmp_dir: tmp_dir} do
      source = Path.join(tmp_dir, "source.txt")
      dest = Path.join(tmp_dir, "dest.txt")
      File.write!(source, "content")

      result = Downloader.move(source, dest)

      assert :ok = result
      refute File.exists?(source)
      assert File.exists?(dest)
      assert File.read!(dest) == "content"
    end

    test "overwrites existing destination", %{tmp_dir: tmp_dir} do
      source = Path.join(tmp_dir, "source.txt")
      dest = Path.join(tmp_dir, "dest.txt")
      File.write!(source, "new content")
      File.write!(dest, "old content")

      result = Downloader.move(source, dest)

      assert :ok = result
      assert File.read!(dest) == "new content"
    end
  end

  describe "cleanup/1" do
    test "removes file", %{tmp_dir: tmp_dir} do
      file = Path.join(tmp_dir, "to_delete.txt")
      File.write!(file, "delete me")

      assert File.exists?(file)

      result = Downloader.cleanup(file)

      assert :ok = result
      refute File.exists?(file)
    end

    test "removes directory recursively", %{tmp_dir: tmp_dir} do
      dir = Path.join(tmp_dir, "to_delete")
      File.mkdir_p!(dir)
      File.write!(Path.join(dir, "file.txt"), "content")

      assert File.exists?(dir)

      result = Downloader.cleanup(dir)

      assert :ok = result
      refute File.exists?(dir)
    end

    test "handles non-existent paths gracefully", %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "nonexistent")
      refute File.exists?(path)

      result = Downloader.cleanup(path)

      assert :ok = result
    end
  end
end

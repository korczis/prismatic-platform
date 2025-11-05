/**
 * Download Hook - Handles client-side file downloads from LiveView
 *
 * Usage in LiveView:
 * push_event("download", %{filename: "data.csv", content: csv_string, mimetype: "text/csv"})
 */

export const Download = {
  mounted() {
    this.handleEvent("download", ({ filename, content, mimetype }) => {
      const blob = new Blob([content], { type: mimetype });
      const url = window.URL.createObjectURL(blob);
      const link = document.createElement('a');

      link.href = url;
      link.download = filename;
      link.style.display = 'none';

      document.body.appendChild(link);
      link.click();

      // Cleanup
      setTimeout(() => {
        document.body.removeChild(link);
        window.URL.revokeObjectURL(url);
      }, 100);
    });
  }
};

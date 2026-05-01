/**
 * CfoDemoDownload Hook — base64 file download from LiveView
 *
 * Usage in LiveView:
 *   push_event("cfo_demo:download", %{
 *     data: Base.encode64(content),
 *     content_type: "text/html; charset=utf-8",
 *     filename: "cfo-cyber-risk-acme.html"
 *   })
 *
 * The base64 path keeps the hook V2-ready for binary payloads
 * (e.g. PDF export) without changing the wire format.
 */
export const CfoDemoDownload = {
  mounted() {
    this.handleEvent("cfo_demo:download", ({ data, content_type, filename }) => {
      try {
        if (!data || !content_type || !filename) {
          console.warn("[CfoDemoDownload] missing payload fields", { data: !!data, content_type, filename });
          return;
        }

        const binary = atob(data);
        const bytes = new Uint8Array(binary.length);
        for (let i = 0; i < binary.length; i += 1) {
          bytes[i] = binary.charCodeAt(i);
        }

        const blob = new Blob([bytes], { type: content_type });
        const url = window.URL.createObjectURL(blob);
        const link = document.createElement("a");

        link.href = url;
        link.download = filename;
        link.style.display = "none";
        document.body.appendChild(link);
        link.click();

        setTimeout(() => {
          document.body.removeChild(link);
          window.URL.revokeObjectURL(url);
        }, 100);
      } catch (error) {
        console.error("[CfoDemoDownload] download failed", error);
      }
    });
  }
};

export default CfoDemoDownload;

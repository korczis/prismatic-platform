import { WorkflowGraph } from "../workflow_graph";

export const WorkflowGraphHook = {
  mounted() {
    const container = this.el;
    const initialData = JSON.parse(container.dataset.workflow);

    // Create graph instance
    this.graph = new WorkflowGraph(container, {
      width: container.clientWidth,
      height: 600,
      onNodeClick: (node) => {
        this.pushEvent("node_clicked", { node_id: node.id });
      },
      onNodeDrag: (node) => {
        this.pushEvent("node_dragged", {
          node_id: node.id,
          x: node.x,
          y: node.y
        });
      }
    });

    // Initial render
    this.graph.render(initialData);

    // Handle updates from server
    this.handleEvent("update_graph", (data) => {
      this.graph.render(data);
    });

    this.handleEvent("highlight_node", ({ node_id }) => {
      this.graph.highlightNode(node_id);
    });

    // Handle window resize
    this.resizeHandler = () => {
      if (this.graph) {
        this.graph.width = container.clientWidth;
        this.graph.svg.attr("width", this.graph.width);
      }
    };
    window.addEventListener("resize", this.resizeHandler);
  },

  destroyed() {
    if (this.graph) {
      this.graph.destroy();
    }
    if (this.resizeHandler) {
      window.removeEventListener("resize", this.resizeHandler);
    }
  }
};

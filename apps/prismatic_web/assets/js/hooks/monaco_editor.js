import * as Monaco from 'monaco-editor';

export const MonacoEditor = {
    mounted() {
        this.initEditor();
    },

    destroyed() {
        if (this.editor) {
            this.editor.dispose();
        }
    },

    updated() {
        const path = this.el.dataset.path;
        const content = this.el.dataset.content;

        if (!this.editor) {
            return;
        }

        // Ensure we strictly update when the file path changes
        if (path !== this.currentPath) {
            this.currentPath = path;
            const language = this.getLanguage(path);
            const model = this.editor.getModel();
            Monaco.editor.setModelLanguage(model, language);
            this.editor.setValue(content || '');
        } else if (content !== this.editor.getValue()) {
            // Check if content from server is different (e.g. reload or external change)
            // Only update if it allows us to stay in sync with server
            this.editor.setValue(content || '');
        }
    },

    initEditor() {
        const container = this.el;
        const path = this.el.dataset.path;
        const content = this.el.dataset.content;
        const language = this.getLanguage(path);

        this.editor = Monaco.editor.create(container, {
            value: content,
            language: language,
            theme: 'vs-dark',
            automaticLayout: true,
            minimap: { enabled: true },
            fontSize: 13,
            fontFamily: "'JetBrains Mono', 'Fira Code', 'Monaco', 'Courier New', monospace",
            fontLigatures: true,
            lineNumbers: 'on',
            lineNumbersMinChars: 3,
            scrollBeyondLastLine: false,
            renderWhitespace: 'none',
            tabSize: 2,
            readOnly: false,
            padding: { top: 10, bottom: 10 },
        });

        // Event listeners
        this.editor.onDidChangeModelContent(() => {
            const value = this.editor.getValue();
            // Debounce or push immediately based on requirements
            this.pushEvent('editor_content_changed', { value: value, path: path }); // Send to server but maybe not save immediately
        });

        // Handle Ctrl+S / Cmd+S
        this.editor.addCommand(Monaco.KeyMod.CtrlCmd | Monaco.KeyCode.KeyS, () => {
            const value = this.editor.getValue();
            this.pushEvent('save_file', { value: value, path: path });
        });

        // Handle server-side content updates
        this.handleServerUpdates();
    },

    getLanguage(path) {
        if (!path) {
            return 'plaintext';
        }
        const ext = path.split('.').pop();
        switch (ext) {
            case 'ex':
                return 'elixir';
            case 'exs':
                return 'elixir';
            case 'js':
                return 'javascript';
            case 'ts':
                return 'typescript';
            case 'json':
                return 'json';
            case 'md':
                return 'markdown';
            case 'html':
                return 'html';
            case 'css':
                return 'css';
            case 'yml':
                return 'yaml';
            case 'yaml':
                return 'yaml';
            default:
                return 'plaintext';
        }
    },

    handleServerUpdates() {
        this.handleEvent(`update_editor_content:${this.el.id}`, ({ content, path }) => {
            if (this.editor && path === this.el.dataset.path) {
                const position = this.editor.getPosition();
                this.editor.setValue(content);
                this.editor.setPosition(position);
            }
        });
    },
};

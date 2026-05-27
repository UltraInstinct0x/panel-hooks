.PHONY: test lint demo install fmt

install:
	./install.sh

lint:
	shellcheck hooks/*.sh lib/*.sh install.sh

test:
	bash test/run-tests.sh

demo:
	@echo '{"tool_name":"Bash","tool_input":{"command":"echo hello"}}' \
	  | PANEL_HOOKS_DIR=$(PWD) PANEL_API_URL=http://localhost:9999 \
	    PANEL_INGEST_SECRET=demo bash hooks/capture-pre.sh && echo "✓ pre"
	@echo '{"tool_name":"Bash","tool_input":{"command":"echo hello"},"tool_response":{"output":"hello"}}' \
	  | PANEL_HOOKS_DIR=$(PWD) PANEL_API_URL=http://localhost:9999 \
	    PANEL_INGEST_SECRET=demo bash hooks/capture-post.sh && echo "✓ post"

fmt:
	shfmt -w hooks/*.sh lib/*.sh install.sh

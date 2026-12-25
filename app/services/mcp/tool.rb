module Mcp
  # One tool the agent can call. `write` tools only create drafts and need a "draft" token.
  Tool = Struct.new(:name, :title, :description, :schema, :write, :handler, keyword_init: true) do
    def definition
      {
        name: name, title: title, description: description, inputSchema: schema,
        annotations: { readOnlyHint: !write, destructiveHint: false, idempotentHint: !write, openWorldHint: false }
      }
    end
  end
end

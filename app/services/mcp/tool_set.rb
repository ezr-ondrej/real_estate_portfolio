module Mcp
  # Base class for a group of tools. Subclasses declare tools with the `tool` macro; the handler
  # block runs inside a Mcp::Context, so presenter helpers (num, date_arg, ...) are available.
  class ToolSet
    class << self
      def tools = @tools ||= []

      def tool(name, title, description, properties = {}, required: [], write: false, &handler)
        tools << Tool.new(
          name: name, title: title, description: description, write: write, handler: handler,
          schema: { type: "object", properties: properties, required: required.map(&:to_s), additionalProperties: false }
        )
      end
    end
  end
end

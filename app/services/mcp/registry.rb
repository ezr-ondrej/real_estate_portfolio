module Mcp
  # All tools the server offers. A "read" token sees only the read-only ones.
  module Registry
    SETS = %w[Portfolio Rent Utilities Construction Planning].freeze

    def self.tools = SETS.flat_map { |name| "Mcp::Tools::#{name}".constantize.tools }

    def self.for(token) = tools.select { |tool| !tool.write || token.can_draft? }

    def self.find(name) = tools.find { |tool| tool.name == name }
  end
end

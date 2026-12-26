module Mcp
  # Ready-made instructions the user can start from in their MCP client.
  module Prompts
    LIST = [
      { name: "monthly_review", title: "Monthly portfolio review",
        description: "Go through everything that needs attention and propose next steps.", arguments: [] },
      { name: "yearly_utility_settlement", title: "Yearly utility settlement for tenants",
        description: "Prepare the yearly utility settlement drafts for the tenants and explain the results.",
        arguments: [ { name: "year", description: "Year to settle, e.g. 2026", required: true },
                    { name: "lease_id", description: "Only this lease (optional)", required: false } ] },
      { name: "renovation_plan", title: "Plan a renovation",
        description: "Draft a construction project with budget lines and milestones.",
        arguments: [ { name: "property_id", description: "Property id", required: true },
                    { name: "goal", description: "What should be done", required: true } ] }
    ].freeze

    def self.get(name, args)
      text =
        case name
        when "monthly_review"
          "Review my real estate portfolio. Call attention_list, then portfolio_overview. Group what needs action by urgency, " \
          "say what you recommend for each item, and offer to create reminders (create_reminder) for the ones with a date. " \
          "Do not change anything else."
        when "yearly_utility_settlement"
          scope = args["lease_id"].present? ? "for lease #{args['lease_id']}" : "for every lease that was active that year"
          "Prepare the yearly utility settlement for #{args['year']} #{scope}. For each lease call calculate_settlement first and " \
          "check the warnings (estimated days, missing bills, missing contracts). Where the figures are sound, call " \
          "create_settlement_draft. Summarise per tenant what they owe or get back and what I must check before issuing. " \
          "You cannot issue a settlement; I do that in the app."
        when "renovation_plan"
          "Plan this renovation for property #{args['property_id']}: #{args['goal']}. Call get_property and list_projects first. " \
          "Propose budget lines (gross amounts incl. VAT) and milestones with dates and dependencies, tell me your assumptions, " \
          "and after I agree call create_project_plan. Quotes and invoices are entered by me."
        else
          raise ToolError, "Unknown prompt '#{name}'"
        end
      { description: LIST.find { |p| p[:name] == name }[:description],
        messages: [ { role: "user", content: { type: "text", text: text } } ] }
    end
  end
end

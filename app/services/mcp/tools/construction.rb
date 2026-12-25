module Mcp
  module Tools
    class Construction < ToolSet
      tool "list_projects", "List construction projects", "Construction/renovation projects with budget, invoiced and paid totals and late milestones.",
           { property_id: { type: "integer" }, status: { type: "string", enum: Project::STATUSES } } do |args|
        scope = Project.includes(:property, :unit, :milestones, :budget_lines, :invoices).order(:name)
        scope = scope.where(property_id: int(args, "property_id")) if args["property_id"]
        scope = scope.where(status: args["status"]) if args["status"]
        { projects: scope.map { |p| project_summary(p) } }
      end

      tool "get_project", "Project details",
           "One project: scope, budget vs quoted vs invoiced vs paid per budget line (gross, incl. VAT), quotes, milestones with dependencies, invoices and warranties.",
           { project_id: { type: "integer" } }, required: %w[project_id] do |args|
        project = find!(Project, int(args, "project_id", required: true))
        project_summary(project).merge(
          scope: project.scope, notes: project.notes,
          budget: project.budget_rows.map do |r|
            { budget_line_id: r.id, label: r.label || "(not assigned to a budget line)", planned: num(r.planned), quoted_accepted: num(r.quoted),
              invoiced: num(r.invoiced), paid: num(r.paid) }
          end,
          quotes: project.quotes.includes(:contractor, :budget_line).map do |q|
            { id: q.id, contractor: q.contractor&.name, status: q.status, amount: num(q.amount), description: q.description,
              budget_line: q.budget_line&.label }
          end,
          milestones: project.milestones.includes(:depends_on).order(:planned_start, :id).map do |m|
            { id: m.id, name: m.name, status: m.status, planned_start: m.planned_start, planned_end: m.planned_end,
              actual_end: m.actual_end, late: m.late?, depends_on: m.depends_on&.name }
          end,
          invoices: project.invoices.includes(:contractor, :payments).order(:issue_date).map do |i|
            { id: i.id, number: i.invoice_number, contractor: i.contractor&.name, amount: num(i.amount), paid: num(i.paid_total),
              outstanding: num(i.outstanding), status: i.payment_status, issue_date: i.issue_date, due_date: i.due_date,
              retention: num(i.retention_amount) }
          end,
          warranties: project.warranties.includes(:contractor).order(:expires_on).map do |w|
            { id: w.id, item: w.item, expires_on: w.expires_on, expired: w.expired?, contractor: w.contractor&.name }
          end
        )
      end
    end
  end
end

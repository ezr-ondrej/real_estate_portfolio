module Mcp
  module Tools
    class Planning < ToolSet
      tool "attention_list", "Things that need attention",
           "Prioritised list of what needs a decision: overdue rent, leases ending, rent indexation, loan fixations, missing utility contracts and bills, unprepared yearly settlements, warranties, late milestones, unpaid invoices, unmatched bank payments, due reminders.",
           { horizon_days: { type: "integer", description: "Look ahead this many days (default 60, max 365)" } } do |args|
        days = (int(args, "horizon_days") || 60).clamp(1, 365)
        list = AttentionList.new(Date.current, horizon_days: days)
        {
          today: Date.current, horizon_days: days,
          items: list.items.map do |i|
            { kind: i.kind, severity: i.severity, title: i.title, due_on: i.due_on, property_id: i.property&.id, property: i.property&.name,
              subject_type: i.subject_type, subject_id: i.subject_id, details: i.details }
          end
        }
      end

      tool "list_reminders", "List reminders", "Reminders (default: open ones) ordered by due date.",
           { status: { type: "string", enum: Reminder::STATUSES }, limit: { type: "integer" } } do |args|
        status = args["status"] || "open"
        raise ToolError, "status must be open or done" unless Reminder::STATUSES.include?(status)

        { reminders: Reminder.where(status: status).order(Arel.sql("due_on ASC NULLS LAST, id")).limit(limit(args)).map { |r| reminder_json(r) } }
      end

      tool "create_reminder", "Create a reminder",
           "Adds a reminder to the app (shown on the dashboard when due). Repeating an identical open reminder returns the existing one.",
           { title: { type: "string" }, due_on: { type: "string", description: "YYYY-MM-DD" }, body: { type: "string" },
             property_id: { type: "integer" }, subject_type: { type: "string", enum: Reminder::SUBJECT_TYPES },
             subject_id: { type: "integer", description: "Id of the lease, project, ... the reminder is about" } },
           required: %w[title], write: true do |args|
        title = need(args, "title").to_s.strip.first(200)
        due = date_arg(args, "due_on")
        existing = Reminder.pending.find_by(title: title, due_on: due)
        next({ reminder: reminder_json(existing), created: false, note: "An identical open reminder already exists." }) if existing

        reminder = Reminder.create!(
          title: title, due_on: due, body: args["body"].presence&.to_s&.first(5000), property_id: int(args, "property_id"),
          subject_type: args["subject_type"].presence, subject_id: int(args, "subject_id"), source: "agent", api_token: token
        )
        { reminder: reminder_json(reminder), created: true }
      end

      tool "complete_reminder", "Complete a reminder", "Marks a reminder as done.",
           { reminder_id: { type: "integer" } }, required: %w[reminder_id], write: true do |args|
        reminder = find!(Reminder, int(args, "reminder_id", required: true))
        reminder.done! if reminder.status == "open"
        { reminder: reminder_json(reminder) }
      end

      tool "create_settlement_draft", "Create tenant settlement draft",
           "Saves a DRAFT yearly utility settlement for a lease and period, calculated from the supplier bills and payments. The owner reviews, issues and settles it in the app. Fails if an overlapping settlement exists. Call calculate_settlement first and check its warnings.",
           { lease_id: { type: "integer" }, period_start: { type: "string", description: "YYYY-MM-DD" },
             period_end: { type: "string", description: "YYYY-MM-DD" }, notes: { type: "string" } },
           required: %w[lease_id period_start period_end], write: true do |args|
        lease = find!(Lease, int(args, "lease_id", required: true))
        RentChargeGenerator.sync(lease)
        note = [ args["notes"].presence, "Drafted by agent \"#{token.name}\" on #{Date.current}." ].compact.join("\n")
        settlement = lease.settlements.create!(
          period_start: date_arg(args, "period_start", required: true), period_end: date_arg(args, "period_end", required: true),
          status: "draft", notes: note
        )
        settlement.recalculate!
        { settlement: settlement_json(settlement.reload), note: "Draft only. The owner must review and issue it in the app." }
      end

      tool "create_project_plan", "Create construction project plan",
           "Creates a project in status 'planned' with budget lines (gross amounts incl. VAT) and milestones. Quotes, invoices and payments are entered by the owner. Budget line categories: #{BudgetLine::CATEGORIES.join(', ')}.",
           { property_id: { type: "integer" }, unit_id: { type: "integer" }, name: { type: "string" }, scope: { type: "string" },
             start_date: { type: "string", description: "YYYY-MM-DD" }, target_end_date: { type: "string", description: "YYYY-MM-DD" },
             notes: { type: "string", description: "Assumptions and open questions" },
             budget_lines: { type: "array", items: { type: "object", properties: {
               category: { type: "string", enum: BudgetLine::CATEGORIES }, description: { type: "string" },
               planned_amount: { type: "number", description: "Gross, incl. VAT" } }, required: %w[category planned_amount] } },
             milestones: { type: "array", items: { type: "object", properties: {
               name: { type: "string" }, planned_start: { type: "string" }, planned_end: { type: "string" },
               depends_on: { type: "string", description: "Name of an earlier milestone in this list" }, notes: { type: "string" } },
               required: %w[name] } } },
           required: %w[property_id name], write: true do |args|
        property = find!(Property, int(args, "property_id", required: true))
        lines = Array(args["budget_lines"])
        stones = Array(args["milestones"])
        raise ToolError, "At most 60 budget lines and 60 milestones per call" if lines.size > 60 || stones.size > 60
        raise ToolError, "budget_lines and milestones must be objects" unless (lines + stones).all?(Hash)

        note = [ args["notes"].presence, "Drafted by agent \"#{token.name}\" on #{Date.current}. Review before starting." ].compact.join("\n\n")
        project = Project.create!(property: property, unit_id: int(args, "unit_id"), name: need(args, "name").to_s.first(200),
                                  scope: args["scope"], start_date: date_arg(args, "start_date"),
                                  target_end_date: date_arg(args, "target_end_date"), status: "planned", notes: note)
        lines.each do |line|
          project.budget_lines.create!(category: line["category"].presence || "other", description: line["description"],
                                       planned_amount: decimal(line, "planned_amount", required: true))
        end
        created = {}
        stones.each do |stone|
          parent = stone["depends_on"].presence
          raise ToolError, "Milestone dependency '#{parent}' must be listed earlier in milestones" if parent && !created[parent]

          created[stone["name"]] = project.milestones.create!(
            name: need(stone, "name"), planned_start: date_arg(stone, "planned_start"), planned_end: date_arg(stone, "planned_end"),
            depends_on: parent && created[parent], notes: stone["notes"], status: "pending"
          )
        end
        { project: project_summary(project.reload), budget_lines: project.budget_lines.size, milestones: project.milestones.size,
          note: "Project saved as 'planned'. The owner reviews it in the app." }
      end
    end
  end
end

# Everything in the portfolio that needs a human decision soon: overdue rent, leases ending,
# rent indexation, loan fixations ending, missing utility contracts and bills, yearly settlements,
# warranties, late milestones, unpaid invoices, unmatched bank payments, due reminders.
# Used by the AI interface; kept as a plain service so a screen or a scheduled digest can reuse it.
class AttentionList
  Item = Struct.new(:kind, :severity, :title, :due_on, :property, :subject_type, :subject_id, :details, keyword_init: true)

  SEVERITIES = { "high" => 0, "medium" => 1, "low" => 2 }.freeze
  FAR_FUTURE = Date.new(9999, 1, 1)

  attr_reader :today, :horizon

  def initialize(today = Date.current, horizon_days: 60)
    @today = today
    @horizon = today + horizon_days
  end

  def items
    @items ||= [
      overdue_rent, leases_ending, indexation_due, loan_fixations, missing_utilities, missing_bills,
      settlements_due, settlements_open, warranties, late_milestones, projects_over_budget, invoices_due,
      unmatched_bank, stale_valuations, reminders
    ].flatten.sort_by { |item| [ SEVERITIES.fetch(item.severity), item.due_on || FAR_FUTURE ] }
  end

  private

  def item(kind, severity, title, due_on: nil, property: nil, subject: nil, **details)
    Item.new(kind: kind, severity: severity, title: title, due_on: due_on, property: property,
             subject_type: subject&.class&.name, subject_id: subject&.id, details: details)
  end

  def money(amount, currency) = "#{amount.to_f.round(2)} #{currency}"

  def overdue_rent
    RentChargeGenerator.sync_all
    charges = RentCharge.includes(:rent_payments, lease: %i[tenant property unit]).select { |c| c.status(today) == "overdue" }
    charges.group_by(&:lease).map do |lease, list|
      owed = list.sum(&:outstanding)
      oldest = list.map(&:due_on).min
      item("overdue_rent", "high", "#{lease.tenant.name} owes #{money(owed, lease.currency)} rent (#{list.size} charge(s), oldest due #{oldest})",
           due_on: oldest, property: lease.property, subject: lease, outstanding: owed.to_f.round(2), charges: list.size, currency: lease.currency)
    end
  end

  def leases_ending
    Lease.includes(:tenant, :property).active_on(today).where(end_date: today..horizon).map do |lease|
      severity = lease.end_date <= today + 30 ? "high" : "medium"
      item("lease_ending", severity, "Lease of #{lease.tenant.name} (#{lease.property.name}) ends #{lease.end_date}; decide on renewal or move-out",
           due_on: lease.end_date, property: lease.property, subject: lease, notice_months: lease.notice_months)
    end
  end

  def indexation_due
    Lease.includes(:tenant, :property).active_on(today).filter_map do |lease|
      date = lease.next_indexation_on(today)
      next unless date && date <= horizon

      item("indexation_due", "medium", "Rent of #{lease.tenant.name} (#{lease.property.name}) is due for indexation on #{date} (#{lease.indexation_type})",
           due_on: date, property: lease.property, subject: lease, indexation_type: lease.indexation_type,
           indexation_percent: lease.indexation_percent&.to_f)
    end
  end

  def loan_fixations
    limit = today + [ (horizon - today).to_i, 180 ].max
    Loan.includes(:property).where.not(fixation_until: nil).select { |l| l.fixation_until <= limit && l.active?(today) }.map do |loan|
      severity = loan.fixation_until <= today + 90 ? "high" : "medium"
      item("loan_fixation_ending", severity, "Rate fixation of loan '#{loan.name}' (#{loan.property.name}) ends #{loan.fixation_until}; compare refinancing offers",
           due_on: loan.fixation_until, property: loan.property, subject: loan, current_rate_pct: loan.current_rate.to_f,
           balance_estimate: loan.current_balance.to_f.round(2))
    end
  end

  def missing_utilities
    UtilityCoverage.with_preloads(Property.order(:name)).filter_map do |property|
      coverage = UtilityCoverage.new(property, today)
      next if coverage.complete?

      names = coverage.missing.map { |c| [ c.service, (c.unit&.name unless coverage.single_column?) ].compact.join(" / ") }
      item("utility_missing", "high", "#{property.name}: no contract or tenant arrangement for #{names.join(', ')}",
           property: property, subject: property, missing: names)
    end
  end

  def missing_bills
    UtilityContract.includes(:property, :supplier, :bills).select { |c| c.bill_missing?(today) }.map do |contract|
      item("utility_bill_missing", "medium", "No yearly bill entered for #{contract.label} (#{contract.property.name}) since #{contract.billed_until || contract.start_date}",
           property: contract.property, subject: contract, billed_until: contract.billed_until)
    end
  end

  # Yearly settlement for last year not prepared for tenancies that had to pay utilities.
  def settlements_due
    year = today.year - 1
    from = Date.new(year, 1, 1)
    to = Date.new(year, 12, 31)
    Lease.includes(:tenant, :property).where("start_date <= ? AND (end_date IS NULL OR end_date >= ?)", to, from).filter_map do |lease|
      next unless lease.property.utility_contracts.where(rechargeable: true).where("start_date <= ? AND (end_date IS NULL OR end_date >= ?)", to, from).exists?
      next if lease.settlements.where("period_start <= ? AND period_end >= ?", to, from).exists?

      item("settlement_not_prepared", "medium", "Yearly utility settlement #{year} for #{lease.tenant.name} (#{lease.property.name}) has not been prepared",
           due_on: Date.new(today.year, 3, 31), property: lease.property, subject: lease, year: year)
    end
  end

  def settlements_open
    ServiceSettlement.includes(lease: %i[tenant property]).where(status: %w[draft issued]).map do |s|
      what = s.draft? ? "is a draft waiting for review and issuing" : "was issued #{s.issued_on}; waiting for payment or refund"
      item("settlement_open", "low", "Settlement #{s.period_start.year} for #{s.lease.tenant.name} #{what}",
           property: s.lease.property, subject: s, status: s.status)
    end
  end

  def warranties
    Warranty.includes(project: :property).where(expires_on: today..horizon).map do |w|
      item("warranty_expiring", w.expires_on <= today + 30 ? "medium" : "low", "Warranty '#{w.item}' (#{w.project.name}) expires #{w.expires_on}; check for defects first",
           due_on: w.expires_on, property: w.project.property, subject: w)
    end
  end

  def late_milestones
    Milestone.includes(project: :property).joins(:project).where(projects: { status: %w[planned in_progress on_hold] }).select { |m| m.late?(today) }.map do |m|
      item("milestone_late", "medium", "Milestone '#{m.name}' of project '#{m.project.name}' is late (planned end #{m.planned_end})",
           due_on: m.planned_end, property: m.project.property, subject: m, status: m.status)
    end
  end

  def projects_over_budget
    Project.includes(:property, :budget_lines, :invoices).where(status: %w[planned in_progress on_hold]).select(&:over_budget?).map do |p|
      item("project_over_budget", "medium", "Project '#{p.name}' is over budget: invoiced #{money(p.invoiced_total, p.currency)} of #{money(p.planned_total, p.currency)}",
           property: p.property, subject: p, planned: p.planned_total.to_f, invoiced: p.invoiced_total.to_f)
    end
  end

  def invoices_due
    Invoice.includes(:payments, :contractor, project: :property).select { |i| i.due_date && i.due_date <= today + 7 && i.payable_now.positive? }.map do |i|
      overdue = i.due_date < today
      item("invoice_due", overdue ? "high" : "medium", "Invoice #{i.invoice_number} from #{i.contractor.name} (#{i.project.name}): #{money(i.payable_now, i.currency)} #{overdue ? 'overdue since' : 'due'} #{i.due_date}",
           due_on: i.due_date, property: i.project.property, subject: i, payable_now: i.payable_now.to_f)
    end
  end

  def unmatched_bank
    count = BankTransaction.where(status: "unmatched").where("amount > 0").count
    return [] if count.zero?

    [ item("bank_unmatched", "medium", "#{count} incoming bank payment(s) are not matched to any lease", count: count) ]
  end

  def stale_valuations
    Property.order(:name).filter_map do |property|
      valuation = property.valuation_on(today)
      next if valuation && valuation.valued_on >= today.prev_year

      item("valuation_stale", "low", valuation ? "Value of #{property.name} was last updated #{valuation.valued_on}" : "No value entered for #{property.name}; ROI shows no appreciation",
           property: property, subject: property)
    end
  end

  def reminders
    Reminder.due_by(horizon).includes(:property).map do |r|
      item("reminder", r.due_on < today ? "high" : "medium", "Reminder: #{r.title}", due_on: r.due_on, property: r.property, subject: r, reminder_id: r.id)
    end
  end
end

module Mcp
  # What a tool handler runs in: the calling token plus argument and output helpers.
  class Context
    attr_reader :token, :base_url

    def initialize(token:, base_url:)
      @token = token
      @base_url = base_url
    end

    # --- arguments ----------------------------------------------------------
    def need(args, key)
      value = args[key.to_s]
      raise ToolError, "Missing required argument '#{key}'" if value.nil? || value == ""

      value
    end

    def int(args, key, required: false)
      value = required ? need(args, key) : args[key.to_s]
      return nil if value.nil? || value == ""

      Integer(value)
    rescue ArgumentError, TypeError
      raise ToolError, "Argument '#{key}' must be an integer"
    end

    def date_arg(args, key, required: false)
      value = required ? need(args, key) : args[key.to_s]
      return nil if value.nil? || value == ""

      Date.iso8601(value.to_s)
    rescue ArgumentError
      raise ToolError, "Argument '#{key}' must be a date in YYYY-MM-DD format"
    end

    def decimal(args, key, required: false)
      value = required ? need(args, key) : args[key.to_s]
      return nil if value.nil? || value == ""

      BigDecimal(value.to_s)
    rescue ArgumentError
      raise ToolError, "Argument '#{key}' must be a number"
    end

    def limit(args, default: 50, max: 200) = (int(args, "limit") || default).clamp(1, max)

    def find!(model, id)
      model.find(id)
    rescue ActiveRecord::RecordNotFound
      raise ToolError, "#{model.model_name.human} with id #{id} not found"
    end

    # --- output -------------------------------------------------------------
    def num(value) = value.nil? ? nil : value.to_f.round(2)
    def pct(ratio) = ratio.nil? ? nil : (ratio.to_f * 100).round(2)
    def url(path) = "#{base_url}#{path}"

    def party(party)
      return nil unless party

      { id: party.id, name: party.name, email: party.email, phone: party.phone }
    end

    def property_ref(property) = property && { id: property.id, name: property.name, currency: property.currency }

    def lease_json(lease, today = Date.current)
      {
        id: lease.id, tenant: party(lease.tenant), property: property_ref(lease.property),
        unit: lease.unit&.name, start_date: lease.start_date, end_date: lease.end_date,
        active: lease.active?(today), monthly_rent: num(lease.rent_on(today)),
        service_charges: num(lease.service_amount_on(today)), currency: lease.currency,
        due_day: lease.due_day, variable_symbol: lease.variable_symbol, deposit: num(lease.deposit_amount),
        notice_months: lease.notice_months, occupants: lease.occupants,
        indexation: { type: lease.indexation_type, percent: num(lease.indexation_percent),
                      month: lease.indexation_month, next_on: lease.next_indexation_on(today) },
        arrears: num(lease.arrears(today)),
        url: url("/leases/#{lease.id}")
      }
    end

    def contract_json(contract, today = Date.current)
      {
        id: contract.id, property: property_ref(contract.property), unit: contract.unit&.name,
        service_type: contract.service_type, supplier: contract.supplier&.name, contract_number: contract.contract_number,
        start_date: contract.start_date, end_date: contract.end_date, active: contract.active_on?(today),
        monthly_advance: num(contract.current_advance), rechargeable: contract.rechargeable,
        allocation_method: contract.allocation_method, billed_until: contract.billed_until,
        bill_missing: contract.bill_missing?(today), url: url("/utility_contracts/#{contract.id}")
      }
    end

    def bill_json(bill)
      {
        id: bill.id, contract_id: bill.utility_contract_id, service_type: bill.utility_contract.service_type,
        period_start: bill.period_start, period_end: bill.period_end, amount: num(bill.amount),
        advances_paid: num(bill.advances_paid), balance: num(bill.balance), vat_rate: num(bill.vat_rate),
        invoice_number: bill.invoice_number, issued_on: bill.issued_on, due_on: bill.due_on, settled_on: bill.settled_on,
        url: url("/utility_bills/#{bill.id}")
      }
    end

    def settlement_json(settlement)
      {
        id: settlement.id, lease_id: settlement.lease_id, tenant: settlement.lease.tenant.name,
        period_start: settlement.period_start, period_end: settlement.period_end, status: settlement.status,
        issued_on: settlement.issued_on, settled_on: settlement.settled_on, currency: settlement.currency,
        total_cost: num(settlement.total_cost), advances_charged: num(settlement.total_charged),
        advances_paid: num(settlement.total_paid), tenant_owes: num(settlement.balance),
        estimated: settlement.estimated?,
        lines: settlement.lines.map { |l| { service_type: l.service_type, cost: num(l.cost), advances_charged: num(l.advances_charged),
                                            advances_paid: num(l.advances_paid), balance: num(l.balance), estimated: l.estimated } },
        url: url("/service_settlements/#{settlement.id}")
      }
    end

    def project_summary(project)
      {
        id: project.id, name: project.name, status: project.status, property: property_ref(project.property),
        unit: project.unit&.name, start_date: project.start_date, target_end_date: project.target_end_date,
        actual_end_date: project.actual_end_date, currency: project.currency,
        planned_total: num(project.planned_total), invoiced_total: num(project.invoiced_total),
        paid_total: num(project.paid_total), over_budget: project.over_budget?,
        late_milestones: project.milestones.to_a.count(&:late?), url: url("/projects/#{project.id}")
      }
    end

    def reminder_json(reminder)
      { id: reminder.id, title: reminder.title, body: reminder.body, due_on: reminder.due_on, status: reminder.status,
        overdue: reminder.overdue?, property_id: reminder.property_id, subject_type: reminder.subject_type,
        subject_id: reminder.subject_id, source: reminder.source, url: url("/reminders/#{reminder.id}") }
    end

    def finance_json(calc)
      {
        currency: calc.currency, net_of_vat: calc.net_of_vat?, invested: num(calc.invested),
        ttm_income: num(calc.ttm_income), ttm_noi: num(calc.ttm_noi), ttm_debt_service: num(calc.ttm_debt_service),
        ttm_cashflow: num(calc.ttm_cashflow), monthly_cashflow: num(calc.monthly_cashflow),
        monthly_debt_service: num(calc.monthly_debt_service), loan_balance: num(calc.loan_balance),
        arrears: num(calc.arrears), contracted_annual_rent: num(calc.contracted_annual_rent),
        gross_yield_pct: pct(calc.gross_yield), net_yield_pct: pct(calc.net_yield),
        dscr: calc.dscr&.round(2), cash_on_cash_pct: pct(calc.cash_on_cash),
        current_value: num(calc.current_value), value_as_of: calc.value_as_of, value_stale: calc.value_stale?,
        equity_now: num(calc.equity_now), roi_to_date_pct: pct(calc.roi_to_date),
        levered_roi_to_date_pct: pct(calc.levered_roi_to_date)
      }
    end
  end
end

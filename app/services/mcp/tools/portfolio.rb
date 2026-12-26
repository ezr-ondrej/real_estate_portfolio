module Mcp
  module Tools
    class Portfolio < ToolSet
      tool "portfolio_overview", "Portfolio overview",
           "Totals per currency (invested, TTM income, NOI, debt service, cashflow, loan balance, value, equity, arrears) and one line per property.",
           {} do |_args|
        properties = Property.includes(:roi_assumption, ownerships: :owner).order(:name).to_a
        calcs = properties.map { |p| RoiCalculator.new(p) }
        totals = PortfolioFinance.new(calcs).totals.map do |t|
          { currency: t.currency, properties: t.property_count, invested: num(t.invested), ttm_income: num(t.ttm_income),
            ttm_noi: num(t.ttm_noi), ttm_debt_service: num(t.ttm_debt_service), ttm_cashflow: num(t.ttm_cashflow),
            monthly_cashflow: num(t.monthly_cashflow), monthly_debt_service: num(t.monthly_debt_service),
            loan_balance: num(t.loan_balance), arrears: num(t.arrears), value: num(t.value), equity: num(t.equity_value),
            valued_properties: t.valued_count }
        end
        rows = calcs.map do |calc|
          { id: calc.property.id, name: calc.property.name, type: calc.property.property_type, currency: calc.currency,
            monthly_cashflow: num(calc.monthly_cashflow), current_value: num(calc.current_value), arrears: num(calc.arrears),
            net_yield_pct: pct(calc.net_yield) }
        end
        { totals_by_currency: totals, properties: rows }
      end

      tool "list_properties", "List properties", "Properties with type, address, purchase data and unit counts.", {} do |_args|
        {
          properties: Property.includes(:units).order(:name).map do |p|
            { id: p.id, name: p.name, type: p.property_type, address: [ p.address_line, p.postal_code, p.city ].compact_blank.join(", "),
              country: p.country, currency: p.currency, purchase_date: p.purchase_date, purchase_price: num(p.purchase_price),
              units: p.units.size, url: url("/properties/#{p.id}") }
          end
        }
      end

      tool "get_property", "Property details",
           "One property with units and current tenants, active leases, loans, valuation, owners and missing utility services.",
           { property_id: { type: "integer" } }, required: %w[property_id] do |args|
        property = find!(Property, int(args, "property_id", required: true))
        today = Date.current
        leases = property.leases.includes(:tenant, :unit).active_on(today).to_a
        coverage = UtilityCoverage.new(property)
        valuation = property.valuation_on(today)
        {
          id: property.id, name: property.name, type: property.property_type, country: property.country, currency: property.currency,
          address: [ property.address_line, property.postal_code, property.city ].compact_blank.join(", "),
          purchase_date: property.purchase_date, purchase_price: num(property.purchase_price),
          owners: property.current_owners_label, vat_recoverable: property.vat_recoverable?, notes: property.notes,
          current_value: valuation && { value: num(valuation.value), as_of: valuation.valued_on },
          units: property.units.order(:name).map do |u|
            { id: u.id, name: u.name, status: u.status, area_m2: num(u.area_m2), rooms: u.rooms,
              tenants: leases.select { |l| l.unit_id == u.id }.map { |l| l.tenant.name } }
          end,
          active_leases: leases.map { |l| lease_json(l, today) },
          loans: property.loans.includes(:lender).map do |loan|
            { id: loan.id, name: loan.name, lender: loan.lender&.name, principal: num(loan.principal),
              balance_estimate: num(loan.current_balance), monthly_payment: num(loan.current_payment),
              interest_rate_pct: num(loan.current_rate), fixation_until: loan.fixation_until, ends: loan.end_date }
          end,
          missing_utility_services: coverage.missing.map { |c| { service: c.service, unit: c.unit&.name } },
          url: url("/properties/#{property.id}")
        }
      end

      tool "property_finance", "Property finance and ROI",
           "Return figures for one property: yields, NOI, cashflow after loans, DSCR, value and appreciation, ROI to date and the yearly projection.",
           { property_id: { type: "integer" } }, required: %w[property_id] do |args|
        calc = RoiCalculator.new(find!(Property, int(args, "property_id", required: true)))
        finance_json(calc).merge(
          projection_source: { income: calc.income_source, expenses: calc.expenses_source },
          projection: calc.projection.map do |row|
            { year: row.number, income: num(row.income), expenses: num(row.expenses), net: num(row.net), value: num(row.value),
              debt_service: num(row.debt_service), cashflow: num(row.cashflow), loan_balance: num(row.loan_balance) }
          end,
          total_roi_pct: pct(calc.total_roi), annualized_roi_pct: pct(calc.annualized_roi)
        )
      end
    end
  end
end

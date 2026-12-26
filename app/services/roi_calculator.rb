# Actual and projected return figures for one property.
#
# Invested  = purchase price + construction invoices + capital-improvement expenses
# NOI       = income - operating expenses (capital improvements excluded)
# Utility costs come from utility contracts and bills, net of what tenants pay in advances.
# Loans: instalments come from the loan schedule; cashflow = net operating income - debt service.
# Rent income comes from lease charges (accrual: counted when due); other income is entered manually.
# Current value = latest property valuation; it is also where the projection of the value starts.
# Projection starts from your ROI assumptions, else from current leases, else from the last 12 months.
# Amounts include VAT, except for properties whose owners can reclaim VAT (then net of VAT).
class RoiCalculator
  YearRow = Struct.new(:number, :income, :expenses, :net, :cumulative, :value,
                       :debt_service, :cashflow, :cumulative_cashflow, :loan_balance, keyword_init: true)

  attr_reader :property, :today

  def initialize(property, today = Date.current)
    @property = property
    @today = today
  end

  def currency = property.currency
  def net_of_vat? = memo(:net_of_vat) { property.vat_recoverable? }
  def assumption = property.roi_assumption

  # --- Invested capital -----------------------------------------------------
  def purchase_price = property.purchase_price || 0

  def construction_cost
    memo(:construction_cost) { Invoice.joins(:project).where(projects: { property_id: property.id }).sum { |invoice| cost(invoice) } }
  end

  def capital_expenses
    memo(:capital_expenses) { property.expenses.where(category: "capital_improvement").sum { |expense| cost(expense) } }
  end

  def invested = purchase_price + construction_cost + capital_expenses

  # --- Actuals --------------------------------------------------------------
  def ttm_range = (today.prev_year + 1)..today

  def rent_charges = RentCharge.joins(:lease).where(leases: { property_id: property.id })

  def ttm_rent = memo(:ttm_rent) { rent_charges.where(due_on: ttm_range).sum(:rent_amount) }
  def ttm_income = memo(:ttm_income) { ttm_rent + property.incomes.where(received_on: ttm_range).sum(:amount) }

  # Rent that is past due and not yet paid (service-charge advances excluded from income, included here).
  def arrears
    memo(:arrears) { rent_charges.includes(:rent_payments).select { |c| c.status(today) == "overdue" }.sum(&:outstanding) }
  end

  # Yearly rent of the leases running today, straight from the contracts.
  def contracted_annual_rent
    memo(:contracted_annual_rent) { property.leases.active_on(today).sum { |lease| lease.rent_on(today) * 12 } }
  end

  def ttm_operating_expenses
    memo(:ttm_operating_expenses) { operating(property.expenses.where(incurred_on: ttm_range)) + utility_net_cost(ttm_range) }
  end

  def ttm_noi = ttm_income - ttm_operating_expenses

  def total_income
    memo(:total_income) { rent_charges.where("due_on <= ?", today).sum(:rent_amount) + property.incomes.sum(:amount) }
  end

  def total_operating_expenses
    memo(:total_operating_expenses) do
      contracts = property.utility_contracts
      start = contracts.loaded? ? contracts.map(&:start_date).min : contracts.minimum(:start_date)
      operating(property.expenses) + (start ? utility_net_cost(start..today) : 0)
    end
  end

  # --- Loans and cashflow ---------------------------------------------------
  def loans = @loans ||= property.loans.to_a
  def levered? = loans.any?
  def schedules = @schedules ||= loans.to_h { |loan| [ loan, loan.schedule ] }

  def ttm_debt_rows
    schedules.values.flat_map { |schedule| schedule.rows_between(ttm_range.begin, [ ttm_range.end, today ].min) }
  end

  def ttm_debt_service = ttm_debt_rows.sum(&:payment)
  def ttm_interest = ttm_debt_rows.sum(&:interest)
  def ttm_principal_repaid = ttm_debt_rows.sum(&:principal)

  # Instalments due per month right now (loans that are still being repaid).
  def monthly_debt_service = loans.sum(&:current_payment)
  def loan_balance = schedules.values.sum { |schedule| schedule.balance_on(today) }
  def loans_principal = loans.sum(&:principal)
  def equity_invested = [ invested - loans_principal, 0 ].max

  # Cashflow before tax and capital expenses: what is left after operating costs and the mortgage.
  def ttm_cashflow = ttm_noi - ttm_debt_service
  def monthly_cashflow = ttm_cashflow / 12
  def dscr = ratio(ttm_noi, ttm_debt_service)
  def cash_on_cash = ratio(ttm_cashflow, equity_invested)

  def gross_yield = ratio(ttm_income, invested)
  def net_yield = ratio(ttm_noi, invested)

  # --- Value and return to date ---------------------------------------------
  def valuation = @valuation ||= property.valuation_on(today)
  def current_value = valuation&.value
  def value_as_of = valuation&.valued_on
  def value_stale? = value_as_of.nil? || value_as_of < today.prev_year

  def appreciation
    current_value && property.purchase_price && (current_value - property.purchase_price)
  end

  def appreciation_pct = appreciation && ratio(appreciation, property.purchase_price)

  # Average yearly value growth since purchase (only meaningful after a year).
  def annualized_appreciation
    return nil unless current_value && property.purchase_price&.positive? && property.purchase_date && value_as_of

    years = (value_as_of - property.purchase_date).to_f / 365.25
    return nil if years < 1

    (current_value.to_f / property.purchase_price.to_f)**(1 / years) - 1
  end

  # Value gain (not realised until you sell) compared with everything put into the property.
  def unrealized_gain = current_value && (current_value - invested)

  def cumulative_noi = total_income - total_operating_expenses

  # Net income so far plus the value gain: what the property has earned you on paper.
  def total_return_to_date = unrealized_gain && (cumulative_noi + unrealized_gain)
  def roi_to_date = total_return_to_date && ratio(total_return_to_date, invested)

  def total_debt_service = schedules.values.sum { |schedule| schedule.rows.select { |row| row.paid_on <= today }.sum(&:payment) }
  def equity_now = current_value && (current_value - loan_balance)

  # What is left in your pocket if you sold at the current value (after selling costs and the loan).
  def net_sale_proceeds
    current_value && (current_value * (1 - (assumption&.selling_cost_pct || 0) / 100) - loan_balance)
  end

  # Gain on your own money so far: cashflow after loan payments plus the growth of your equity.
  def levered_gain_to_date
    return nil unless levered? && current_value

    cumulative_noi - total_debt_service + equity_now - equity_invested
  end

  def levered_roi_to_date = levered_gain_to_date && ratio(levered_gain_to_date, equity_invested)

  # --- Projection -----------------------------------------------------------
  def horizon = assumption&.horizon_years || 10
  def base_income = assumption&.expected_annual_income || (contracted_annual_rent.positive? ? contracted_annual_rent : ttm_income)
  def base_expenses = assumption&.expected_annual_expenses || ttm_operating_expenses
  def start_value = current_value || invested
  def income_source
    return :assumption if assumption&.expected_annual_income
    contracted_annual_rent.positive? ? :contracts : :actuals
  end
  def expenses_source = assumption&.expected_annual_expenses ? :assumption : :actuals

  def projection
    @projection ||= begin
      cumulative = 0.0
      cumulative_cashflow = 0.0
      (1..horizon).map do |year|
        income = base_income.to_f * growth(:rent_growth_pct, year - 1)
        expenses = base_expenses.to_f * growth(:expense_growth_pct, year - 1)
        cumulative += income - expenses
        row = YearRow.new(number: year, income: income, expenses: expenses, net: income - expenses,
                          cumulative: cumulative, value: start_value.to_f * growth(:appreciation_pct, year))
        if levered?
          row.debt_service = debt_service_in_year(year)
          row.cashflow = row.net - row.debt_service
          cumulative_cashflow += row.cashflow
          row.cumulative_cashflow = cumulative_cashflow
          row.loan_balance = loan_balance_after_year(year)
        end
        row
      end
    end
  end

  def exit_value
    projection.last.value * (1 - (assumption&.selling_cost_pct || 0).to_f / 100)
  end

  def cumulative_net = projection.last.cumulative
  def total_gain = cumulative_net + exit_value - invested.to_f
  def total_roi = invested.to_f.positive? ? total_gain / invested.to_f : nil

  def annualized_roi
    return nil unless total_roi && total_roi > -1

    (1 + total_roi)**(1.0 / horizon) - 1
  end

  # --- Return on your own money (after the loan) ----------------------------
  def levered_total_gain
    last = projection.last
    last.cumulative_cashflow + exit_value - last.loan_balance - equity_invested
  end

  def levered_roi = levered? ? ratio(levered_total_gain, equity_invested) : nil

  def levered_annualized_roi
    return nil unless levered_roi && levered_roi > -1

    (1 + levered_roi)**(1.0 / horizon) - 1
  end

  # First year in which cumulative net income covers the amount invested (nil if beyond the horizon).
  def payback_year = projection.find { |row| row.cumulative >= invested.to_f }&.number

  def projectable? = invested.to_f.positive? && (base_income.to_f.positive? || base_expenses.to_f.positive?)

  private

  # Amount to use for a record: excluding VAT when the VAT is recoverable.
  def cost(record) = net_of_vat? ? record.net_amount : record.amount

  # Utilities after tenants' service-charge advances (0 when no utility contracts are tracked).
  def utility_net_cost(range)
    memo([ :utility_net_cost, range ]) do
      overview = UtilityOverview.new(property, range)
      overview.any? ? overview.net_owner_cost : 0
    end
  end

  # Each figure is queried once per calculator: one page asks for the same total many times.
  def memo(key)
    @memo ||= {}
    @memo.fetch(key) { @memo[key] = yield }
  end

  def operating(scope) = scope.reject(&:capital?).sum { |expense| cost(expense) }

  # Projection year n covers the 12 months starting n-1 years after next month.
  def year_window(year)
    first = today.beginning_of_month.next_month.next_month(12 * (year - 1))
    first..first.next_month(11)
  end

  def debt_service_in_year(year)
    window = year_window(year)
    schedules.values.sum { |schedule| schedule.rows.select { |row| window.cover?(row.month) }.sum(&:payment) }.to_f
  end

  def loan_balance_after_year(year)
    last_month = year_window(year).end
    schedules.values.sum { |schedule| schedule.balance_after_month(last_month) }.to_f
  end

  def growth(attribute, years)
    rate = (assumption&.public_send(attribute) || 0).to_f
    (1 + rate / 100)**years
  end

  def ratio(part, whole) = whole.to_f.positive? ? part.to_f / whole.to_f : nil
end

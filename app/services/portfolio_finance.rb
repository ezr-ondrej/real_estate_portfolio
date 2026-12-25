# Portfolio-wide totals (per currency) from the per-property calculators.
class PortfolioFinance
  Totals = Struct.new(:currency, :invested, :ttm_income, :ttm_noi, :ttm_debt_service, :ttm_cashflow,
                      :monthly_debt_service, :loan_balance, :arrears,
                      :value, :equity_value, :valued_count, :property_count, keyword_init: true) do
    def monthly_cashflow = ttm_cashflow / 12
  end

  def initialize(calculators)
    @calculators = calculators
  end

  def valued(calcs) = calcs.select(&:current_value)

  def totals
    @calculators.group_by(&:currency).map do |currency, calcs|
      Totals.new(
        currency: currency,
        invested: calcs.sum(&:invested), ttm_income: calcs.sum(&:ttm_income), ttm_noi: calcs.sum(&:ttm_noi),
        ttm_debt_service: calcs.sum(&:ttm_debt_service), ttm_cashflow: calcs.sum(&:ttm_cashflow),
        monthly_debt_service: calcs.sum(&:monthly_debt_service), loan_balance: calcs.sum(&:loan_balance),
        arrears: calcs.sum(&:arrears),
        value: valued(calcs).sum(&:current_value), equity_value: valued(calcs).sum(&:equity_now),
        valued_count: valued(calcs).size, property_count: calcs.size
      )
    end
  end
end

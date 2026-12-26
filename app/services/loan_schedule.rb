# Month-by-month estimate of a loan: instalment, interest, principal and balance.
#
# The first instalment is due the month after the start date. Interest each month is
# balance x yearly rate / 12. The estimate is corrected whenever a confirmed balance is entered
# (the confirmed month's balance is replaced by the real one). Instalments stop when the balance
# reaches zero or after the final maturity month (a remaining balance then stays outstanding).
class LoanSchedule
  Row = Struct.new(:month, :paid_on, :rate, :payment, :interest, :principal, :balance, keyword_init: true)

  MAX_MONTHS = 600

  def initialize(loan)
    @loan = loan
    @terms = loan.terms.order(:effective_on).to_a # loaded once, not per month
  end

  def rows
    @rows ||= build
  end

  # Balance after all instalments paid on or before `date`.
  def balance_on(date)
    return 0 if date < @loan.start_date

    paid = rows.select { |row| row.paid_on <= date }.last
    paid ? paid.balance : @loan.principal
  end

  # Balance after the instalment of the given month (month = first day of month).
  def balance_after_month(month)
    paid = rows.select { |row| row.month <= month }.last
    return paid.balance if paid

    month >= @loan.start_date.beginning_of_month ? @loan.principal : 0
  end

  def rows_between(from, to) = rows.select { |row| row.paid_on >= from && row.paid_on <= to }

  private

  def terms_for(month)
    term = @terms.select { |t| t.effective_on <= month }.last
    term ? { rate: term.interest_rate, payment: term.monthly_payment } : { rate: @loan.interest_rate, payment: @loan.monthly_payment }
  end

  def build
    balance = @loan.principal.to_d
    month = @loan.start_date.beginning_of_month.next_month
    last_month = @loan.end_date&.beginning_of_month
    confirmed_month = @loan.balance_confirmed_on&.beginning_of_month
    result = []

    MAX_MONTHS.times do
      break if balance <= 0.005
      break if last_month && month > last_month

      terms = terms_for(month)
      interest = (balance * terms[:rate] / 100 / 12).round(2)
      payment = [ terms[:payment], balance + interest ].min
      principal = payment - interest
      balance = (balance - principal).round(2)
      balance = @loan.balance_confirmed.to_d if confirmed_month && month == confirmed_month

      result << Row.new(month: month, paid_on: Date.new(month.year, month.month, @loan.payment_day),
                        rate: terms[:rate], payment: payment, interest: interest, principal: principal, balance: balance)
      month = month.next_month
    end
    result
  end
end

# Advances paid and real cost of one utility contract over a date range.
#
# Real cost uses the supplier's bills where they exist (spread evenly over the bill's days).
# Days not yet covered by a bill are ESTIMATED with the monthly advance, so the figure is
# usable before the yearly bill arrives. Partial months at the start/end of the contract
# or range are pro-rated by days.
class UtilityCosts
  Result = Struct.new(:advances, :cost, :estimated_days, keyword_init: true) do
    def estimated? = estimated_days.positive?
    def difference = advances - cost # positive: advances exceed the real cost
  end

  def initialize(contract)
    @contract = contract
  end

  def between(from, to)
    advances = BigDecimal(0)
    cost = BigDecimal(0)
    estimated_days = 0

    month = from.beginning_of_month
    while month <= to
      active = overlap(month, month.end_of_month, from, to)
      active &&= overlap(active.begin, active.end, @contract.start_date, @contract.end_date)
      if active
        days_in_month = month.end_of_month.day
        days = (active.end - active.begin).to_i + 1
        advance = @contract.advance_on(month)

        billed_days = 0
        billed_cost = BigDecimal(0)
        bills.each do |bill|
          shared = overlap(active.begin, active.end, bill.period_start, bill.period_end)
          next unless shared

          shared_days = (shared.end - shared.begin).to_i + 1
          billed_days += shared_days
          billed_cost += bill.amount * shared_days / bill.days
        end
        billed_days = [ billed_days, days ].min

        advances += advance * days / days_in_month
        cost += billed_cost + advance * (days - billed_days) / days_in_month
        estimated_days += days - billed_days
      end
      month = month.next_month
    end

    Result.new(advances: advances, cost: cost, estimated_days: estimated_days)
  end

  private

  def bills = @bills ||= @contract.bills.to_a

  # Intersection of two date ranges (end nil = open-ended), or nil.
  def overlap(start_a, end_a, start_b, end_b)
    start = [ start_a, start_b ].max
    finish = [ end_a, end_b ].compact.min
    start <= finish ? (start..finish) : nil
  end
end

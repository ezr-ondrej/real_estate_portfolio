# Creates and keeps up to date one RentCharge per lease and month, from the lease terms.
# Months that already have payments are never rewritten. Safe to run repeatedly.
class RentChargeGenerator
  # Brings every lease up to date. Lease, adjustment and advance changes already sync their own lease,
  # so on page loads only leases whose number of charges no longer matches their months (a new month
  # began, the lease ended earlier) need work: two queries when nothing changed. `force` syncs everything.
  def self.sync_all(through = Date.current, force: false)
    counts = RentCharge.group(:lease_id).count
    Lease.find_each do |lease|
      sync(lease, through) if force || new(lease, through).out_of_date?(counts[lease.id].to_i)
    end
  end

  def self.sync(lease, through = Date.current)
    new(lease, through).sync
  end

  def initialize(lease, through)
    @lease = lease
    @through = through
  end

  def out_of_date?(existing_charges) = @lease.start_date.present? && existing_charges != periods.size

  def sync
    return unless @lease.persisted? && @lease.start_date

    apply_fixed_indexation
    periods.each { |period| upsert(period) }
    remove_stale
    PaymentMatcher.allocate_pending(@lease)
  end

  private

  def first_period = @lease.start_date.beginning_of_month
  def last_period = [ @lease.end_date, @through ].compact.min.beginning_of_month

  def periods
    result = []
    period = first_period
    while period <= last_period
      result << period
      period = period.next_month
    end
    result
  end

  def upsert(period)
    charge = @lease.rent_charges.find_or_initialize_by(period_on: period)
    return if charge.persisted? && charge.rent_payments.exists?

    month_end = period.end_of_month
    from = [ @lease.start_date, period ].max
    to = [ @lease.end_date || month_end, month_end ].min
    factor = BigDecimal((to - from).to_i + 1) / month_end.day # pro-rata for partial months

    charge.rent_amount = (@lease.rent_on(period) * factor).round(2)
    charge.service_amount = (@lease.service_amount_on(period) * factor).round(2)
    charge.due_on = Date.new(period.year, period.month, [ @lease.due_day, month_end.day ].min)
    charge.save! if charge.new_record? || charge.changed?
  end

  def remove_stale
    @lease.rent_charges.includes(:rent_payments).each do |charge|
      next if (first_period..last_period).cover?(charge.period_on)

      charge.destroy if charge.rent_payments.empty?
    end
  end

  # For leases with a fixed yearly percentage, create the rent adjustments that are due.
  def apply_fixed_indexation
    return unless @lease.indexation_type == "fixed_percent" && @lease.indexation_percent

    date = @lease.first_indexation_date
    while date && date <= last_period
      unless @lease.rent_adjustments.exists?(effective_on: date)
        adjustment = @lease.rent_adjustments.new(
          effective_on: date, reason: "indexation_fixed",
          monthly_rent: (@lease.rent_on(date.prev_month) * (1 + @lease.indexation_percent / 100)).round(2)
        )
        adjustment.skip_sync = true
        adjustment.save!
      end
      date = date.next_year
    end
  end
end

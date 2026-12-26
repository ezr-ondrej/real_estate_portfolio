# Matches incoming bank transactions to leases (variable symbol first, then the
# tenant's account number) and applies the money to the oldest unpaid charges.
class PaymentMatcher
  def self.call(transaction)
    return unless transaction.credit? && transaction.status != "ignored"

    lease = transaction.matched_lease || find_lease(transaction)
    if lease
      transaction.update!(matched_lease: lease, status: "matched")
      allocate(transaction)
    else
      transaction.update!(status: "unmatched")
    end
  end

  # Variable symbol first, then the payer's account(s), then the payer's name.
  # Each step only counts when it identifies exactly one lease.
  def self.find_lease(transaction)
    leases = Lease.includes(:tenant).to_a
    by_symbol(leases, transaction) || by_account(leases, transaction) || by_name(leases, transaction)
  end

  def self.by_symbol(leases, transaction)
    return nil if transaction.variable_symbol.blank?

    unique(leases.select { |l| l.variable_symbol && normalize_symbol(l.variable_symbol) == normalize_symbol(transaction.variable_symbol) })
  end

  def self.by_account(leases, transaction)
    return nil if transaction.counterparty_account.blank?

    account = normalize_account(transaction.counterparty_account)
    unique(leases.select { |l| l.payer_accounts.any? { |a| normalize_account(a) == account } })
  end

  def self.by_name(leases, transaction)
    return nil if transaction.counterparty_name.blank?

    name = normalize_name(transaction.counterparty_name)
    candidates = leases.select { |l| normalize_name(l.tenant.name) == name }
    candidates = candidates.select { |l| l.active?(transaction.booked_on) } if candidates.size > 1
    unique(candidates)
  end

  def self.unique(list) = list.size == 1 ? list.first : nil

  # Applies the not-yet-allocated part of a transaction to the lease's oldest unpaid charges.
  def self.allocate(transaction)
    lease = transaction.matched_lease
    return unless lease && !transaction.manual_pairing

    remaining = transaction.amount - transaction.rent_payments.reload.sum(:amount)
    lease.rent_charges.includes(:rent_payments).order(:period_on).each do |charge|
      break unless remaining.positive?

      due = charge.outstanding
      next unless due.positive?

      amount = [ due, remaining ].min
      RentPayment.create!(rent_charge: charge, bank_transaction: transaction, paid_on: transaction.booked_on,
                          amount: amount, source: "bank")
      remaining -= amount
    end
    transaction.rent_payments.reset # payments were created behind the association's back
  end

  # Money that arrived before the charge existed (e.g. paid in advance) is applied once the charge appears.
  def self.allocate_pending(lease)
    BankTransaction.where(matched_lease_id: lease.id, status: "matched", manual_pairing: false).find_each do |transaction|
      allocate(transaction) if transaction.unallocated.positive?
    end
  end

  def self.normalize_symbol(value) = value.to_s.strip.sub(/\A0+/, "")
  # "Novák Jan" and "jan novak" are the same name.
  def self.normalize_name(value) = value.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase.scan(/[a-z0-9]+/).sort.join(" ")
  def self.normalize_account(value) = value.to_s.delete(" ").sub(/\A0+/, "")
end

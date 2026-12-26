# Manual pairing of a bank transaction with rent charges, chosen by a person:
# one payment can be split over several charges, and one charge can be paid by
# several payments. Also used when the payer used a wrong or missing identifier.
class PaymentPairing
  class Error < StandardError
    attr_reader :code

    def initialize(code)
      @code = code
      super(code.to_s)
    end
  end

  # amounts: { RentCharge => amount }
  def self.pair(transaction:, lease:, amounts:, remember_account: false)
    transaction.rent_payments.reset # never trust a cached list of payments
    raise Error, :not_credit unless transaction.credit?
    raise Error, :ignored if transaction.status == "ignored"
    if transaction.matched_lease_id && transaction.matched_lease_id != lease.id && transaction.rent_payments.exists?
      raise Error, :paired_elsewhere
    end

    amounts = amounts.transform_values { |value| to_decimal(value) }.select { |_, value| value&.positive? }
    raise Error, :nothing_to_pair if amounts.empty?
    raise Error, :exceeds_transaction if amounts.values.sum > transaction.unallocated

    BankTransaction.transaction do
      amounts.each do |charge, amount|
        raise Error, :wrong_lease unless charge.lease_id == lease.id
        outstanding = charge.total - charge.rent_payments.reload.sum(&:amount)
        raise Error, :exceeds_charge if amount > outstanding

        RentPayment.create!(rent_charge: charge, bank_transaction: transaction, paid_on: transaction.booked_on,
                            amount: amount, source: "bank")
      end
      transaction.update!(matched_lease: lease, status: "matched", manual_pairing: true)
      remember(transaction, lease) if remember_account
    end
    transaction.rent_payments.reset
  end

  # Releases all money of a transaction so it can be paired again (e.g. wrong lease).
  def self.unpair(transaction)
    BankTransaction.transaction do
      transaction.rent_payments.reload.destroy_all
      transaction.reload # destroying payments flags the row as hand-edited; the update below clears that
      transaction.update!(matched_lease: nil, status: "unmatched", manual_pairing: false)
    end
  end

  # Remembers the payer's account on the lease so the next payment pairs automatically.
  def self.remember(transaction, lease)
    account = transaction.counterparty_account.to_s.strip
    return if account.blank?
    return if lease.payer_accounts.map { |a| PaymentMatcher.normalize_account(a) }.include?(PaymentMatcher.normalize_account(account))

    lease.update!(tenant_account: (lease.payer_accounts + [ account ]).join(", "))
  end

  def self.to_decimal(value)
    return value if value.is_a?(BigDecimal)

    text = value.to_s.gsub(/[[:space:]]/, "").tr(",", ".")
    text.empty? ? nil : BigDecimal(text)
  rescue ArgumentError
    raise Error, :invalid_amount
  end
end

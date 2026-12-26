require "test_helper"

class PairingTest < ActiveSupport::TestCase
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    property = Property.create!(name: "Main St 5")
    @tenant = Party.create!(name: "Jan Novák", roles: [ "tenant" ])
    @lease = Lease.create!(property: property, tenant: @tenant, start_date: Date.new(2026, 1, 1),
                           monthly_rent: 20_000, service_charges: 3_000, due_day: 5, variable_symbol: "555")
    RentChargeGenerator.sync(@lease, Date.new(2026, 3, 20))
    @jan, @feb, @mar = @lease.rent_charges.order(:period_on).to_a
  end

  def txn(id, amount, attrs = {})
    BankTransaction.create!({ external_id: id, booked_on: Date.new(2026, 3, 6), amount: amount }.merge(attrs))
  end

  test "several automatic payments with the same symbol fill one month" do
    PaymentMatcher.call(txn("a", 10_000, variable_symbol: "555"))
    PaymentMatcher.call(txn("b", 8_000, variable_symbol: "555"))
    PaymentMatcher.call(txn("c", 5_000, variable_symbol: "555"))
    assert_equal 3, @jan.rent_payments.count
    assert_equal 23_000, @jan.reload.paid_total
    assert_equal "paid", @jan.status(Date.new(2026, 3, 20))
  end

  test "payments with a wrong symbol can be paired by hand to a chosen month, not the oldest" do
    t = txn("w", 23_000, variable_symbol: "999", counterparty_account: "42/0300")
    PaymentMatcher.call(t)
    assert_equal "unmatched", t.reload.status

    PaymentPairing.pair(transaction: t, lease: @lease, amounts: { @mar => 23_000 })
    assert_equal "matched", t.reload.status
    assert_equal 23_000, @mar.reload.paid_total
    assert_equal 0, @jan.reload.paid_total
  end

  test "one payment can be split over several months" do
    t = txn("s", 30_000, variable_symbol: "999")
    PaymentPairing.pair(transaction: t, lease: @lease, amounts: { @jan => 23_000, @feb => "7000,00" })
    assert_equal 23_000, @jan.reload.paid_total
    assert_equal 7_000, @feb.reload.paid_total
    assert_equal 0, t.reload.unallocated
  end

  test "several unmatched payments can be paired to the same month" do
    PaymentPairing.pair(transaction: txn("p1", 12_000), lease: @lease, amounts: { @jan => 12_000 })
    PaymentPairing.pair(transaction: txn("p2", 11_000), lease: @lease, amounts: { @jan => 11_000 })
    assert_equal 2, @jan.rent_payments.count
    assert_equal "paid", @jan.reload.status(Date.new(2026, 3, 20))
  end

  test "amounts above the charge or above the payment are refused" do
    t = txn("e", 10_000)
    assert_raises(PaymentPairing::Error) { PaymentPairing.pair(transaction: t, lease: @lease, amounts: { @jan => 24_000 }) }
    assert_raises(PaymentPairing::Error) { PaymentPairing.pair(transaction: t, lease: @lease, amounts: { @jan => 6_000, @feb => 6_000 }) }
    assert_equal 0, t.reload.allocated_total
  end

  test "remembering the account makes the next payment pair automatically" do
    t = txn("r1", 23_000, variable_symbol: "000", counterparty_account: "42/0300")
    PaymentPairing.pair(transaction: t, lease: @lease, amounts: { @jan => 23_000 }, remember_account: true)
    assert_equal [ "42/0300" ], @lease.reload.payer_accounts

    next_payment = txn("r2", 23_000, variable_symbol: "wrong", counterparty_account: "0042/0300")
    PaymentMatcher.call(next_payment)
    assert_equal "matched", next_payment.reload.status
    assert_equal 23_000, @feb.reload.paid_total
  end

  test "payer name is used as a last resort when it identifies one lease" do
    t = txn("n", 23_000, counterparty_name: "NOVAK JAN")
    PaymentMatcher.call(t)
    assert_equal @lease, t.reload.matched_lease
  end

  test "unpairing releases the money and manual pairings are not re-allocated automatically" do
    t = txn("u", 23_000, variable_symbol: "555")
    PaymentMatcher.call(t)
    assert_equal 23_000, @jan.reload.paid_total

    PaymentPairing.unpair(t)
    assert_equal 0, @jan.reload.paid_total
    assert_equal "unmatched", t.reload.status

    PaymentPairing.pair(transaction: t, lease: @lease, amounts: { @feb => 23_000 })
    RentChargeGenerator.sync(@lease, Date.new(2026, 3, 25)) # would re-allocate oldest-first if not manual
    assert_equal 0, @jan.reload.paid_total
    assert_equal 23_000, @feb.reload.paid_total
  end

  test "removing one allocation by hand keeps the transaction out of automatic allocation" do
    t = txn("m", 23_000, variable_symbol: "555")
    PaymentMatcher.call(t)
    t.rent_payments.first.destroy
    assert t.reload.manual_pairing
    RentChargeGenerator.sync(@lease, Date.new(2026, 3, 25))
    assert_equal 23_000, t.reload.unallocated
  end

  test "a payment paired to one lease cannot be silently moved to another" do
    other_property = Property.create!(name: "Other")
    other = Lease.create!(property: other_property, tenant: @tenant, start_date: Date.new(2026, 1, 1),
                          monthly_rent: 1_000, due_day: 5)
    RentChargeGenerator.sync(other, Date.new(2026, 3, 20))
    t = txn("x", 5_000)
    PaymentPairing.pair(transaction: t, lease: @lease, amounts: { @jan => 5_000 })
    assert_raises(PaymentPairing::Error) do
      PaymentPairing.pair(transaction: t, lease: other, amounts: { other.rent_charges.first => 1_000 })
    end
  end

  test "pairing candidates are grouped: month before or of due date, following month, rest" do
    # @mar is due 2026-03-05
    feb_payment = txn("g1", 1_000, booked_on: Date.new(2026, 2, 20))
    due_month = txn("g2", 1_000, booked_on: Date.new(2026, 3, 2))
    following = txn("g3", 1_000, booked_on: Date.new(2026, 4, 3))
    old = txn("g4", 1_000, booked_on: Date.new(2025, 11, 3))
    late = txn("g5", 1_000, booked_on: Date.new(2026, 6, 1))

    groups = @mar.group_candidates([ late, following, due_month, old, feb_payment ])
    assert_equal %i[near following rest], groups.keys
    assert_equal [ feb_payment, due_month ], groups[:near]
    assert_equal [ following ], groups[:following]
    assert_equal [ late, old ], groups[:rest] # newest first
  end

  test "unpair clears the manual flag so the payment can be matched automatically again" do
    t = txn("f", 23_000, variable_symbol: "555")
    PaymentMatcher.call(t)
    PaymentPairing.unpair(t)
    assert_not t.reload.manual_pairing
    PaymentMatcher.call(t)
    assert_equal 23_000, @jan.reload.paid_total
  end
end

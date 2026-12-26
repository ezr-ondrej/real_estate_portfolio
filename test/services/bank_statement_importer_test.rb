require "test_helper"

# NOTE: the column layout below is an assumption about the Air Bank export, not a real sample.
class BankStatementImporterTest < ActiveSupport::TestCase
  CSV_TEXT = <<~CSV
    Datum provedení;Směr úhrady;Měna účtu;Částka v měně účtu;Název protistrany;Číslo účtu protistrany;Variabilní symbol;Zpráva pro příjemce
    05.03.2026;Příchozí;CZK;23 000,00;Jan Novák;1234567/0800;12345;Nájem březen
    06.03.2026;Odchozí;CZK;1 500,00;Dodavatel;7654321/0100;;Faktura
    07.03.2026;Příchozí;CZK;5 000,50;Neznámý;111/0300;999;
  CSV

  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    property = Property.create!(name: "Main St 5")
    tenant = Party.create!(name: "Jan Novák", roles: [ "tenant" ])
    @lease = Lease.create!(property: property, tenant: tenant, start_date: Date.new(2026, 3, 1),
                           monthly_rent: 20_000, service_charges: 3_000, due_day: 5, variable_symbol: "12345")
    RentChargeGenerator.sync(@lease, Date.new(2026, 3, 20))
  end

  test "imports incoming payments, skips outgoing and matches to the lease" do
    result = BankStatementImporter.new(CSV_TEXT).call
    assert result.ok?
    assert_equal [ 2, 1, 1, 1 ], [ result.created, result.outgoing, result.matched, result.unmatched ]
    paid = RentCharge.find_by(lease: @lease, period_on: Date.new(2026, 3, 1))
    assert_equal 23_000, paid.paid_total
    assert_equal "paid", paid.status(Date.new(2026, 3, 20))
    assert_equal BigDecimal("5000.50"), BankTransaction.find_by(variable_symbol: "999").amount
  end

  test "importing the same file twice creates nothing new" do
    BankStatementImporter.new(CSV_TEXT).call
    again = BankStatementImporter.new(CSV_TEXT).call
    assert_equal 0, again.created
    assert_equal 2, again.existing
    assert_equal 2, BankTransaction.count
  end

  test "reports missing columns together with the headers that were found" do
    result = BankStatementImporter.new("Foo;Bar\n1;2\n").call
    assert_not result.ok?
    assert_equal %i[date amount], result.missing
    assert_equal %w[Foo Bar], result.headers
  end

  test "reads Windows-1250 files with comma separators and signed amounts" do
    csv = "Datum;Částka;Variabilní symbol\n05.03.2026;23000.00;12345\n06.03.2026;-100.00;\n".encode("Windows-1250")
    result = BankStatementImporter.new(csv).call
    assert_equal 1, result.created
    assert_equal 1, result.outgoing
  end
end

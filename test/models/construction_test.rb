require "test_helper"

class ConstructionTest < ActiveSupport::TestCase
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs",
                    data: { "vat_rates" => { "standard" => 21, "reduced" => 12 } })
    @property = Property.create!(name: "Main St 5")
    @project = Project.create!(property: @property, name: "Kitchen renovation")
    @contractor = Party.create!(name: "Builder s.r.o.", kind: "company", roles: [ "contractor" ])
    @line = BudgetLine.create!(project: @project, category: "kitchen", planned_amount: 100_000)
  end

  test "project uses the property's currency and the ruleset VAT rate" do
    assert_equal "CZK", @project.currency
    assert_equal 21, @project.default_vat_rate
  end

  test "VAT part is derived from the gross amount" do
    quote = Quote.create!(project: @project, contractor: @contractor, amount: 121_000, vat_rate: 21)
    assert_equal 21_000, quote.vat_amount
    assert_equal 100_000, quote.net_amount
  end

  test "invoice status follows payments, retention and due date" do
    invoice = Invoice.create!(project: @project, budget_line: @line, contractor: @contractor,
                              invoice_number: "2026-001", amount: 50_000, retention_amount: 5_000,
                              due_date: Date.current + 10)
    assert_equal "unpaid", invoice.payment_status
    assert_equal 45_000, invoice.payable_now

    Payment.create!(invoice: invoice, paid_on: Date.current, amount: 20_000)
    assert_equal "partial", invoice.reload.payment_status

    Payment.create!(invoice: invoice, paid_on: Date.current, amount: 25_000)
    assert_equal "retention_held", invoice.reload.payment_status

    Payment.create!(invoice: invoice, paid_on: Date.current, amount: 5_000)
    assert_equal "paid", invoice.reload.payment_status
  end

  test "overdue invoices are flagged" do
    invoice = Invoice.create!(project: @project, contractor: @contractor, invoice_number: "X1",
                              amount: 1_000, due_date: Date.current - 1)
    assert_equal "overdue", invoice.payment_status
  end

  test "payments cannot exceed the invoice amount" do
    invoice = Invoice.create!(project: @project, contractor: @contractor, invoice_number: "X2", amount: 1_000)
    payment = Payment.new(invoice: invoice, paid_on: Date.current, amount: 1_500)
    assert_not payment.valid?
  end

  test "budget rows add up planned, accepted quotes, invoiced and paid" do
    Quote.create!(project: @project, budget_line: @line, contractor: @contractor, amount: 90_000, status: "accepted")
    invoice = Invoice.create!(project: @project, budget_line: @line, contractor: @contractor,
                              invoice_number: "X3", amount: 40_000)
    Payment.create!(invoice: invoice, paid_on: Date.current, amount: 10_000)

    row = @project.budget_rows.first
    assert_equal [ 100_000, 90_000, 40_000, 10_000 ], [ row.planned, row.quoted, row.invoiced, row.paid ]
    assert_equal 60_000, @project.remaining_budget
    assert_not @project.over_budget?
  end

  test "a quote cannot point at another project's budget line" do
    other = Project.create!(property: @property, name: "Roof")
    quote = Quote.new(project: other, budget_line: @line, contractor: @contractor, amount: 1)
    assert_not quote.valid?
  end

  test "milestone lateness" do
    late = Milestone.new(project: @project, name: "Plumbing", planned_end: Date.current - 3, status: "in_progress")
    assert late.late?
    done_on_time = Milestone.new(project: @project, name: "Demo", planned_end: Date.current - 3,
                                 actual_end: Date.current - 4, status: "done")
    assert_not done_on_time.late?
  end
end

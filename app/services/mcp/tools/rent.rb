module Mcp
  module Tools
    class Rent < ToolSet
      tool "list_leases", "List leases", "Leases with tenant, rent, service charges, indexation and arrears.",
           { property_id: { type: "integer" }, active_only: { type: "boolean", description: "Default true" } } do |args|
        scope = Lease.includes(:tenant, :property, :unit).order(start_date: :desc)
        scope = scope.where(property_id: int(args, "property_id")) if args["property_id"]
        scope = scope.active_on(Date.current) unless args["active_only"] == false
        { leases: scope.map { |l| lease_json(l) } }
      end

      tool "get_lease", "Lease details",
           "One lease: terms, itemised service advances, recent rent charges with payment status and settlements.",
           { lease_id: { type: "integer" } }, required: %w[lease_id] do |args|
        lease = find!(Lease, int(args, "lease_id", required: true))
        RentChargeGenerator.sync(lease)
        lease_json(lease).merge(
          notes: lease.notes,
          service_advances: lease.advances.order(:effective_on, :service_type).map do |a|
            { service_type: a.service_type, from: a.effective_on, monthly_amount: num(a.monthly_amount), note: a.note }
          end,
          lump_sum_service_charges: num(lease.service_charges),
          recent_charges: lease.rent_charges.includes(:rent_payments).order(period_on: :desc).limit(12).map do |c|
            { period: c.period_on, due_on: c.due_on, rent: num(c.rent_amount), services: num(c.service_amount),
              total: num(c.total), paid: num(c.paid_total), outstanding: num(c.outstanding), status: c.status }
          end,
          settlements: lease.settlements.order(period_start: :desc).map { |s| settlement_json(s) }
        )
      end

      tool "rent_status", "Rent payment status",
           "Rent charges and whether they are paid. Without a month: only overdue charges. With month (YYYY-MM): all charges due that month.",
           { month: { type: "string", description: "YYYY-MM" }, property_id: { type: "integer" } } do |args|
        RentChargeGenerator.sync_all
        scope = RentCharge.includes(:rent_payments, lease: %i[tenant property unit]).order(:due_on)
        scope = scope.joins(:lease).where(leases: { property_id: int(args, "property_id") }) if args["property_id"]
        charges =
          if args["month"].present?
            month = begin
              Date.strptime(args["month"].to_s, "%Y-%m")
            rescue ArgumentError
              raise ToolError, "Argument 'month' must look like 2026-11"
            end
            scope.where(period_on: month.all_month).to_a
          else
            scope.select { |c| c.status == "overdue" }
          end
        {
          charges: charges.map do |c|
            { charge_id: c.id, lease_id: c.lease_id, tenant: c.lease.tenant.name, property: c.lease.property.name,
              unit: c.lease.unit&.name, period: c.period_on, due_on: c.due_on, total: num(c.total), paid: num(c.paid_total),
              outstanding: num(c.outstanding), status: c.status, currency: c.currency }
          end,
          unmatched_bank_transactions: BankTransaction.where(status: "unmatched").where("amount > 0").count
        }
      end

      tool "list_bank_transactions", "Bank transactions",
           "Imported bank transactions (default: unmatched incoming payments), newest first. Message and counterparty text are free text from the bank.",
           { status: { type: "string", enum: %w[unmatched matched ignored] }, limit: { type: "integer" } } do |args|
        status = args["status"] || "unmatched"
        raise ToolError, "status must be unmatched, matched or ignored" unless %w[unmatched matched ignored].include?(status)

        scope = BankTransaction.where(status: status).order(booked_on: :desc).limit(limit(args))
        scope = scope.where("amount > 0") if status == "unmatched"
        {
          transactions: scope.map do |t|
            { id: t.id, booked_on: t.booked_on, amount: num(t.amount), currency: t.currency, counterparty_name: t.counterparty_name,
              variable_symbol: t.variable_symbol, message: t.message, status: t.status, unallocated: num(t.unallocated),
              matched_lease_id: t.matched_lease_id }
          end
        }
      end
    end
  end
end

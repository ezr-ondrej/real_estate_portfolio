module Mcp
  module Tools
    class Utilities < ToolSet
      tool "utility_coverage", "Utility coverage",
           "Which required services (electricity, waste, water and sewage, gas) have a contract, are handled by the tenant, are not applicable, or are MISSING - per property and unit.",
           { property_id: { type: "integer", description: "Optional; default all properties" } } do |args|
        scope = Property.order(:name)
        scope = scope.where(id: int(args, "property_id")) if args["property_id"]
        coverages = UtilityCoverage.with_preloads(scope).map { |p| UtilityCoverage.new(p) }
        {
          properties: coverages.map do |cov|
            { property: property_ref(cov.property), complete: cov.complete?,
              missing: cov.missing.map { |c| { service: c.service, unit: c.unit&.name } },
              grid: cov.cells.map do |c|
                { service: c.service, unit: c.unit&.name, status: c.status,
                  contract_id: (c.record.id if c.status == :contract), supplier: (c.record.supplier&.name if c.status == :contract) }
              end }
          end
        }
      end

      tool "list_utility_contracts", "List utility contracts",
           "Supply contracts in your name with current advance, whether they are passed on to tenants, last billed date and whether a yearly bill is overdue.",
           { property_id: { type: "integer" } } do |args|
        scope = UtilityContract.includes(:property, :unit, :supplier, :bills, :advance_changes).order(:property_id, :service_type)
        scope = scope.where(property_id: int(args, "property_id")) if args["property_id"]
        { contracts: scope.map { |c| contract_json(c) } }
      end

      tool "utility_costs", "Utility costs for a year",
           "Per property for a calendar year: advances you paid, real cost (supplier bills, estimated where not billed yet), tenant advances charged, issued settlement corrections and your net cost.",
           { year: { type: "integer", description: "Default: current year" }, property_id: { type: "integer" } } do |args|
        year = int(args, "year") || Date.current.year
        range = Date.new(year, 1, 1)..[ Date.new(year, 12, 31), Date.current ].min
        scope = UtilityCoverage.with_preloads(Property.order(:name))
        scope = scope.where(id: int(args, "property_id")) if args["property_id"]
        overviews = scope.map { |p| UtilityOverview.new(p, range) }.select(&:any?)
        {
          year: year, through: range.end,
          properties: overviews.map do |o|
            { property: property_ref(o.property), estimated: o.estimated?, total_advances_paid: num(o.total_advances),
              total_cost: num(o.total_cost), cost_passed_on_to_tenants: num(o.rechargeable_cost), cost_you_bear: num(o.own_cost),
              tenant_advances_charged: num(o.tenant_advances), settlement_adjustments: num(o.settlement_adjustments),
              net_cost_to_you: num(o.net_owner_cost),
              contracts: o.rows.map do |r|
                { contract_id: r.contract.id, service_type: r.contract.service_type, supplier: r.contract.supplier&.name,
                  unit: r.contract.unit&.name, rechargeable: r.contract.rechargeable, advances_paid: num(r.result.advances),
                  real_cost: num(r.result.cost), difference: num(r.result.difference), estimated_days: r.result.estimated_days }
              end }
          end
        }
      end

      tool "calculate_settlement", "Calculate tenant settlement (preview)",
           "Calculates, without saving, the yearly utility settlement for one lease and period: the tenant's share of the real cost of every rechargeable contract versus the advances charged and paid. Periods snap to whole months. Check warnings before drafting.",
           { lease_id: { type: "integer" }, period_start: { type: "string", description: "YYYY-MM-DD" },
             period_end: { type: "string", description: "YYYY-MM-DD" } },
           required: %w[lease_id period_start period_end] do |args|
        lease = find!(Lease, int(args, "lease_id", required: true))
        from = date_arg(args, "period_start", required: true).beginning_of_month
        to = date_arg(args, "period_end", required: true).end_of_month
        raise ToolError, "period_end must not be before period_start" if to < from

        RentChargeGenerator.sync(lease)
        result = SettlementCalculator.new(lease, from, to).call
        lived_from = [ from, lease.start_date ].max
        lived_to = [ to, lease.end_date ].compact.min
        months = lived_to < lived_from ? 0 : ((lived_to - lived_from).to_i + 1) / 30.4375

        warnings = []
        warnings << "The lease did not run during this period." if months.zero?
        warnings << "No rechargeable utility contract exists for this property, so no cost can be allocated." if result.details.empty?
        result.details.each do |d|
          next unless d["estimated_days"].to_i.positive?

          warnings << "#{d['contract']}: #{d['estimated_days']} day(s) are not covered by a supplier bill and are estimated from the monthly advance."
        end
        overlap = lease.settlements.where("period_start <= ? AND period_end >= ?", to, from).first
        warnings << "A settlement already exists for an overlapping period (id #{overlap.id}, #{overlap.status})." if overlap
        coverage_gaps = UtilityCoverage.new(lease.property).missing
        warnings << "#{coverage_gaps.size} required utility service(s) of this property have no contract yet." if coverage_gaps.any?

        lines = result.lines.map do |l|
          { service_type: l.service_type, cost: num(l.cost), advances_charged: num(l.advances_charged), advances_paid: num(l.advances_paid),
            balance_tenant_owes: num(l.cost - l.advances_paid), difference_vs_charged: num(l.cost - l.advances_charged),
            estimated: l.estimated,
            suggested_monthly_advance: (months.positive? ? ((l.cost / months) / 10).round * 10 : nil) }
        end
        total_cost = result.lines.sum(&:cost)
        total_paid = result.lines.sum(&:advances_paid)
        {
          lease: lease_json(lease), period: { start: from, end: to, months_covered: months.round(2) }, currency: lease.currency,
          lines: lines,
          totals: { cost: num(total_cost), advances_charged: num(result.lines.sum(&:advances_charged)), advances_paid: num(total_paid),
                    tenant_owes_positive_or_refund_negative: num(total_cost - total_paid) },
          how_calculated: result.details, warnings: warnings,
          note: "Preview only - nothing was saved. Payments are applied to rent first; the rest counts as service advance paid."
        }
      end

      tool "list_settlements", "List tenant settlements", "Saved yearly utility settlements (draft, issued, settled) with their lines.",
           { lease_id: { type: "integer" }, status: { type: "string", enum: ServiceSettlement::STATUSES } } do |args|
        scope = ServiceSettlement.includes(:lines, lease: :tenant).order(period_start: :desc)
        scope = scope.where(lease_id: int(args, "lease_id")) if args["lease_id"]
        scope = scope.where(status: args["status"]) if args["status"]
        { settlements: scope.map { |s| settlement_json(s) } }
      end
    end
  end
end

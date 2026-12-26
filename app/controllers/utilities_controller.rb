# Yearly picture of utility costs per property: advances you paid, real (billed or estimated)
# cost, and how much the tenants' service-charge advances covered.
class UtilitiesController < ApplicationController
  def overview
    @year = params[:year].to_i.positive? ? params[:year].to_i : Date.current.year
    range = Date.new(@year, 1, 1)..[ Date.new(@year, 12, 31), Date.current ].min
    # One preloaded set of properties feeds coverage, the cost overview and the missing-bill list.
    properties = UtilityCoverage.with_preloads(Property.order(:name)).to_a
    @coverages = properties.map { |property| UtilityCoverage.new(property) }
    @overviews = properties.map { |property| UtilityOverview.new(property, range) }.select(&:any?)
    @missing_bills = properties.flat_map(&:utility_contracts).select(&:bill_missing?)
  end
end

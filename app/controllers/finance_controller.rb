class FinanceController < ApplicationController
  PRELOADS = [ :roi_assumption, :loans, { ownerships: :owner, utility_contracts: %i[supplier unit bills advance_changes] } ].freeze

  before_action { RentChargeGenerator.sync_all }

  def index
    @calculators = Property.includes(*PRELOADS).order(:name).map { |p| RoiCalculator.new(p) }
    @totals = PortfolioFinance.new(@calculators).totals
  end

  def show
    @property = Property.find(params[:id])
    @calculator = RoiCalculator.new(@property)
  end
end

class DashboardController < ApplicationController
  def index
    RentChargeGenerator.sync_all
    @overdue = RentCharge.includes(:rent_payments, lease: %i[tenant property unit]).order(:due_on).select { |c| c.status == "overdue" }
    @reminders = Reminder.due_by(Date.current + 7).includes(:property).order(:due_on)
    @properties = Property.includes(:units, ownerships: :owner).order(:name)
    @totals = PortfolioFinance.new(Property.includes(*FinanceController::PRELOADS).map { |p| RoiCalculator.new(p) }).totals
    @counts = {
      properties: Property.count,
      projects: Project.count,
      owners: Owner.count,
      parties: Party.count
    }
  end
end

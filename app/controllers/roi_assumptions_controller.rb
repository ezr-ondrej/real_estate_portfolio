# One set of assumptions per property, edited from the property's finance page.
class RoiAssumptionsController < ResourcesController
  private

  def model = RoiAssumption
  def new_defaults = params.permit(:property_id).to_h
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ],
      [ :expected_monthly_rent, :number ], [ :occupancy_pct, :number ], [ :expected_annual_expenses, :number ],
      [ :rent_growth_pct, :number ], [ :expense_growth_pct, :number ], [ :appreciation_pct, :number ],
      [ :selling_cost_pct, :number ], [ :horizon_years, :number ]
    ]
  end

  def after_save_path = property_finance_path(@record.property_id)
  def after_destroy_path = property_finance_path(@record.property_id)
  def cancel_path = @record.property_id ? property_finance_path(@record.property_id) : finance_path
end

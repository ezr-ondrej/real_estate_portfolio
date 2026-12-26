# Ownerships are managed from the property page, so there is no index/show.
class OwnershipsController < ResourcesController
  private

  def model = Ownership
  def columns = %i[owner_id property_id share_percent valid_from valid_to]
  def new_defaults = params.permit(:property_id, :owner_id).to_h.merge(share_percent: 100)
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :owner_id, :collection, Owner.order(:name) ],
      [ :share_percent, :number ], [ :valid_from, :date ], [ :valid_to, :date ]
    ]
  end

  def after_save_path = property_path(@record.property_id)
  def cancel_path = @record.property_id ? property_path(@record.property_id) : properties_path
  def after_destroy_path = property_path(@record.property_id)
end

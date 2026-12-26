class PartiesController < ResourcesController
  private

  def model = Party
  def columns = %i[name kind roles email phone]
  def field_defs
    [
      [ :kind, :enum ], [ :name, :text ], [ :roles, :multi ], [ :email, :email ],
      [ :phone, :text ], [ :address, :text ], [ :tax_id, :text ], [ :notes, :textarea ]
    ]
  end
end

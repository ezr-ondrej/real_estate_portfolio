class OwnersController < ResourcesController
  private

  def model = Owner
  def columns = %i[name kind country vat_recoverable]
  def field_defs
    [
      [ :kind, :enum ], [ :name, :text ], [ :tax_id, :text ], [ :country, :text ],
      [ :vat_recoverable, :boolean ], [ :notes, :textarea ]
    ]
  end
end

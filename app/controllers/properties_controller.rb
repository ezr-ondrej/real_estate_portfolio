class PropertiesController < ResourcesController
  private

  def model = Property
  def columns = %i[name city property_type country currency]
  def field_defs
    [
      [ :name, :text ], [ :property_type, :enum ], [ :address_line, :text ], [ :postal_code, :text ],
      [ :city, :text ], [ :country, :text ], [ :currency, :text ],
      [ :purchase_date, :date ], [ :purchase_price, :number ], [ :notes, :textarea ]
    ]
  end
end

class RulesetsController < ResourcesController
  private

  def model = Ruleset
  def order_by = :country
  def columns = %i[country name currency default_locale]
  def field_defs
    [ [ :country, :text ], [ :name, :text ], [ :currency, :text ], [ :default_locale, :text ] ]
  end
end

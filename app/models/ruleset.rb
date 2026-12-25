# Country-specific rules (VAT rates, deposit limits, indexation, ...) kept as data,
# so supporting another country means adding a row, not changing code.
class Ruleset < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  before_validation { self.country = country.to_s.upcase.strip }

  validates :country, presence: true, uniqueness: true, length: { is: 2 }
  validates :name, :currency, :default_locale, presence: true

  def self.for(country) = find_by(country: country.to_s.upcase)
  def self.currency_for(country) = self.for(country)&.currency || "CZK"

  def to_s = "#{country} – #{name}"
end

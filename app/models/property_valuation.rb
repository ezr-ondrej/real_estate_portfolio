# What the property was worth on a date, according to someone: yourself, the bank, an appraiser.
# The latest valuation up to today is the property's current value.
class PropertyValuation < ApplicationRecord
  include Auditable

  SOURCES = %w[own_estimate bank_appraisal expert_appraisal market_comparison other].freeze
  ENUMS = { source: SOURCES }.freeze

  belongs_to :property

  delegate :currency, to: :property, allow_nil: true

  validates :valued_on, presence: true
  validates :value, numericality: { greater_than: 0 }
  validates :source, inclusion: { in: SOURCES }

  def to_s = "#{property}: #{valued_on}"
end

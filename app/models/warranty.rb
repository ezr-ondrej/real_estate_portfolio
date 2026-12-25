class Warranty < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  belongs_to :project
  belongs_to :contractor, class_name: "Party", optional: true

  validates :item, :expires_on, presence: true

  def expired?(today = Date.current) = expires_on < today

  def to_s = item
end

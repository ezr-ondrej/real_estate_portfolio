# Links an Owner to a Property for a period with a percentage share.
# Supports co-ownership, transfers to a company, and ownership history.
class Ownership < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  belongs_to :owner
  belongs_to :property

  validates :share_percent, numericality: { greater_than: 0, less_than_or_equal_to: 100 }
  validate :valid_to_not_before_valid_from
  validate :total_share_within_limit

  def current?(on = Date.current)
    (valid_from.nil? || valid_from <= on) && (valid_to.nil? || valid_to >= on)
  end

  def overlaps?(other)
    (valid_to.nil? || other.valid_from.nil? || other.valid_from <= valid_to) &&
      (other.valid_to.nil? || valid_from.nil? || valid_from <= other.valid_to)
  end

  def to_s = "#{owner} → #{property}"

  private

  def valid_to_not_before_valid_from
    return unless valid_from && valid_to && valid_to < valid_from

    errors.add(:valid_to, :before_start)
  end

  def total_share_within_limit
    return unless property && share_percent

    others = property.ownerships.where.not(id: id).select { |o| overlaps?(o) }
    errors.add(:share_percent, :exceeds_total) if others.sum(&:share_percent) + share_percent > 100
  end
end

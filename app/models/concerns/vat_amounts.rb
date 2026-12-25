# Amounts are entered gross (incl. VAT). The VAT part is stored too, so net figures
# can be reported later (e.g. for company-owned properties) without re-entering data.
module VatAmounts
  extend ActiveSupport::Concern

  included do
    before_validation :compute_vat_amount
    validates :vat_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }, allow_nil: true
  end

  def net_amount = vat_amount ? amount - vat_amount : amount

  private

  def compute_vat_amount
    self.vat_amount = vat_rate && amount ? (amount * vat_rate / (100 + vat_rate)).round(2) : nil
  end
end

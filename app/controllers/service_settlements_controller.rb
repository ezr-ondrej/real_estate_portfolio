# Yearly utility settlement between you and a tenant: prepare a draft from the bills and payments,
# adjust it if needed, issue it, and mark it settled when the difference was paid or refunded.
class ServiceSettlementsController < ResourcesController
  before_action :set_settlement, only: %i[recalculate issue settle reopen]
  before_action :require_draft, only: %i[edit update recalculate issue]

  def recalculate
    @settlement.recalculate!
    redirect_to @settlement, notice: t("settlements.recalculated"), status: :see_other
  end

  def issue
    @settlement.issue!
    redirect_to @settlement, notice: t("settlements.issued"), status: :see_other
  end

  def settle
    @settlement.settle!(parse_date(params[:settled_on]) || Date.current)
    redirect_to @settlement, notice: t("settlements.settled"), status: :see_other
  end

  def reopen
    @settlement.reopen!
    redirect_to @settlement, notice: t("settlements.reopened"), status: :see_other
  end

  private

  def set_settlement = @settlement = ServiceSettlement.find(params[:id])

  def require_draft
    settlement = @settlement || ServiceSettlement.find(params[:id])
    redirect_to settlement, alert: t("settlements.not_draft"), status: :see_other unless settlement.draft?
  end

  def parse_date(value)
    value.present? ? Date.parse(value) : nil
  rescue ArgumentError
    nil
  end

  def model = ServiceSettlement
  def scope = ServiceSettlement.includes(lease: %i[tenant property unit])
  def order_by = { period_end: :desc }
  def columns = %i[lease_id period_start period_end status balance]
  def new_defaults
    lease = Lease.find_by(id: params[:lease_id])
    year = Date.current.year - 1
    from = [ Date.new(year, 1, 1), lease&.start_date ].compact.max
    to = [ Date.new(year, 12, 31), lease&.end_date ].compact.min
    { lease_id: lease&.id, period_start: from, period_end: to }.compact
  end
  def field_defs
    [
      [ :lease_id, :collection, Lease.includes(:tenant, :property, :unit).order(start_date: :desc) ],
      [ :period_start, :date ], [ :period_end, :date ], [ :notes, :textarea ]
    ]
  end

  def after_save_record = @record.recalculate!
end

# Manual corrections of a draft settlement line (e.g. a different cost share agreed with the tenant).
class ServiceSettlementLinesController < ResourcesController
  before_action :require_draft_parent

  private

  def require_draft_parent
    line = ServiceSettlementLine.find(params[:id])
    redirect_to service_settlement_path(line.service_settlement_id), alert: t("settlements.not_draft"), status: :see_other unless line.service_settlement.draft?
  end

  def model = ServiceSettlementLine
  def columns = %i[service_type cost advances_charged advances_paid]
  def field_defs = [ [ :cost, :number ], [ :advances_charged, :number ], [ :advances_paid, :number ], [ :note, :text ] ]

  def after_save_path = service_settlement_path(@record.service_settlement_id)
  def cancel_path = service_settlement_path(@record.service_settlement_id)
end

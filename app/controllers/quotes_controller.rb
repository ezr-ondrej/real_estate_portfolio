class QuotesController < ResourcesController
  private

  def model = Quote
  def scope = Quote.includes(:project, :contractor)
  def order_by = { created_at: :desc }
  def columns = %i[contractor_id project_id amount status valid_until]
  def new_defaults
    project = Project.find_by(id: params[:project_id])
    { project_id: project&.id, vat_rate: project&.default_vat_rate }.compact
  end
  def field_defs
    [
      [ :project_id, :collection, Project.order(:name) ], [ :budget_line_id, :collection, BudgetLine.includes(:project).order(:project_id, :category) ],
      [ :contractor_id, :collection, Party.order(:name) ], [ :description, :text ],
      [ :amount, :number ], [ :vat_rate, :number ], [ :status, :enum ], [ :received_on, :date ], [ :valid_until, :date ]
    ]
  end
end

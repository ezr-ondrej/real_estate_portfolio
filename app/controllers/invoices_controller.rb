class InvoicesController < ResourcesController
  private

  def model = Invoice
  def scope = Invoice.includes(:project, :contractor, :payments)
  def order_by = { created_at: :desc }
  def columns = %i[invoice_number contractor_id project_id amount due_date payment_status]
  def new_defaults
    project = Project.find_by(id: params[:project_id])
    { project_id: project&.id, vat_rate: project&.default_vat_rate }.compact
  end
  def field_defs
    [
      [ :project_id, :collection, Project.order(:name) ], [ :budget_line_id, :collection, BudgetLine.includes(:project).order(:project_id, :category) ],
      [ :contractor_id, :collection, Party.order(:name) ], [ :invoice_number, :text ],
      [ :issue_date, :date ], [ :due_date, :date ], [ :amount, :number ], [ :vat_rate, :number ],
      [ :retention_amount, :number ], [ :notes, :textarea ]
    ]
  end
end

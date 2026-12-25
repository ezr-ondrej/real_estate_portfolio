class BankImportsController < ApplicationController
  before_action :require_writer

  def new; end

  def create
    upload = params[:file]
    return redirect_to(new_bank_import_path, alert: t("bank_import.no_file")) if upload.blank?

    @result = BankStatementImporter.new(upload.read).call

    if @result.error
      redirect_to new_bank_import_path, alert: t("bank_import.errors.#{@result.error}")
    elsif @result.missing.any?
      flash.now[:alert] = t("bank_import.missing_columns", columns: @result.missing.map { |m| t("bank_import.columns.#{m}") }.to_sentence)
      render :new, status: :unprocessable_entity
    else
      redirect_to bank_transactions_path, notice: t("bank_import.done", created: @result.created, matched: @result.matched,
                                                    unmatched: @result.unmatched, existing: @result.existing, outgoing: @result.outgoing)
    end
  end
end

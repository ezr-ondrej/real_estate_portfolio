# Generic CRUD controller. Subclasses declare:
#   model       - the ActiveRecord class
#   columns     - attributes shown in the index table (first one links to the record)
#   field_defs  - [[attribute, type, options], ...] for form + show page
# Field types: :text :textarea :number :date :boolean :password :email :enum :multi :collection
class ResourcesController < ApplicationController
  before_action :set_record, only: %i[show edit update destroy]
  helper_method :model, :columns, :field_defs, :form_fields, :record, :records, :creatable?, :cancel_path

  def index
    @records = scope.order(order_by)
  end

  def show; end

  def new
    @record = model.new(new_defaults)
  end

  def edit; end

  def create
    @record = model.new(record_params)
    if @record.save
      after_save_record
      redirect_to after_save_path, notice: t("flash.created"), status: :see_other
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @record.update(record_params)
      after_save_record
      redirect_to after_save_path, notice: t("flash.updated"), status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @record.destroy
      redirect_to after_destroy_path, notice: t("flash.deleted"), status: :see_other
    else
      redirect_back fallback_location: after_destroy_path,
                    alert: @record.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private

  def model = raise(NotImplementedError)
  def columns = raise(NotImplementedError)
  def field_defs = raise(NotImplementedError)
  def form_fields = field_defs # fields shown in the form (defaults to all)
  def after_save_record; end
  def scope = model.all
  def order_by = :name
  def new_defaults = {}
  def creatable? = true

  def record = @record
  def records = @records

  def set_record
    @record = model.find(params[:id])
  end

  def permitted
    form_fields.map { |name, type, _| type == :multi ? { name => [] } : name }
  end

  def record_params
    params.require(model.model_name.param_key).permit(*permitted)
  end

  def after_save_path = polymorphic_path(@record)
  def after_destroy_path = polymorphic_path(model)
  def cancel_path = polymorphic_path(@record.persisted? ? @record : model)
end

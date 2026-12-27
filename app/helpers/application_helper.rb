module ApplicationHelper
  def nav_link(label, path)
    active = request.path == path || (path != "/" && request.path.start_with?(path))
    link_to label, path, class: ("active" if active)
  end

  def enum_label(model, attr, value)
    I18n.t("enums.#{model.model_name.i18n_key}.#{attr}.#{value}", default: value.to_s.humanize)
  end

  def enum_options(model, attr)
    model::ENUMS.fetch(attr.to_sym).map { |value| [ enum_label(model, attr, value), value ] }
  end

  # Only real belongs_to foreign keys show the linked record; plain columns such as tax_id are shown as text.
  def association_key?(record, attr)
    name = attr.to_s
    name.end_with?("_id") && record.class.reflect_on_association(name.delete_suffix("_id")).present?
  end

  def enum_attribute?(record, attr)
    record.class.const_defined?(:ENUMS) && record.class::ENUMS.key?(attr.to_sym)
  end

  # Human-readable value of one attribute, used on index and show pages.
  def display_value(record, attr)
    value = record.public_send(attr)
    return t("common.none") if value.nil? || value == "" || value == []
    return t(value ? "common.bool_true" : "common.bool_false") if [ true, false ].include?(value)

    if association_key?(record, attr)
      record.public_send(attr.to_s.delete_suffix("_id")).to_s
    elsif enum_attribute?(record, attr)
      Array(value).map { |v| enum_label(record.class, attr, v) }.to_sentence
    elsif value.is_a?(Date)
      l(value)
    elsif value.is_a?(Numeric)
      number = number_with_precision(value, precision: 2, strip_insignificant_zeros: true)
      attr.to_s.match?(/price|amount|planned|advance|balance/) && record.respond_to?(:currency) ? "#{number} #{record.currency}" : number
    else
      value.to_s
    end
  end

  def form_input(form, name, type, options = nil)
    case type
    when :textarea then form.text_area(name, rows: 4)
    when :number then form.number_field(name, step: "any")
    when :date then form.date_field(name)
    when :boolean then form.check_box(name)
    when :password then form.password_field(name, autocomplete: "new-password")
    when :email then form.email_field(name)
    when :enum then form.select(name, enum_options(form.object.class, name), include_blank: true)
    when :collection then form.collection_select(name, options, :id, :to_s, include_blank: true)
    when :multi then multi_checkboxes(form, name)
    else form.text_field(name)
    end
  end

  def multi_checkboxes(form, name)
    selected = Array(form.object.public_send(name))
    boxes = enum_options(form.object.class, name).map do |label, value|
      tag.label(class: "check") do
        form.check_box(name, { multiple: true, checked: selected.include?(value), id: "#{form.object_name}_#{name}_#{value}" }, value, nil) +
          " #{label}"
      end
    end
    safe_join(boxes) + hidden_field_tag("#{form.object_name}[#{name}][]", "", id: nil)
  end

  def money(amount, currency)
    "#{number_with_precision(amount || 0, precision: 2, strip_insignificant_zeros: true, delimiter: ' ')} #{currency}"
  end

  # CSS position of a milestone bar inside the timeline [min, max].
  def gantt_style(milestone, min, max)
    span = [ (max - min).to_f, 1 ].max
    start = milestone.planned_start || milestone.planned_end
    finish = [ milestone.planned_end, milestone.actual_end ].compact.max || start
    left = ((start - min).to_f / span * 100).clamp(0, 100)
    width = [ ((finish - start).to_f / span * 100), 1.5 ].max
    "left: #{left.round(2)}%; width: #{[ width, 100 - left ].min.round(2)}%;"
  end

  def pct(ratio)
    ratio.nil? ? t("common.none") : "#{number_with_precision(ratio * 100, precision: 2)} %"
  end

  def delete_button(record, label: t("actions.delete"))
    button_to label, polymorphic_path(record), method: :delete, class: "btn danger",
              form: { data: { turbo_confirm: t("actions.confirm_delete") } }
  end
end

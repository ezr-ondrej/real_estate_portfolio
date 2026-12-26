require "csv"
require "digest"

# Reads a CSV statement exported from internet banking and stores the INCOMING payments as
# BankTransactions, then matches them to leases. Importing the same file (or an overlapping
# one) twice is safe: rows already stored are skipped.
#
# Column names are recognised by alias (Czech and English, diacritics ignored), because the
# exact export layout can differ. If a required column is missing the result lists the headers
# that were found so the aliases below can be extended.
class BankStatementImporter
  Result = Struct.new(:created, :existing, :outgoing, :matched, :unmatched, :missing, :headers, :error, keyword_init: true) do
    def ok? = error.nil? && missing.empty?
  end

  ALIASES = {
    date: [ "datum provedeni", "datum zauctovani", "datum zaúčtování", "datum", "date", "booking date", "booked on" ],
    amount: [ "castka v mene uctu", "castka", "částka", "amount", "objem" ],
    direction: [ "smer uhrady", "smer", "direction", "typ pohybu" ],
    currency: [ "mena uctu", "mena", "měna", "currency" ],
    counterparty_name: [ "nazev protistrany", "nazev protiuctu", "protistrana", "counterparty name", "nazev uctu protistrany" ],
    counterparty_account: [ "cislo uctu protistrany", "cislo protiuctu", "protiucet", "counterparty account" ],
    variable_symbol: [ "variabilni symbol", "vs", "variable symbol" ],
    message: [ "zprava pro prijemce", "zprava", "poznamka", "message", "note" ],
    reference: [ "referencni cislo", "reference", "id transakce", "id pohybu", "transaction id" ]
  }.freeze
  REQUIRED = %i[date amount].freeze
  MAX_BYTES = 5 * 1024 * 1024

  def initialize(content, bank_account: "airbank", currency: "CZK")
    @content = content.to_s.b
    @bank_account = bank_account
    @default_currency = currency
  end

  def call
    return failure("too_big") if @content.bytesize > MAX_BYTES
    return failure("empty") if @content.strip.empty?

    text = decode(@content)
    table = CSV.parse(text, headers: true, col_sep: delimiter(text), liberal_parsing: true, skip_blanks: true)
    headers = table.headers.compact
    columns = map_columns(headers)
    missing = REQUIRED.reject { |key| columns[key] }
    return Result.new(created: 0, existing: 0, outgoing: 0, matched: 0, unmatched: 0, missing: missing, headers: headers) if missing.any?

    import_rows(table, columns, headers)
  rescue CSV::MalformedCSVError
    failure("unreadable")
  end

  def self.normalize(header)
    header.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase.gsub(/[^a-z0-9]+/, " ").strip
  end

  private

  def failure(code) = Result.new(created: 0, existing: 0, outgoing: 0, matched: 0, unmatched: 0, missing: [], headers: [], error: code)

  def decode(bytes)
    utf8 = bytes.dup.force_encoding("UTF-8")
    utf8 = utf8.delete_prefix("\uFEFF") if utf8.valid_encoding?
    return utf8 if utf8.valid_encoding?

    bytes.dup.force_encoding("Windows-1250").encode("UTF-8", invalid: :replace, undef: :replace)
  end

  def delimiter(text)
    first_line = text.lines.first.to_s
    [ ";", "\t", "," ].max_by { |d| first_line.count(d) }
  end

  def map_columns(headers)
    normalized = headers.to_h { |h| [ self.class.normalize(h), h ] }
    ALIASES.transform_values do |names|
      key = names.map { |n| self.class.normalize(n) }.find { |n| normalized.key?(n) }
      key && normalized[key]
    end
  end

  def import_rows(table, columns, headers)
    result = Result.new(created: 0, existing: 0, outgoing: 0, matched: 0, unmatched: 0, missing: [], headers: headers)
    seen = Hash.new(0)

    table.each do |row|
      amount = parse_amount(row[columns[:amount]])
      date = parse_date(row[columns[:date]])
      next if amount.nil? || date.nil?

      outgoing = outgoing?(row, columns, amount)
      if outgoing
        result.outgoing += 1
        next
      end
      amount = amount.abs

      attrs = {
        booked_on: date, amount: amount,
        currency: value(row, columns[:currency]) || @default_currency,
        counterparty_name: value(row, columns[:counterparty_name]),
        counterparty_account: value(row, columns[:counterparty_account]),
        variable_symbol: value(row, columns[:variable_symbol]),
        message: value(row, columns[:message])
      }
      fingerprint = [ date, amount, attrs[:counterparty_account], attrs[:variable_symbol], attrs[:message] ].join("|")
      seen[fingerprint] += 1
      external_id = value(row, columns[:reference]) || Digest::SHA256.hexdigest("#{fingerprint}|#{seen[fingerprint]}")[0, 32]

      transaction = BankTransaction.find_or_initialize_by(bank_account: @bank_account, external_id: external_id)
      if transaction.persisted?
        result.existing += 1
        next
      end

      transaction.assign_attributes(attrs.merge(raw: row.to_h))
      transaction.save!
      result.created += 1
      PaymentMatcher.call(transaction)
      transaction.reload.status == "matched" ? result.matched += 1 : result.unmatched += 1
    end
    result
  end

  def value(row, header) = header ? row[header].to_s.strip.presence : nil

  # Direction column wins; otherwise a negative amount means money going out.
  def outgoing?(row, columns, amount)
    direction = columns[:direction] && self.class.normalize(row[columns[:direction]])
    return direction.include?("odchoz") || direction.include?("outgoing") || direction.include?("debit") if direction.present?

    amount.negative?
  end

  def parse_amount(raw)
    text = raw.to_s.gsub(/[[:space:]]/, "").tr("−", "-")
    return nil if text.empty?

    text = text.delete(".") if text.include?(",") # 1.234,56 -> 1234,56
    BigDecimal(text.tr(",", "."))
  rescue ArgumentError
    nil
  end

  def parse_date(raw)
    text = raw.to_s.strip[/\d{1,4}[.\-\/]\d{1,2}[.\-\/]\d{1,4}/]
    return nil unless text

    %w[%d.%m.%Y %Y-%m-%d %d/%m/%Y %d-%m-%Y].each do |format|
      return Date.strptime(text, format)
    rescue ArgumentError
      next
    end
    nil
  end
end

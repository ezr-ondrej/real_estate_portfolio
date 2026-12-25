class AddManualPairingToBankTransactions < ActiveRecord::Migration[8.0]
  def change
    # true once a person has paired/unpaired this transaction by hand: automatic
    # allocation then never touches it again
    add_column :bank_transactions, :manual_pairing, :boolean, null: false, default: false
  end
end

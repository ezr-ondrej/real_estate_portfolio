class AddAllocationToUtilities < ActiveRecord::Migration[8.0]
  def change
    add_column :leases, :occupants, :integer, null: false, default: 1 # persons living there (for per-person allocation)
    # How a contract that covers the whole property is divided between the units:
    # area | persons | equal | fixed_percent | meter
    add_column :utility_contracts, :allocation_method, :string, null: false, default: "area"
  end
end

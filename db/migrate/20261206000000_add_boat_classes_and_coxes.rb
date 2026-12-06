class AddBoatClassesAndCoxes < ActiveRecord::Migration[7.1]
  def change
    add_column :boats, :boat_class, :string, null: false, default: "4+"
    add_check_constraint :boats, "boat_class IN ('4+', '8+')", name: "boat_class_supported"
    add_reference :bookings, :cox, foreign_key: { to_table: :users }
  end
end

class CreateBookingRecords < ActiveRecord::Migration[7.1]
  def change
    create_table :colleges do |t|
      t.string :name, null: false
    end

    create_table :users do |t|
      t.references :college, foreign_key: true
      t.string :name, null: false
      t.string :role, null: false
    end

    create_table :boats do |t|
      t.string :name, null: false
      t.boolean :ready, null: false, default: true
    end

    create_table :bookings do |t|
      t.references :boat, null: false, foreign_key: true
      t.references :requester, null: false, foreign_key: { to_table: :users }
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.string :status, null: false, default: "pending"
      t.timestamps
    end
    add_check_constraint :bookings, "ends_at > starts_at", name: "booking_time_order"
    add_check_constraint :bookings, "status IN ('pending', 'approved', 'rejected')", name: "booking_status"

    create_table :booking_participants do |t|
      t.references :booking, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
    end
    add_index :booking_participants, [:booking_id, :user_id], unique: true
  end
end

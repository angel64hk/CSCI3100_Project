class RecordBookingReviewsAndBoatReports < ActiveRecord::Migration[7.1]
  def change
    add_reference :bookings, :reviewer, foreign_key: { to_table: :users }
    add_column :bookings, :reviewed_at, :datetime

    create_table :boat_reports do |t|
      t.references :boat, null: false, foreign_key: true
      t.references :reporter, null: false, foreign_key: { to_table: :users }
      t.text :note, null: false
      t.timestamps
    end
  end
end

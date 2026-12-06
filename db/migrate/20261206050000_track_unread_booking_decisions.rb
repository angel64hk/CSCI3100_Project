class TrackUnreadBookingDecisions < ActiveRecord::Migration[7.1]
  def change
    add_column :bookings, :decision_unread, :boolean, default: false, null: false
  end
end

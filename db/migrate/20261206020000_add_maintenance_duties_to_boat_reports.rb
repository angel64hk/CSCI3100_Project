class AddMaintenanceDutiesToBoatReports < ActiveRecord::Migration[7.1]
  def change
    add_reference :boat_reports, :captain, foreign_key: { to_table: :users }
    add_reference :boat_reports, :assigned_by, foreign_key: { to_table: :users }
    add_column :boat_reports, :completion_note, :text
    add_column :boat_reports, :completed_at, :datetime
    add_column :boat_reports, :restored_at, :datetime
  end
end

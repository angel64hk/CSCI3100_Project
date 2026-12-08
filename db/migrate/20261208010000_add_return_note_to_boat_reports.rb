class AddReturnNoteToBoatReports < ActiveRecord::Migration[7.1]
  def change
    add_column :boat_reports, :return_note, :text
  end
end

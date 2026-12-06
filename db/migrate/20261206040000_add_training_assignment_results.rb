class AddTrainingAssignmentResults < ActiveRecord::Migration[7.1]
  def up
    add_column :training_assignments, :seen_at, :datetime
    add_column :training_assignments, :split_time, :string
    add_column :training_assignments, :feedback, :text
    execute "UPDATE training_assignments SET seen_at = CURRENT_TIMESTAMP"
  end

  def down
    remove_column :training_assignments, :feedback
    remove_column :training_assignments, :split_time
    remove_column :training_assignments, :seen_at
  end
end

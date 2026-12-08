class AddCancelledAtToTrainingPlans < ActiveRecord::Migration[7.1]
  def change
    add_column :training_plans, :cancelled_at, :datetime
  end
end

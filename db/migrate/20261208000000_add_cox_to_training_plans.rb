class AddCoxToTrainingPlans < ActiveRecord::Migration[7.1]
  def change
    add_reference :training_plans, :cox, foreign_key: { to_table: :users }
  end
end

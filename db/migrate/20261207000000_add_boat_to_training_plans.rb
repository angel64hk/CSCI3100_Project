class AddBoatToTrainingPlans < ActiveRecord::Migration[7.1]
  def change
    add_reference :training_plans, :boat, foreign_key: true
  end
end

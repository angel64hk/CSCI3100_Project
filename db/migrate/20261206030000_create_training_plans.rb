class CreateTrainingPlans < ActiveRecord::Migration[7.1]
  def change
    create_table :training_plans do |t|
      t.references :coach, null: false, foreign_key: { to_table: :users }
      t.string :title, null: false
      t.text :instructions
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.timestamps
      t.check_constraint "ends_at > starts_at", name: "training_time_order"
    end
    create_table :training_assignments do |t|
      t.references :training_plan, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.index [:training_plan_id, :user_id], unique: true
    end
    add_reference :bookings, :cancelling_plan, foreign_key: { to_table: :training_plans }
  end
end

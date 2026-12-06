class TrainingAssignment < ApplicationRecord
  belongs_to :training_plan
  belongs_to :user
end

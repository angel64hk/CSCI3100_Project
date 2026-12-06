class TrainingAssignment < ApplicationRecord
  belongs_to :training_plan
  belongs_to :user

  validates :split_time, presence: true, on: :result
  validates :split_time, format: {
    with: /\A\d{1,2}:[0-5]\d(?:\.\d{1,2})?\z/,
    message: "must use minutes and seconds, for example 1:52.4"
  }, allow_blank: true, on: :result
  validate :positive_split, on: :result
  validate :training_has_ended, on: :result

  private

  def positive_split
    errors.add(:split_time, "must be greater than zero") if split_time.present? && !split_time.match?(/[1-9]/)
  end

  def training_has_ended
    errors.add(:base, "Results can be saved after training ends.") if training_plan.ends_at > Time.current
  end
end

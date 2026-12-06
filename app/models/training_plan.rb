class TrainingPlan < ApplicationRecord
  belongs_to :coach, class_name: "User"
  has_many :training_assignments
  has_many :athletes, through: :training_assignments, source: :user
  validates :title, :starts_at, :ends_at, presence: true
  validates :starts_at, comparison: { greater_than: -> { Time.current } }, on: :create, allow_nil: true
  validates :ends_at, comparison: { greater_than: :starts_at }, if: -> { starts_at && ends_at }

  scope :for_athletes, ->(ids) { where(id: TrainingAssignment.where(user_id: ids).select(:training_plan_id)) }
  scope :overlapping, ->(start, finish) { where("starts_at < ? AND ends_at > ?", finish, start) }

  def assign(ids)
    self.class.transaction do
      ids = Array(ids).compact_blank.uniq
      self.athletes = User.where(id: ids, role: [:crew, :captain]).order(:id).lock.to_a
      valid?
      errors.add(:coach, "must be a coach") unless coach&.coach?
      errors.add(:athletes, "must include eligible crew members or captains") if ids.empty? || athletes.size != ids.size
      if starts_at && ends_at && TrainingPlan.for_athletes(ids).overlapping(starts_at, ends_at).exists?
        errors.add(:athletes, "already have training at this time")
      end
      next false if errors.any?

      save!
      bookings = BookingParticipant.where(user_id: ids).select(:booking_id)
      Booking.holding_slot.where(id: bookings).where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
             .update_all(cancelling_plan_id: id, updated_at: Time.current)
      true
    end
  end
end

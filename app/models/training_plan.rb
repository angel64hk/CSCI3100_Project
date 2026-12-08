class TrainingPlan < ApplicationRecord
  belongs_to :boat, optional: true
  belongs_to :coach, class_name: "User"
  belongs_to :cox, class_name: "User", optional: true
  has_many :training_assignments
  has_many :athletes, through: :training_assignments, source: :user
  attribute :title, :string, default: "Water training"
  validates :title, :starts_at, :ends_at, presence: true
  validates :starts_at, comparison: { greater_than: -> { Time.current } }, on: :create, allow_nil: true
  validates :ends_at, comparison: { greater_than: :starts_at }, if: -> { starts_at && ends_at }

  scope :active, -> { where(cancelled_at: nil) }
  scope :for_athletes, ->(ids) { where(id: TrainingAssignment.where(user_id: ids).select(:training_plan_id)) }
  scope :overlapping, ->(start, finish) { active.where("starts_at < ? AND ends_at > ?", finish, start) }

  def editable?
    !cancelled_at? && starts_at.future?
  end

  def cancel
    with_lock do
      update!(cancelled_at: Time.current) if editable?
    end
  end

  def assign(ids, attributes = {})
    self.class.transaction do
      # Serialize assignment checks, including plans with no shared boat or athletes.
      self.class.connection.execute("SELECT pg_advisory_xact_lock(3100, 1)")
      if persisted?
        lock!
        unless editable?
          errors.add(:base, "Only upcoming training can be edited.")
          next false
        end
      end

      previous_boat_id = boat_id
      assign_attributes(attributes)
      locked_boats = Boat.where(id: [previous_boat_id, boat_id].compact).order(:id).lock.index_by(&:id)
      selected_boat = locked_boats[boat_id]
      ids = Array(ids).compact_blank.map(&:to_s).uniq
      eligible = User.where(id: ids + [cox_id], role: [:crew, :captain]).order(:id).lock.index_by { |user| user.id.to_s }
      selected_athletes = eligible.values_at(*ids).compact
      selected_cox = eligible[cox_id.to_s]
      valid?
      errors.add(:coach, "must be a coach") unless coach&.coach?
      errors.add(:athletes, "must include eligible crew members or captains") if ids.empty? || selected_athletes.size != ids.size
      errors.add(:starts_at, "must be in the future") if persisted? && starts_at && !starts_at.future?
      errors.add(:boat, "must be selected") unless selected_boat
      next false if errors.any?

      errors.add(:cox, "must be a captain") unless selected_cox&.captain?
      errors.add(:cox, "must be separate from the rowers") if ids.include?(cox_id.to_s)
      if starts_at > Time.current + Booking::ADVANCE_WINDOW
        errors.add(:base, "Boat training can only be assigned up to one week ahead.")
      end
      required_count = Boat::ROWERS.fetch(selected_boat.boat_class)
      if selected_athletes.size != required_count
        errors.add(:athletes, "must include exactly #{required_count} people for a #{selected_boat.boat_class} boat")
      end
      if !selected_boat.ready? && (new_record? || boat_id_changed? || starts_at_changed? || ends_at_changed?)
        errors.add(:boat, "is under maintenance")
      end
      next false if errors.any?

      lineup = selected_athletes + [selected_cox]
      lineup_ids = lineup.map(&:id)
      overlapping_plans = TrainingPlan.where.not(id: id).overlapping(starts_at, ends_at)
      if overlapping_plans.exists?(coach_id: coach_id)
        errors.add(:base, "You already have training scheduled during this time.")
        next false
      end

      conflicting_plans = TrainingPlan.for_athletes(lineup_ids)
      conflicting_plans = conflicting_plans.or(TrainingPlan.where(boat_id: boat_id))
      if conflicting_plans.where.not(id: id).overlapping(starts_at, ends_at).exists?
        errors.add(:base, "This time conflicts with an existing coach training plan.")
        next false
      end

      notify_existing_athletes = persisted? && changed?
      save!
      self.athletes = lineup
      training_assignments.update_all(seen_at: nil) if notify_existing_athletes

      lineup_bookings = BookingParticipant.where(user_id: lineup_ids).select(:booking_id)
      conflicts = Booking.where(id: lineup_bookings)
      conflicts = conflicts.or(Booking.where(boat_id: boat_id))
      conflicts.holding_slot.where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
               .update_all(cancelling_plan_id: id, decision_unread: true, updated_at: Time.current)
      true
    end
  end
end

class Booking < ApplicationRecord
  TIME_ZONE = "Hong Kong"
  SLOT_LENGTH = 90.minutes
  ADVANCE_WINDOW = 1.week

  belongs_to :cox, class_name: "User", optional: true # Older requests have no recorded cox.
  belongs_to :reviewer, class_name: "User", optional: true
  belongs_to :cancelling_plan, class_name: "TrainingPlan", optional: true
  belongs_to :boat
  belongs_to :requester, class_name: "User"
  has_many :booking_participants, dependent: :destroy
  has_many :participants, through: :booking_participants, source: :user

  enum :status, { pending: "pending", approved: "approved", rejected: "rejected" }, validate: true

  validates :starts_at, :ends_at, presence: true
  validates :ends_at, comparison: { greater_than: :starts_at }, if: -> { starts_at && ends_at }
  validate :preset_time_slot, if: -> { starts_at && ends_at && (new_record? || will_save_change_to_starts_at? || will_save_change_to_ends_at?) }
  validates :starts_at, comparison: { greater_than_or_equal_to: -> { Time.current } }, on: :create, allow_nil: true
  validates :starts_at, comparison: { less_than_or_equal_to: -> { Time.current + ADVANCE_WINDOW },
                                      message: "must be within the next week" }, on: :create, allow_nil: true
  validate :eligible_group, on: :create
  validate :available_slot, on: :create, if: -> { starts_at && ends_at && boat }

  scope :not_cancelled, -> { where(cancelling_plan_id: nil, cancelled_at: nil) }
  scope :cancelled, -> { where.not(cancelling_plan_id: nil).or(where.not(cancelled_at: nil)) }
  scope :holding_slot, -> { not_cancelled.where(status: [:pending, :approved]) }

  scope :awaiting_review, -> { not_cancelled.pending.where("ends_at >= ?", Time.current) }
  scope :expired, -> { not_cancelled.where.not(status: :approved).where("ends_at < ?", Time.current) }

  def expired?(at: Time.current)
    !cancelled? && !approved? && ends_at.present? && ends_at < at
  end

  def cancelled?
    cancelling_plan_id? || cancelled_at?
  end

  def cancellable?
    !cancelled? && (pending? || approved?) && starts_at.future?
  end

  def cancel
    with_lock do
      if cancellable?
        update!(cancelled_at: Time.current, decision_unread: false)
      else
        false
      end
    end
  end

  def current_status
    return "cancelled" if cancelled?

    expired? ? "expired" : status
  end

  def self.slots_on(date)
    opens_at = Time.find_zone!(TIME_ZONE).local(date.year, date.month, date.day, 7)
    closes_at = opens_at.change(hour: 19)
    slots = []
    start = opens_at
    while start + SLOT_LENGTH <= closes_at
      slots << (start...(start + SLOT_LENGTH))
      start += SLOT_LENGTH
    end
    slots
  end

  def self.request(boat:, requester:, participants:, starts_at:, ends_at:, cox: nil)
    transaction do
      boat.lock!
      group = User.where(id: (participants + [requester, cox]).compact.map(&:id)).order(:id).lock.to_a
      cox = group.find { |person| person.id == cox.id } if cox
      rower_ids = participants.map(&:id)
      booking = new(boat: boat, requester: group.find { |person| person.id == requester.id },
                    cox: cox, participants: group.select { |person| rower_ids.include?(person.id) || person.id == cox&.id },
                    starts_at: starts_at, ends_at: ends_at)
      if rower_ids.include?(cox&.id) || rower_ids.uniq != rower_ids
        booking.errors.add(:participants, "must occupy one seat each")
      else
        booking.save
      end
      booking
    end
  end

  def decide(coach:, decision:)
    with_lock do
      decision_time = Time.current
      errors.clear
      errors.add(:base, "This booking has been cancelled.") if cancelled?
      errors.add(:base, "This booking has expired.") if expired?(at: decision_time)
      errors.add(:base, "Only a coach can review bookings") unless coach.coach?
      errors.add(:status, "has already been decided") unless pending?
      errors.add(:status, "must be approved or rejected") unless %w[approved rejected].include?(decision)
      errors.empty? && update(status: decision, decision_unread: true, reviewer: coach, reviewed_at: decision_time)
    end
  end

  private

  def preset_time_slot
    day = starts_at.in_time_zone(TIME_ZONE).to_date
    return if self.class.slots_on(day).include?(starts_at...ends_at)

    errors.add(:base, "Choose a preset 90-minute time slot between 7:00 am and 7:00 pm.")
  end

  def eligible_group
    errors.add(:requester, "must be a college captain") unless requester&.captain? && requester.college_id
    unless cox&.captain? && cox.college_id == requester&.college_id && participants.include?(cox)
      errors.add(:cox, "must be a captain from your college")
    end
    unless participants.all? { |person| !person.coach? && person.college_id == requester&.college_id }
      errors.add(:participants, "must belong to the captain's college")
    end
    if boat && participants.count { |person| person != cox } != Boat::ROWERS.fetch(boat.boat_class)
      errors.add(:participants, "must include exactly #{Boat::ROWERS.fetch(boat.boat_class)} rowers for a #{boat.boat_class}")
    end
  end

  def available_slot
    errors.add(:boat, "is under maintenance") unless boat.ready?
    overlaps = Booking.holding_slot.where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
    if TrainingPlan.for_athletes(participants.map(&:id)).overlapping(starts_at, ends_at).exists?
      errors.add(:participants, "include someone assigned to training during this time")
    end
    if overlaps.exists?(boat_id: boat_id) || TrainingPlan.where(boat_id: boat_id).overlapping(starts_at, ends_at).exists?
      errors.add(:boat, "is already reserved during this time")
    end
    if overlaps.joins(:booking_participants).exists?(booking_participants: { user_id: participants.map(&:id) })
      errors.add(:participants, "include someone already booked during this time")
    end
  end
end

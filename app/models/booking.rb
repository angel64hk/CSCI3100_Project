class Booking < ApplicationRecord
  belongs_to :boat
  belongs_to :requester, class_name: "User"
  has_many :booking_participants, dependent: :destroy
  has_many :participants, through: :booking_participants, source: :user

  enum :status, { pending: "pending", approved: "approved", rejected: "rejected" }, validate: true

  validates :starts_at, :ends_at, presence: true
  validates :ends_at, comparison: { greater_than: :starts_at }, if: -> { starts_at && ends_at }
  validate :eligible_group, on: :create
  validate :available_slot, on: :create, if: -> { starts_at && ends_at && boat }

  scope :holding_slot, -> { where(status: [:pending, :approved]) }

  def self.request(boat:, requester:, participants:, starts_at:, ends_at:)
    transaction do
      boat.lock!
      group = User.where(id: ([requester] + participants).map(&:id)).order(:id).lock.to_a
      booking = new(boat: boat, requester: requester, participants: group,
                    starts_at: starts_at, ends_at: ends_at)
      booking.save
      booking
    end
  end

  def decide(coach:, decision:)
    with_lock do
      errors.clear
      errors.add(:base, "Only a coach can review bookings") unless coach.coach?
      errors.add(:status, "has already been decided") unless pending?
      errors.add(:status, "must be approved or rejected") unless %w[approved rejected].include?(decision)
      errors.empty? && update(status: decision)
    end
  end

  private

  def eligible_group
    return if requester&.college_id && participants.include?(requester) &&
              participants.all? { |person| !person.coach? && person.college_id == requester.college_id }

    errors.add(:participants, "must be crew or captains from the requester's college")
  end

  def available_slot
    errors.add(:boat, "is under maintenance") unless boat.ready?
    overlaps = Booking.holding_slot.where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
    if overlaps.exists?(boat_id: boat_id)
      errors.add(:boat, "is already reserved during this time")
    end
    if overlaps.joins(:booking_participants).exists?(booking_participants: { user_id: participants.map(&:id) })
      errors.add(:participants, "include someone already booked during this time")
    end
  end
end

class BookingsController < ApplicationController
  before_action :require_sign_in
  before_action :require_rower, only: [:new, :create]
  before_action :load_choices, only: [:new, :create]
  around_action :use_booking_time_zone

  def index
    @bookings = Booking.where(requester: current_user).includes(:boat, :participants)
                       .order(starts_at: :desc, id: :desc)
  end

  def new
    @booking = Booking.new
  end

  def create
    attributes = params.require(:booking).permit(:boat_id, :starts_at, :ends_at, participant_ids: [])
    @booking = Booking.new(attributes.slice(:boat_id, :starts_at, :ends_at))
    selected_ids = Array(attributes[:participant_ids]).map(&:to_s).compact_blank.uniq
    participants = @teammates.where(id: selected_ids).to_a

    @booking.errors.add(:boat, "must be selected") unless @booking.boat
    if participants.map { |person| person.id.to_s }.sort != selected_ids.sort
      @booking.errors.add(:participants, "must be teammates from your college")
    end
    if @booking.errors.any?
      @booking.participants = participants
      return render :new, status: :unprocessable_entity
    end

    @booking = Booking.request(boat: @booking.boat, requester: current_user, participants: participants,
                               starts_at: @booking.starts_at, ends_at: @booking.ends_at)
    if @booking.persisted?
      redirect_to bookings_path, status: :see_other, notice: "Booking request submitted."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def require_rower
    redirect_to bookings_path, alert: "Only crew and captains can request a boat." if current_user.coach?
  end

  def load_choices
    @boats = Boat.where(ready: true).order(:name, :id)
    @teammates = User.where(college_id: current_user.college_id, role: [:crew, :captain])
                     .where.not(id: current_user.id).order(:name, :id)
  end

  def use_booking_time_zone(&action)
    Time.use_zone("Hong Kong", &action)
  end
end

class BookingsController < ApplicationController
  before_action :require_sign_in
  around_action :use_booking_time_zone
  before_action :require_coach, only: :review
  before_action :require_captain, only: [:new, :create]
  before_action :prepare_form, only: [:new, :create]

  def index
    return redirect_to training_plans_path if current_user.crew?

    if current_user.coach?
      scope, @heading, @empty_message = case params[:view]
      when "expired"
        [Booking.expired, "Expired booking requests", "No expired requests."]
      when "reviewed"
        [Booking.where(status: [:approved, :rejected]).or(Booking.cancelled), "Reviewed booking requests", "No reviewed requests yet."]
      else
        [Booking.awaiting_review, "Pending booking requests", "No booking requests are waiting for review."]
      end
      @bookings = scope.includes(:cancelling_plan, :boat, :cox, :participants, :reviewer, requester: :college).order(:starts_at, :id)
    else
      @bookings = Booking.where(requester: current_user).includes(:cancelling_plan, :boat, :participants)
                         .order(starts_at: :desc, id: :desc).to_a
      if (status = params[:view].presence_in(%w[approved rejected pending]))
        @bookings = @bookings.select { |booking| booking.current_status == status }
        @empty_message = "No #{status == 'rejected' ? 'declined' : status} booking requests."
      end
      unread = @bookings.select(&:decision_unread?)
      Booking.where(id: unread.map(&:id)).update_all(decision_unread: false) if unread.any?
    end
  end

  def review
    booking = Booking.find(params[:id])
    if booking.decide(coach: current_user, decision: params[:decision])
      notice = booking.approved? ? "Booking approved." : "Booking declined."
      redirect_to bookings_path, status: :see_other, notice: notice
    else
      redirect_to bookings_path, status: :see_other, alert: booking.errors.full_messages.to_sentence
    end
  end

  def cancel
    return head :forbidden unless current_user.captain?

    booking = Booking.where(requester: current_user).find(params[:id])
    if booking.cancel
      redirect_to bookings_path, status: :see_other, notice: "Booking cancelled."
    else
      redirect_to bookings_path, status: :see_other, alert: "Only upcoming pending or approved bookings can be cancelled."
    end
  end

  def new
  end

  def create
    slot = @selected_slot
    @booking.errors.add(:boat, "must be selected") unless @booking.boat
    @booking.errors.add(:base, "Choose a date on the calendar.") unless @date
    @booking.errors.add(:base, "Choose one of the listed time slots.") unless slot
    if @booking.participants.map { |person| person.id.to_s }.sort != @participant_ids.sort
      @booking.errors.add(:participants, "must be teammates from your college")
    end
    return render :new, status: :unprocessable_entity if @booking.errors.any?

    @booking = Booking.request(boat: @booking.boat, requester: current_user, participants: @booking.participants.to_a, cox: @cox,
                               starts_at: slot.begin, ends_at: slot.end)
    if @booking.persisted?
      redirect_to bookings_path, status: :see_other, notice: "Booking request submitted."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def require_coach
    head :forbidden unless current_user.coach?
  end

  def require_captain
    return if current_user.captain?

    destination = current_user.crew? ? training_plans_path : bookings_path
    redirect_to destination, alert: "Only college captains can request a boat."
  end

  def prepare_form
    attributes = params.fetch(:booking, {}).permit(:boat_id, :date, :slot, :calendar_month, :cox_id, participant_ids: [])
    @boats = Boat.where(ready: true).order(:name, :id)
    @teammates = User.where(college_id: current_user.college_id, role: [:crew, :captain])
                     .order(:name, :id)
    @participant_ids = Array(attributes[:participant_ids]).map(&:to_s).compact_blank.uniq
    @captains = @teammates.captain
    @cox = @captains.find_by(id: attributes[:cox_id]) if attributes[:cox_id].present?
    @booking = Booking.new(cox: @cox, boat_id: attributes[:boat_id], participants: @teammates.where(id: @participant_ids))

    @date = calendar_date(attributes[:date])
    now = Time.current
    window_end = now + Booking::ADVANCE_WINDOW
    @bookable_dates = now.to_date..window_end.to_date
    month = calendar_date(params[:month]) || @date || calendar_date(attributes[:calendar_month]) || now.to_date
    @month = month.beginning_of_month.clamp(@bookable_dates.begin.beginning_of_month, @bookable_dates.end.beginning_of_month)
    @selected_start = attributes[:slot]
    @date = nil unless @date&.beginning_of_month == @month
    @slots = @date ? Booking.slots_on(@date).select { |slot| slot.begin.between?(now, window_end) } : []
    @selected_slot = @slots.find { |slot| slot.begin.strftime("%H:%M") == @selected_start }
    @busy_slots = []
    @unavailable_lineup_ids = []
    return if @slots.empty? || !@booking.boat

    boat_periods = Booking.holding_slot.where(boat_id: @booking.boat_id)
                          .where("starts_at < ? AND ends_at > ?", @slots.last.end, @slots.first.begin)
                          .pluck(:starts_at, :ends_at)
    boat_periods.concat(TrainingPlan.where(boat_id: @booking.boat_id)
                                   .overlapping(@slots.first.begin, @slots.last.end).pluck(:starts_at, :ends_at))
    @busy_slots = @slots.select do |slot|
      !@booking.boat.ready? || boat_periods.any? { |start, finish| start < slot.end && finish > slot.begin }
    end
    load_unavailable_lineup if @selected_slot && !@busy_slots.include?(@selected_slot)
  end

  def load_unavailable_lineup
    starts_at = @selected_slot.begin
    ends_at = @selected_slot.end
    booked = Booking.holding_slot.where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
    training = TrainingPlan.overlapping(starts_at, ends_at)
    teammate_ids = @teammates.select(:id)
    busy_bookings = BookingParticipant.where(booking: booked, user_id: teammate_ids).distinct.pluck(:user_id)
    busy_training = TrainingAssignment.where(training_plan: training, user_id: teammate_ids).distinct.pluck(:user_id)
    @unavailable_lineup_ids = busy_bookings | busy_training
  end

  def calendar_date(value)
    Date.iso8601(value) if value.is_a?(String) && value.match?(/\A\d{4}-\d{2}-\d{2}\z/)
  rescue Date::Error
    nil
  end

  def use_booking_time_zone(&action)
    Time.use_zone(Booking::TIME_ZONE, &action)
  end
end

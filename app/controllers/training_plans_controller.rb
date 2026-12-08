class TrainingPlansController < ApplicationController
  before_action :require_sign_in
  around_action { |_, action| Time.use_zone(Booking::TIME_ZONE, &action) }
  before_action :require_coach, except: :index
  before_action :load_plan, only: [:edit, :update, :destroy]
  before_action :load_roster, only: [:new, :create, :edit, :update]

  def index
    bookings = Booking.not_cancelled.approved.includes(:boat, :cox, :participants)
    plans = TrainingPlan.active
    @schedule_date = training_date(params[:date])
    if @schedule_date
      day = @schedule_date.in_time_zone...@schedule_date.tomorrow.in_time_zone
      plans = plans.where(starts_at: day)
      bookings = bookings.where(starts_at: day)
    end

    if current_user.coach?
      plans = plans.includes(:athletes, :boat, :cox, :coach)
    else
      assignments = TrainingAssignment.where(user: current_user, training_plan: plans)
                                      .preload(training_plan: [:boat, :cox, :athletes]).to_a
      @assignments = assignments.index_by(&:training_plan_id)
      plans = assignments.map(&:training_plan)
      lineup = BookingParticipant.where(user_id: current_user.id).select(:booking_id)
      bookings = bookings.where(requester: current_user).or(bookings.where(id: lineup))
      TrainingAssignment.where(id: assignments.map(&:id), seen_at: nil).update_all(seen_at: Time.current)
    end
    @events = (plans.to_a + bookings.to_a).sort_by { |event| [event.starts_at, event.class.name, event.id] }
  end

  def availability
    date = training_date(params[:date])
    return head :unprocessable_entity unless date && params[:boat_id].present?

    plan = TrainingPlan.where(coach: current_user).find(params[:plan_id]) if params[:plan_id].present?
    others = TrainingPlan.where.not(id: plan&.id)
    busy = others.where(coach_id: plan&.coach_id || current_user.id).or(others.where(boat_id: params[:boat_id]))
    now = Time.current
    window_end = now + Booking::ADVANCE_WINDOW

    day_start = date.in_time_zone
    day_end = date.tomorrow.in_time_zone
    periods = busy.overlapping(day_start, day_end).order(:starts_at, :ends_at).pluck(:starts_at, :ends_at)
    slots = Booking.slots_on(date).map do |slot|
      outside_window = slot.begin <= now || slot.begin > window_end
      occupied = periods.any? { |start, finish| start < slot.end && finish > slot.begin }
      { start: slot.begin.strftime("%H:%M"), unavailable: outside_window || occupied }
    end
    selected_slot = training_slot(date, params[:slot])
    unavailable_ids = if selected_slot
      training = others.overlapping(selected_slot.begin, selected_slot.end)
      TrainingAssignment.where(training_plan: training).distinct.pluck(:user_id)
    else
      []
    end

    busy_periods = periods.map do |start, finish|
      [start < day_start ? "00:00" : start.strftime("%H:%M"), finish >= day_end ? "24:00" : finish.strftime("%H:%M")]
    end

    response.headers["Cache-Control"] = "no-store"
    render json: {
      slots: slots,
      busy_periods: busy_periods.uniq,
      time_conflict: slots.any? { |slot| slot[:start] == params[:slot] && slot[:unavailable] },
      unavailable_athlete_ids: unavailable_ids
    }
  end

  def new
    @plan = TrainingPlan.new
    @schedule = {}
  end

  def create
    @plan = TrainingPlan.new(coach: current_user)
    save_plan("Training plan assigned.")
  end

  def edit
    unless @plan.editable?
      return redirect_to training_plans_path, alert: "Only upcoming training can be edited."
    end

    date = @plan.starts_at.to_date
    slot = training_slot(date, @plan.starts_at.strftime("%R"))
    @schedule = { date: date.iso8601, slot: (slot.begin.strftime("%R") if slot&.end == @plan.ends_at) }
  end

  def update
    save_plan("Training plan updated.")
  end

  def destroy
    if @plan.cancel
      redirect_to training_plans_path, status: :see_other, notice: "Training plan cancelled."
    else
      redirect_to training_plans_path, status: :see_other, alert: "Only upcoming training can be cancelled."
    end
  end

  private

  def load_plan
    @plan = TrainingPlan.where(coach: current_user).find(params[:id])
  end

  def save_plan(notice)
    attributes = params.require(:training_plan).permit(:title, :instructions, :date, :slot, :boat_id, :cox_id, athlete_ids: [])
    @selected_athlete_ids = Array(attributes.delete(:athlete_ids)).compact_blank
    @schedule = attributes.extract!(:date, :slot)
    date = training_date(@schedule[:date])
    slot = training_slot(date, @schedule[:slot])
    if !slot
      @plan.assign_attributes(attributes)
      @plan.errors.add(:base, date ? "Choose one of the listed time slots." : "Choose a valid training date.")
    elsif @plan.assign(@selected_athlete_ids, attributes.merge(starts_at: slot.begin, ends_at: slot.end))
      return redirect_to training_plans_path, status: :see_other, notice: notice
    end

    render @plan.persisted? ? :edit : :new, status: :unprocessable_entity
  end

  def training_slot(date, value)
    return unless date

    Booking.slots_on(date).find { |slot| slot.begin.strftime("%R") == value }
  end

  def training_date(value)
    Date.iso8601(value) if value.is_a?(String) && value.match?(/\A\d{4}-\d{2}-\d{2}\z/)
  rescue Date::Error
    nil
  end

  def require_coach
    head :forbidden unless current_user.coach?
  end

  def load_roster
    @boats = Boat.where(ready: true).or(Boat.where(id: @plan&.boat_id)).order(:name, :id)
    @roster = User.where(role: [:crew, :captain]).includes(:college).order(:college_id, :name, :id)
  end
end

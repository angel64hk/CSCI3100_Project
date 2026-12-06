class TrainingPlansController < ApplicationController
  before_action :require_sign_in
  around_action { |_, action| Time.use_zone(Booking::TIME_ZONE, &action) }
  before_action :require_coach, except: :index
  before_action :load_roster, except: :index

  def index
    bookings = Booking.approved.where(cancelling_plan_id: nil).includes(:boat, requester: :college)
    if current_user.coach?
      plans = TrainingPlan.includes(:athletes)
    else
      assignments = TrainingAssignment.where(user: current_user).preload(:training_plan).to_a
      @assignments = assignments.index_by(&:training_plan_id)
      plans = assignments.map(&:training_plan)
      lineup = BookingParticipant.where(user_id: current_user.id).select(:booking_id)
      bookings = bookings.where(requester: current_user).or(bookings.where(id: lineup))
      TrainingAssignment.where(id: assignments.map(&:id), seen_at: nil).update_all(seen_at: Time.current)
    end
    @events = (plans.to_a + bookings.to_a).sort_by { |event| [event.starts_at, event.class.name, event.id] }
  end

  def new
    @plan = TrainingPlan.new
  end

  def create
    attributes = params.require(:training_plan).permit(:title, :instructions, :starts_at, :ends_at, athlete_ids: [])
    ids = attributes.delete(:athlete_ids)
    @plan = TrainingPlan.new(attributes.merge(coach: current_user))
    if @plan.assign(ids)
      redirect_to training_plans_path, notice: "Training plan assigned."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def require_coach
    head :forbidden unless current_user.coach?
  end

  def load_roster
    @roster = User.where(role: [:crew, :captain]).includes(:college).order(:college_id, :name, :id)
  end
end

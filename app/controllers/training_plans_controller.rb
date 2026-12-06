class TrainingPlansController < ApplicationController
  before_action :require_sign_in
  around_action { |_, action| Time.use_zone(Booking::TIME_ZONE, &action) }
  before_action :require_coach, except: :index
  before_action :load_roster, except: :index

  def index
    if current_user.coach?
      @plans = TrainingPlan.includes(:coach, :athletes).order(starts_at: :desc, id: :desc)
      return
    end

    @now = Time.current
    assignments = TrainingAssignment.where(user: current_user).joins(:training_plan)
                                    .preload(training_plan: :coach).order("training_plans.starts_at", :id).to_a
    upcoming, started = assignments.partition { |assignment| assignment.training_plan.starts_at > @now }
    active, finished = started.partition { |assignment| assignment.training_plan.ends_at > @now }
    @sections = { "Upcoming training" => upcoming, "In progress" => active, "Finished training" => finished.reverse }
    TrainingAssignment.where(id: assignments.select { |assignment| assignment.seen_at.nil? }.map(&:id), seen_at: nil)
                      .update_all(seen_at: @now)
    render :schedule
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

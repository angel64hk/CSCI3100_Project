class TrainingPlansController < ApplicationController
  before_action :require_sign_in
  around_action { |_, action| Time.use_zone(Booking::TIME_ZONE, &action) }
  before_action :require_coach, except: :index
  before_action :load_roster, except: :index

  def index
    plans = current_user.coach? ? TrainingPlan.all : TrainingPlan.for_athletes(current_user.id)
    @plans = plans.includes(:coach, :athletes).order(starts_at: :desc, id: :desc)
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

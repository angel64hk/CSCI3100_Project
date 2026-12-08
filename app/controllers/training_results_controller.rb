class TrainingResultsController < ApplicationController
  before_action :require_sign_in

  def update
    return head :forbidden unless current_user.crew? || current_user.captain?

    assignment = TrainingAssignment.where(user: current_user, training_plan: TrainingPlan.active).find(params[:id])
    assignment.assign_attributes(params.require(:training_assignment).permit(:split_time, :feedback))
    if assignment.save(context: :result)
      redirect_to training_plans_path(anchor: "assignment-#{assignment.id}"), status: :see_other, notice: "Training result saved."
    else
      flash.now[:alert] = assignment.errors.full_messages.to_sentence
      @assignment = assignment
      render :edit, status: :unprocessable_entity
    end
  end
end

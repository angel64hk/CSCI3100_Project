class BoatsController < ApplicationController
  before_action :require_sign_in

  def index
    @boats = Boat.preload(boat_reports: :reporter).order(:name)
  end

  def report
    return head :forbidden unless current_user.crew?

    result = BoatReport.submit(boat: Boat.find(params[:id]), reporter: current_user, note: params[:note])
    if result.persisted?
      redirect_to boats_path, status: :see_other, notice: "Maintenance report submitted."
    else
      redirect_to boats_path, status: :see_other, alert: result.errors.full_messages.to_sentence
    end
  end
end

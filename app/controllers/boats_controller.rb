class BoatsController < ApplicationController
  before_action :require_sign_in

  def index
    @captains = User.captain.includes(:college).order(:name, :id) if current_user.coach?
    @boat_status = params[:status].presence_in(%w[ready maintenance])
    @boats = Boat.preload(boat_reports: [:reporter, :captain, :assigned_by]).order(:name)
    @boats = @boats.where(ready: @boat_status == "ready") if @boat_status
  end

  def report
    return head :forbidden unless current_user.can_report_boat?

    result = BoatReport.submit(boat: Boat.find(params[:id]), reporter: current_user, note: params[:note])
    if result.persisted?
      redirect_to boats_path, status: :see_other, notice: "Maintenance report submitted."
    else
      redirect_to boats_path, status: :see_other, alert: result.errors.full_messages.to_sentence
    end
  end
end

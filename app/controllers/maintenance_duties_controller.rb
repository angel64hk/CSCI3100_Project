class MaintenanceDutiesController < ApplicationController
  before_action :require_sign_in
  before_action :require_coach, only: [:assign, :restore, :reject_repair]
  before_action :load_report

  def assign
    captain = User.captain.find_by(id: params[:captain_id])
    transition do
      if @report.captain_id?
        "This duty has already been assigned."
      elsif captain.nil?
        "Choose a college captain."
      else
        @report.update!(captain: captain, assigned_by: current_user)
        nil
      end
    end
  end

  def complete
    return head :forbidden unless current_user.captain? && @report.captain_id == current_user.id

    transition do
      if @report.completed_at?
        "This duty is already complete."
      elsif params[:completion_note].blank?
        "Describe the work and the boat’s condition."
      else
        @report.update!(completion_note: params[:completion_note], completed_at: Time.current)
        nil
      end
    end
  end

  def restore
    transition do
      if @report.completed_at?
        @report.update!(restored_at: Time.current)
        boat = @report.boat
        boat.update!(ready: true) unless boat.boat_reports.exists?(restored_at: nil)
        nil
      else
        "The assigned captain must complete the duty first."
      end
    end
  end

  def reject_repair
    note = params.permit(:return_note)[:return_note].to_s.strip.presence
    transition do
      if @report.completed_at?
        @report.update!(completed_at: nil, return_note: note)
        nil
      else
        "The assigned captain must complete the duty first."
      end
    end
  end

  private

  def require_coach
    head :forbidden unless current_user.coach?
  end

  def load_report
    @report = BoatReport.find(params[:id])
  end

  def transition
    error = @report.boat.with_lock do
      @report.reload
      if @report.boat.ready? || @report.restored_at?
        "This maintenance report is closed."
      else
        yield
      end
    end
    redirect_to boats_path, status: :see_other, flash: error ? { alert: error } : { notice: "Maintenance status updated." }
  end
end

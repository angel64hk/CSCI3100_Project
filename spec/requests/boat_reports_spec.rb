require "rails_helper"

RSpec.describe "Boat maintenance reports", type: :request do
  let(:college) { College.create!(name: "Shaw") }
  let(:boat) { Boat.create!(name: "Silver Egret") }

  def sign_in(role)
    user = User.create!(name: role.to_s, role: role, college: college, email: "#{role}@example.test",
                        password: "test-password")
    post sign_in_path, params: { email: user.email, password: "test-password" }
    user
  end

  def maintenance_dot_visible?
    get boats_path
    response.parsed_body.at_css("nav a[href='#{boats_path}'] .notification-dot").present?
  end

  it "records the crew member and note, blocks duplicate reports, and shows the status to all roles" do
    crew = sign_in(:crew)
    post report_boat_path(boat), params: { note: " " }
    expect(boat.reload).to be_ready
    expect(BoatReport.count).to eq(0)
    post report_boat_path(boat), params: { note: "Loose foot stretcher" }
    expect(BoatReport.sole).to have_attributes(boat: boat, reporter: crew, note: "Loose foot stretcher")
    expect(boat.reload).not_to be_ready
    expect { post report_boat_path(boat), params: { note: "Duplicate" } }.not_to change(BoatReport, :count)
    follow_redirect!
    expect(response.body).to include("Maintenance required")
    [:captain, :coach].each do |role|
      sign_in(role)
      get boats_path
      expect(response.body).to include("Maintenance required")
      expect(response.body).not_to include("Report a problem")
    end
  end

  it "rejects reports by guests and coaches" do
    post report_boat_path(boat), params: { note: "Loose fitting" }
    expect(response).to redirect_to(sign_in_path)
    sign_in(:coach)
    post report_boat_path(boat), params: { note: "Loose fitting" }
    expect(response).to have_http_status(:forbidden)
    expect(boat.reload).to be_ready
    expect(BoatReport.count).to eq(0)
  end

  it "lets a captain report, the coach assign, the assignee complete, and the coach restore" do
    reporter = sign_in(:captain)
    post report_boat_path(boat), params: { note: "Damaged rudder" }
    expect(maintenance_dot_visible?).to be(false)
    report = BoatReport.sole
    expect(report.reporter).to eq(reporter)
    assignee = User.create!(name: "Kai", role: :captain, college: college,
                            email: "kai@example.test", password: "test-password")
    patch assign_maintenance_duty_path(report), params: { captain_id: assignee.id }
    expect(response).to have_http_status(:forbidden)
    coach = sign_in(:coach)
    expect(maintenance_dot_visible?).to be(true)
    patch assign_maintenance_duty_path(report), params: { captain_id: coach.id }
    expect(report.reload.captain).to be_nil
    patch assign_maintenance_duty_path(report), params: { captain_id: assignee.id }
    expect(report.reload).to have_attributes(captain: assignee, assigned_by: coach)
    expect(maintenance_dot_visible?).to be(false)
    patch restore_maintenance_duty_path(report)
    expect(boat.reload).not_to be_ready

    post sign_in_path, params: { email: reporter.email, password: "test-password" }
    expect(maintenance_dot_visible?).to be(false)
    patch complete_maintenance_duty_path(report), params: { completion_note: "Done" }
    expect(response).to have_http_status(:forbidden)
    post sign_in_path, params: { email: assignee.email, password: "test-password" }
    expect(maintenance_dot_visible?).to be(true)
    expect(response.body).to include("Mark duty completed")
    patch complete_maintenance_duty_path(report), params: { completion_note: " " }
    expect(report.reload.completed_at).to be_nil
    patch complete_maintenance_duty_path(report), params: { completion_note: "Replaced rudder; steering checked." }
    expect(report.reload.completed_at).to be_present
    expect(maintenance_dot_visible?).to be(false)
    expect(boat.reload).not_to be_ready
    patch restore_maintenance_duty_path(report)
    expect(response).to have_http_status(:forbidden)
    post sign_in_path, params: { email: coach.email, password: "test-password" }
    expect(maintenance_dot_visible?).to be(true)
    patch restore_maintenance_duty_path(report)
    expect(boat.reload).to be_ready
    expect(report.reload.restored_at).to be_present
    expect(maintenance_dot_visible?).to be(false)
  end
end

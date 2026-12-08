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

  describe "reporting faults and viewing boat status" do
    it "records the crew member and note, accepts additional reports, and shows the status to all roles" do
      crew = sign_in(:crew)
      post report_boat_path(boat), params: { note: " " }
      expect(boat.reload).to be_ready
      expect(BoatReport.count).to eq(0)
      post report_boat_path(boat), params: { note: "Loose foot stretcher" }
      expect(BoatReport.sole).to have_attributes(boat: boat, reporter: crew, note: "Loose foot stretcher")
      expect(boat.reload).not_to be_ready
      expect { post report_boat_path(boat), params: { note: "Loose seat" } }.to change(BoatReport, :count).by(1)
      expect(boat.reload).not_to be_ready
      follow_redirect!
      expect(response.body).to include("Maintenance required", "Awaiting coach action")
      [:captain, :coach].each do |role|
        sign_in(role)
        get boats_path
        expect(response.body).to include("Maintenance required", "Awaiting coach action")
        expect(response.body).to include("Loose foot stretcher", "Loose seat")
        expect(response.body.include?("Report a problem")).to eq(role == :captain)
      end
    end

    it "filters the boat roster by availability and keeps open reports with their boat" do
      ready = Boat.create!(name: "Kestrel")
      sign_in(:crew)
      post report_boat_path(boat), params: { note: "Loose foot stretcher" }

      { "ready" => [ready.display_name], "maintenance" => [boat.display_name],
        "" => [ready.display_name, boat.display_name] }.each do |status, names|
        get boats_path, params: { status: status }
        expect(response.parsed_body.css(".boat-roster-item h2").map(&:text)).to eq(names)
        expect(response.body.include?("Loose foot stretcher")).to eq(status != "ready")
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
  end

  describe "assigning and reviewing repairs" do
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
      patch reject_repair_maintenance_duty_path(report)
      follow_redirect!
      expect(response.parsed_body.at_css('[role="alert"]').text).to include("must complete the duty first")
      patch restore_maintenance_duty_path(report)
      expect(boat.reload).not_to be_ready

      post sign_in_path, params: { email: reporter.email, password: "test-password" }
      expect(maintenance_dot_visible?).to be(false)
      patch complete_maintenance_duty_path(report), params: { completion_note: "Done" }
      expect(response).to have_http_status(:forbidden)
      expect(report.reload).to have_attributes(completed_at: nil, completion_note: nil)
      get root_path
      expect(response.body).not_to include("My maintenance duties")
      post sign_in_path, params: { email: assignee.email, password: "test-password" }
      expect(maintenance_dot_visible?).to be(true)
      expect(response.body).to include("Mark duty completed")
      patch complete_maintenance_duty_path(report), params: { completion_note: " " }
      expect(report.reload.completed_at).to be_nil
      get root_path
      expect(response.body).not_to include("Damaged rudder", "Mark duty completed")
      get boats_path
      expect(response.body).to include("Damaged rudder", "Awaiting repair", "Mark duty completed")
      patch complete_maintenance_duty_path(report), params: { completion_note: "Replaced rudder; steering checked." }
      expect(response).to redirect_to(boats_path)
      follow_redirect!
      expect(response.body).to include("Completion record", "Replaced rudder; steering checked.", "Repair completed, awaiting coach action")
      expect(report.reload.completed_at).to be_present
      expect(maintenance_dot_visible?).to be(false)
      expect(boat.reload).not_to be_ready
      patch reject_repair_maintenance_duty_path(report), params: { return_note: "Unauthorized note" }
      expect(response).to have_http_status(:forbidden)
      expect(report.reload).to have_attributes(return_note: nil)
      expect(report.completed_at).to be_present
      patch restore_maintenance_duty_path(report)
      expect(response).to have_http_status(:forbidden)
      post sign_in_path, params: { email: coach.email, password: "test-password" }
      patch reject_repair_maintenance_duty_path(report), params: { return_note: "Check the steering under load." }
      expect(report.reload).to have_attributes(completed_at: nil, restored_at: nil,
                                               completion_note: "Replaced rudder; steering checked.",
                                               return_note: "Check the steering under load.")
      expect(boat.reload).not_to be_ready
      post sign_in_path, params: { email: assignee.email, password: "test-password" }
      expect(maintenance_dot_visible?).to be(true)
      expect(response.parsed_body.text).to include("Coach’s return note: Check the steering under load.")
      patch complete_maintenance_duty_path(report), params: { completion_note: "Rudder reseated and steering retested." }
      expect(report.reload.completed_at).to be_present
      post sign_in_path, params: { email: coach.email, password: "test-password" }
      other_report = BoatReport.submit(boat: boat, reporter: reporter, note: "Loose seat")
      expect(maintenance_dot_visible?).to be(true)
      expect(response.body).to include("Approve repair", "Send back for repair")
      patch restore_maintenance_duty_path(report)
      expect(boat.reload).not_to be_ready
      expect(other_report.reload.restored_at).to be_nil

      patch assign_maintenance_duty_path(other_report), params: { captain_id: assignee.id }
      post sign_in_path, params: { email: assignee.email, password: "test-password" }
      patch complete_maintenance_duty_path(other_report), params: { completion_note: "Seat tightened." }
      post sign_in_path, params: { email: coach.email, password: "test-password" }
      patch restore_maintenance_duty_path(other_report)
      expect(boat.reload).to be_ready
      expect(report.reload.restored_at).to be_present
      expect(maintenance_dot_visible?).to be(false)
    end
  end
end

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

  it "rejects reports by guests, captains and coaches" do
    post report_boat_path(boat), params: { note: "Loose fitting" }
    expect(response).to redirect_to(sign_in_path)
    [:captain, :coach].each do |role|
      sign_in(role)
      post report_boat_path(boat), params: { note: "Loose fitting" }
      expect(response).to have_http_status(:forbidden)
    end
    expect(boat.reload).to be_ready
    expect(BoatReport.count).to eq(0)
  end
end

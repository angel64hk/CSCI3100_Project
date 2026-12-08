require "rails_helper"

RSpec.describe BoatReport, type: :model do
  let(:boat) { Boat.create!(name: "Kingfisher", ready: true) }
  let(:college) { College.create!(name: "Shaw") }

  %i[crew captain].each do |role|
    it "records a #{role} report and takes the boat out of service" do
      reporter = User.create!(name: role.to_s, college: college, role: role)

      report = described_class.submit(boat: boat, reporter: reporter, note: "Loose seat")

      expect(report.reload).to have_attributes(reporter: reporter, note: "Loose seat")
      expect(boat.reload).not_to be_ready
    end
  end

  it "rejects a coach's report and keeps the boat ready" do
    coach = User.create!(name: "Sam", college: college, role: :coach)

    expect do
      report = described_class.submit(boat: boat, reporter: coach, note: "Loose seat")
      expect(report.errors[:base]).to include("Only crew members and captains can report a boat.")
    end.not_to change(described_class, :count)
    expect(boat.reload).to be_ready
  end
end

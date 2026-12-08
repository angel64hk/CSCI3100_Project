require "rails_helper"

RSpec.describe TrainingPlan, type: :model do
  let(:college) { College.create!(name: "Harbour") }
  let(:other_college) { College.create!(name: "Shaw") }
  let(:coach) { User.create!(name: "Sam", role: :coach, college: college) }
  let(:cox) { User.create!(name: "Taylor", role: :captain, college: other_college) }
  let(:rowers) do
    [college, other_college].flat_map do |team|
      %w[One Two].map { |name| User.create!(name: "#{team.name} #{name}", role: :crew, college: team) }
    end
  end
  let(:slot) { Booking.slots_on(Time.find_zone!(Booking::TIME_ZONE).today.tomorrow).first }
  subject(:plan) do
    described_class.new(title: "Water training", coach: coach, cox: cox, boat: Boat.create!(name: "Kingfisher"),
                        starts_at: slot.begin, ends_at: slot.end)
  end

  it "saves a lineup with rowers and a cox from multiple colleges" do
    expect(plan.assign(rowers.map(&:id))).to be(true)
    expect(plan.reload.athletes).to match_array([*rowers, cox])
  end

  it "refuses a coach in the lineup without saving assignments" do
    invalid_rowers = rowers.first(3) + [coach]

    expect(plan.assign(invalid_rowers.map(&:id))).to be(false)
    expect(plan.errors[:athletes]).to include("must include eligible crew members or captains")
    expect(plan).to be_new_record
    expect(TrainingAssignment.count).to eq(0)
  end
end

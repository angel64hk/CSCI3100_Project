require "rails_helper"

RSpec.describe "Training plans", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:college) { College.create!(name: "Shaw") }
  let(:coach) { account(:coach, "Sam") }
  let(:captain) { account(:captain, "Kai") }
  let(:crew) { %w[A B C D].map { |name| account(:crew, name) } }
  let(:boat) { Boat.create!(name: "Egret") }
  let(:training_cox) { account(:captain, "Training Cox") }
  let(:boat_training) { { boat_id: boat.id, cox_id: training_cox.id, athlete_ids: [captain.id, *crew.first(3).map(&:id)] } }
  let(:start) { Booking.slots_on(Date.tomorrow + 1.day).first.begin }
  let(:attributes) do
    boat_training.merge(title: "Water training", date: start.to_date.iso8601, slot: start.strftime("%R"))
  end

  def account(role, name)
    User.create!(role: role, name: name, college: college, email: "#{name.parameterize}@example.test", password: "test-password")
  end

  def login(user)
    post sign_in_path, params: { email: user.email, password: "test-password" }
  end

  def request_boat(time)
    Booking.request(boat: boat, requester: captain, cox: captain, participants: crew,
                    starts_at: time, ends_at: time + Booking::SLOT_LENGTH)
  end

  describe "the coach's training form" do
    it "offers eligible rowers and coxes from multiple colleges to the coach" do
      other_college = College.create!(name: "Harbour")
      visiting_captain = User.create!(name: "Taylor", role: :captain, college: other_college)
      visiting_rower = User.create!(name: "Rae", role: :crew, college: other_college)
      rowers = [captain, *crew, visiting_captain, visiting_rower]
      login(coach)

      get new_training_plan_path
      expect(response).to have_http_status(:ok)

      form = response.parsed_body.at_css("[data-training-lineup]")
      cox_ids = form.css("#training_plan_cox_id option").map { |option| option["value"] }.reject(&:blank?)
      rower_ids = form.css('input[type="checkbox"]').map { |input| input["value"] }
      expect(cox_ids).to contain_exactly(captain.id.to_s, visiting_captain.id.to_s)
      expect(rower_ids).to match_array(rowers.map { |user| user.id.to_s })
    end

    it "rejects assigning training without a boat and prevents removing a saved plan's boat" do
      login(coach)
      get new_training_plan_path
      expect(response.parsed_body.at_css("select#training_plan_boat_id[required]")).to be_present

      expect { post training_plans_path, params: { training_plan: attributes.except(:boat_id) } }
        .not_to change(TrainingPlan, :count)
      expect(response.parsed_body.at_css('[role="alert"]').text).to include("Boat must be selected")

      post training_plans_path, params: { training_plan: attributes }
      plan = TrainingPlan.sole
      patch training_plan_path(plan), params: { training_plan: attributes.merge(boat_id: "") }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(plan.reload.boat).to eq(boat)
    end

    it "rejects the wrong number of trainees without cancelling a boat booking" do
      booking = request_boat(start)
      expect(booking).to be_persisted
      login(coach)

      expect { post training_plans_path, params: { training_plan: attributes.merge(athlete_ids: [crew.first.id, captain.id]) } }
        .not_to change(TrainingPlan, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.at_css('[role="alert"]').text).to include("must include exactly 4 people")
      expect(booking.reload).to be_pending
      expect(booking).not_to be_cancelled
    end

    it "requires a separate captain as cox for boat training and includes the cox in their schedule" do
      login(coach)
      [nil, crew.last.id, captain.id].each do |invalid_cox|
        expect { post training_plans_path, params: { training_plan: attributes.merge(boat_training).merge(cox_id: invalid_cox) } }
          .not_to change(TrainingPlan, :count)
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body.at_css('[role="alert"]').text).to include("Cox must")
      end

      post training_plans_path, params: { training_plan: attributes.merge(boat_training) }
      expect(response).to redirect_to(training_plans_path)
      expect(TrainingPlan.sole.cox).to eq(training_cox)
      login(training_cox)
      get training_plans_path
      expect(response.parsed_body.at_css("li.booking").text).to include("Boat: Egret (4+)", "Cox: Training Cox")
    end

    it "requires a valid date and preset slot and derives both training times" do
      login(coach)
      [{ date: "2026-02-30" }, { date: "" }, { slot: "" }, { slot: "07:15" },
       { slot: nil, start_time: "11:00", end_time: "10:00" }].each do |invalid|
        expect { post training_plans_path, params: { training_plan: attributes.merge(invalid) } }
          .not_to change(TrainingPlan, :count)
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body.css('.training-form input[type="time"]')).to be_empty
      end

      post training_plans_path, params: { training_plan: attributes.merge(start_time: "11:00", end_time: "10:00") }
      expect(TrainingPlan.sole).to have_attributes(starts_at: start, ends_at: start + Booking::SLOT_LENGTH)
    end

    it "permits boat training at the one-week boundary but rejects the next slot" do
      travel_to(start - Booking::ADVANCE_WINDOW) do
        login(coach)
        date = start.to_date.iso8601
        get availability_training_plans_path, params: { date: date, boat_id: boat.id }
        expect(response.parsed_body.fetch("slots").first(2).pluck("unavailable")).to eq([false, true])

        expect { post training_plans_path, params: { training_plan: attributes.merge(boat_training).merge(slot: "08:30") } }
          .not_to change(TrainingPlan, :count)
        expect(response.parsed_body.at_css('[role="alert"]').text).to eq("Boat training can only be assigned up to one week ahead.")

        post training_plans_path, params: { training_plan: attributes.merge(boat_training) }
        expect(response).to redirect_to(training_plans_path)
        expect(TrainingPlan.sole.starts_at).to eq(start)
      end
    end

    it "prevents a captain from assigning training" do
      login(captain)
      expect { post training_plans_path, params: { training_plan: attributes } }.not_to change(TrainingPlan, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "rejects an ineligible or missing assignee" do
      login(coach)
      [[], [captain.id, coach.id]].each do |ids|
        expect { post training_plans_path, params: { training_plan: attributes.merge(athlete_ids: ids) } }
          .not_to change(TrainingPlan, :count)
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe "training and booking conflicts" do
    it "preserves the approval history, releases the boat, and rejects an overlap for the same coach" do
      booking = request_boat(start)
      expect(booking.decide(coach: coach, decision: "approved")).to be(true)
      adjacent = request_boat(start + Booking::SLOT_LENGTH)
      login(coach)
      post training_plans_path, params: { training_plan: attributes }
      expect(TrainingPlan.sole.starts_at).to eq(start)
      expect(booking.reload.current_status).to eq("cancelled")
      expect(booking.reviewer).to eq(coach)
      expect(Booking.holding_slot).to contain_exactly(adjacent)
      expect(request_boat(start).errors[:participants]).to include("include someone assigned to training during this time")
      original = TrainingPlan.sole
      other_athlete = account(:crew, "Reserve")
      overlapping_plan = attributes.merge(boat_id: boat.id, cox_id: training_cox.id,
                                          athlete_ids: [other_athlete.id, *crew.first(3).map(&:id)])
      expect { post training_plans_path, params: { training_plan: overlapping_plan } }
        .not_to change(TrainingPlan, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.at_css('[role="alert"]').text).to eq("You already have training scheduled during this time.")
      expect(original.reload.cancelled_at).to be_nil
      expect(adjacent.reload).not_to be_cancelled
      login(crew.last)
      get training_plans_path
      expect(response.parsed_body.css("li.booking")).to be_empty
    end

    it "prioritizes training over pending and approved bookings on the boat, even for a different lineup" do
      approved = request_boat(start)
      expect(approved.decide(coach: coach, decision: "approved")).to be(true)
      pending = request_boat(start + Booking::SLOT_LENGTH)
      expect(pending).to be_persisted
      other_athletes = %w[Other Reserve Extra Spare].map { |name| account(:crew, name) }
      login(coach)
      plan = attributes.merge(boat_id: boat.id, cox_id: training_cox.id, athlete_ids: other_athletes.map(&:id))

      [approved, pending].each do |booking|
        post training_plans_path, params: { training_plan: plan.merge(slot: booking.starts_at.in_time_zone(Booking::TIME_ZONE).strftime("%R")) }
        expect(response).to redirect_to(training_plans_path)
        expect(booking.reload.cancelling_plan.boat).to eq(boat)
        expect(booking.current_status).to eq("cancelled")
        expect(booking).to be_decision_unread
      end
      expect(approved.reviewer).to eq(coach)

      login(account(:coach, "Morgan"))
      expect { post training_plans_path, params: { training_plan: plan.merge(boat_training) } }
        .not_to change(TrainingPlan, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.at_css('[role="alert"]').text).to eq("This time conflicts with an existing coach training plan.")
      expect(approved.cancelling_plan.reload.cancelled_at).to be_nil
      expect(request_boat(start).errors[:boat]).to include("is already reserved during this time")
      expect(request_boat(start + 2 * Booking::SLOT_LENGTH)).to be_persisted

      login(captain)
      get new_booking_path, params: { booking: { boat_id: boat.id, date: start.to_date.iso8601 } }
      expect(response.parsed_body.at_css('input[value="07:00"][disabled]')).to be_present
    end

    it "reports reserved times and unavailable participants while excluding the plan being edited" do
      other_coach = account(:coach, "Morgan")
      booked = TrainingPlan.new(coach: other_coach, title: "Water training", starts_at: start,
                                ends_at: start + Booking::SLOT_LENGTH, boat: boat, cox: training_cox)
      expect(booked.assign(boat_training.fetch(:athlete_ids))).to be(true)
      next_slot = start + Booking::SLOT_LENGTH
      other_boat = Boat.create!(name: "Osprey")
      other_lineup = crew.map(&:id)
      adjacent = TrainingPlan.new(coach: other_coach, title: "Adjacent training", boat: other_boat, cox: training_cox,
                                  starts_at: next_slot, ends_at: next_slot + Booking::SLOT_LENGTH)
      expect(adjacent.assign(other_lineup)).to be(true)
      own_slot = start + 3.hours
      own = TrainingPlan.new(coach: coach, title: "Own training", boat: other_boat, cox: training_cox,
                             starts_at: own_slot, ends_at: own_slot + Booking::SLOT_LENGTH)
      expect(own.assign(other_lineup)).to be(true)
      query = { date: start.to_date.iso8601, boat_id: boat.id, slot: "07:00" }

      login(coach)
      get new_training_plan_path
      expect(response.parsed_body.at_css(".training-form")["data-availability-url"]).to eq(availability_training_plans_path)
      get availability_training_plans_path, params: query
      options = response.parsed_body
      expect(options.fetch("slots").first(3).pluck("unavailable")).to eq([true, false, true])
      expect(options.fetch("time_conflict")).to be(true)
      expect(options.fetch("unavailable_athlete_ids")).to match_array(booked.athlete_ids)

      get availability_training_plans_path, params: query.merge(slot: "08:30")
      expect(response.parsed_body.fetch("time_conflict")).to be(false)
      expect(response.parsed_body.fetch("unavailable_athlete_ids")).to match_array(adjacent.athlete_ids)

      login(other_coach)
      get availability_training_plans_path, params: query.merge(plan_id: booked.id)
      expect(response.parsed_body).to include("time_conflict" => false, "unavailable_athlete_ids" => [])

      expect(booked.cancel).to be(true)
      login(coach)
      get availability_training_plans_path, params: query
      expect(response.parsed_body).to include("time_conflict" => false, "unavailable_athlete_ids" => [])

      login(captain)
      get availability_training_plans_path, params: query
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "editing and cancelling saved training" do
    it "prevents another coach from editing or cancelling the original plan" do
      login(coach)
      post training_plans_path, params: { training_plan: attributes }
      plan = TrainingPlan.sole
      login(account(:coach, "Morgan"))

      get edit_training_plan_path(plan)
      expect(response).to have_http_status(:not_found)
      patch training_plan_path(plan), params: { training_plan: attributes.merge(title: "Changed") }
      expect(response).to have_http_status(:not_found)
      delete training_plan_path(plan)
      expect(response).to have_http_status(:not_found)
      expect(plan.reload).to have_attributes(title: attributes[:title], cancelled_at: nil)
    end

    it "lets coaches reschedule and cancel future training while releasing the boat" do
      login(coach)
      post training_plans_path, params: { training_plan: attributes.merge(boat_training) }
      plan = TrainingPlan.sole
      get edit_training_plan_path(plan)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css('input[type="date"]')["value"]).to eq(start.to_date.iso8601)

      patch training_plan_path(plan), params: { training_plan: attributes.merge(boat_training).merge(title: "Updated training") }
      expect(response).to redirect_to(training_plans_path)
      expect(plan.reload.title).to eq("Updated training")

      later = start + Booking::SLOT_LENGTH
      patch training_plan_path(plan), params: { training_plan: attributes.merge(boat_training).merge(
        slot: later.strftime("%R")
      ) }
      expect(response).to redirect_to(training_plans_path)
      expect(plan.reload.starts_at).to eq(later)
      expect(request_boat(start)).to be_persisted
      expect(request_boat(later).errors[:boat]).to include("is already reserved during this time")

      login(captain)
      delete training_plan_path(plan)
      expect(response).to have_http_status(:forbidden)
      login(coach)
      delete training_plan_path(plan)
      expect(response).to redirect_to(training_plans_path)
      expect(plan.reload.cancelled_at).to be_present
      expect(request_boat(later)).to be_persisted
      login(captain)
      get training_plans_path
      expect(response.body).not_to include(plan.title)
    end

    it "keeps the original time, boat and lineup when a reschedule is invalid" do
      login(coach)
      post training_plans_path, params: { training_plan: attributes.merge(boat_training) }
      original = TrainingPlan.sole
      later = start + Booking::SLOT_LENGTH
      reserve = account(:crew, "Reserve")
      replacement = account(:crew, "Replacement")
      later_attributes = { boat_id: boat.id, cox_id: training_cox.id, slot: later.strftime("%R") }
      post training_plans_path, params: { training_plan: attributes.merge(later_attributes).merge(
        title: "Other session", athlete_ids: [reserve.id, *crew.first(3).map(&:id)]
      ) }
      expect(response).to redirect_to(training_plans_path)

      patch training_plan_path(original), params: { training_plan: attributes.merge(later_attributes).merge(
        athlete_ids: [replacement.id, *crew.first(3).map(&:id)], slot: "08:45"
      ) }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.at_css('[role="alert"]').text).to include("Choose one of the listed time slots.")
      expect(TrainingPlan.active.count).to eq(2)
      expect(original.reload).to have_attributes(starts_at: start, ends_at: start + Booking::SLOT_LENGTH, boat_id: boat.id)
      expect(original.athlete_ids).to match_array(boat_training.fetch(:athlete_ids) + [training_cox.id])
      expect(request_boat(start).errors[:boat]).to include("is already reserved during this time")
    end
  end

  describe "searching training plans" do
    it "filters approved bookings and training by Hong Kong date" do
      booking_time = start + Booking::SLOT_LENGTH
      booking = request_boat(booking_time)
      expect(booking.decide(coach: coach, decision: "approved")).to be(true)
      login(coach)
      tomorrow = start.to_date.tomorrow
      [attributes, attributes.merge(date: tomorrow.iso8601)].each do |plan|
        post training_plans_path, params: { training_plan: plan }
        expect(response).to redirect_to(training_plans_path)
      end

      {
        { date: start.to_date.iso8601 } => [start, booking_time],
        { date: tomorrow.iso8601 } => [start + 1.day],
        { date: tomorrow.tomorrow.iso8601 } => [],
        {} => [start, booking_time, start + 1.day]
      }.each do |filters, expected_times|
        get training_plans_path, params: filters
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.css('form.list-filter input[type="date"]').size).to eq(1)
        expect(response.parsed_body.css("form.list-filter select")).to be_empty
        starts = response.parsed_body.css("li.booking").map { |row| Time.iso8601(row.at_css("p time")["datetime"]) }
        expect(starts).to eq(expected_times)
      end
    end
  end

  describe "the personal training schedule" do
    it "shows unread assignments per athlete and lists upcoming sessions earliest first" do
      login(coach)
      later = attributes.merge(title: "Later session", date: (start.to_date + 1.day).iso8601)
      booking = request_boat(start + Booking::SLOT_LENGTH)
      expect(booking.decide(coach: coach, decision: "approved")).to be(true)
      [later, attributes.merge(instructions: "Steady pace")].each { |params| post training_plans_path, params: { training_plan: params } }
      login(captain)
      get root_path
      expect(response.body).to include("New training assignment")
      get training_plans_path
      expect(response.parsed_body.css("li.booking h3").map(&:text))
        .to eq([start, start, start + 1.day].map { |day| day.strftime("%d-%b") })
      expect(response.parsed_body.css("section").map { |section| section.css("li.booking").size }).to eq([2, 1])
      starts = response.parsed_body.css("li.booking").map { |row| Time.iso8601(row.at_css("p time")["datetime"]) }
      expect(starts).to eq([start, start + Booking::SLOT_LENGTH, start + 1.day])
      expect(response.body).not_to include("New training assignment", "Save result")
      login(crew.first)
      get root_path
      expect(response.body).to include("New training assignment")
      login(crew.last)
      get root_path
      expect(response.body).not_to include("New training assignment")
    end

    it "shows each athlete only their own training on the selected Hong Kong date" do
      rae = account(:crew, "Rae")
      mina = account(:captain, "Mina")
      morgan = account(:coach, "Morgan")
      shaw_boat = Boat.create!(name: "Shaw training boat")
      captain_boat = Boat.create!(name: "Captain practice boat")
      other_cox = account(:captain, "Captain Practice Cox")
      reserve_rowers = %w[Ivy Finn Robin].map { |name| account(:crew, name) }
      date = Time.find_zone!(Booking::TIME_ZONE).today.tomorrow

      login(coach)
      post training_plans_path, params: { training_plan: attributes.merge(
        title: "Shaw training", boat_id: shaw_boat.id, date: date.iso8601, athlete_ids: [rae.id, *crew.first(3).map(&:id)]
      ) }

      login(morgan)
      post training_plans_path, params: { training_plan: attributes.merge(
        title: "Captain practice", boat_id: captain_boat.id, date: date.iso8601,
        cox_id: other_cox.id, athlete_ids: [mina.id, *reserve_rowers.map(&:id)]
      ) }

      [[rae, shaw_boat, captain_boat], [mina, captain_boat, shaw_boat]].each do |athlete, own_boat, other_boat|
        login(athlete)
        get training_plans_path, params: { date: date.iso8601 }
        schedule_fields = response.parsed_body.css(".training-day .booking p").map { |field| field.text.squish }
        expect(schedule_fields).to include("Boat: #{own_boat.display_name}")
        expect(schedule_fields).not_to include("Boat: #{other_boat.display_name}")

        get training_plans_path, params: { date: date.tomorrow.iso8601 }
        expect(response.parsed_body.at_css("main").text).to include("No training sessions")
      end
    end

    it "shows approved bookings alongside training and leaves later assignments unread" do
      booking = request_boat(start + Booking::SLOT_LENGTH)
      expect(booking.decide(coach: coach, decision: "approved")).to be(true)
      login(coach)
      [attributes, attributes.merge(title: "Next day", date: start.to_date.tomorrow.iso8601)].each do |plan|
        post training_plans_path, params: { training_plan: plan }
      end

      get training_plans_path
      coach_cards = response.parsed_body.at_css(".training-day").css("li.booking")
      expect(coach_cards.map { |card| card.at_css("h3 time")["datetime"] }).to eq([start.to_date.iso8601] * 2)
      expect(coach_cards.map { |card| card.xpath("./p/strong").map(&:text) })
        .to eq([%w[Time: Boat: Cox: Crew:], %w[Time: Boat: Cox: Crew:]])
      expect(coach_cards.css("details")).to be_empty
      expect(coach_cards.first.at_css(".training-plan-actions a").text).to eq("Edit training plan")
      expect(coach_cards.first.at_css(".training-plan-actions button").text).to eq("Cancel training plan")
      expect(coach_cards.last.at_css(".training-plan-actions")).to be_nil

      [crew.first, captain].each do |athlete|
        login(athlete)
        get training_plans_path, params: { date: start.to_date.iso8601 }
        training_card, booking_card = response.parsed_body.css("li.booking")
        expect(response.parsed_body.css("li.booking").size).to eq(2)
        expect(response.parsed_body.css("li.booking h4")).to be_empty
        expect(training_card.css("strong").map(&:text)).to eq(%w[Time: Boat: Cox: Crew:])
        expect(booking_card.css("strong").map(&:text)).to eq(%w[Time: Boat: Cox: Crew:])
        expect(training_card.text.squish).to include("Time: 07:00–08:30", "Boat: Egret (4+)", "Cox: Training Cox", "Crew: A, B, C, and Kai")
        expect(booking_card.text.squish).to include("Time: 08:30–10:00", "Boat: Egret (4+)", "Cox: Kai", "Crew: A, B, C, and D")
        expect(TrainingAssignment.find_by!(user: athlete, training_plan: TrainingPlan.find_by!(title: "Next day")).seen_at).to be_nil
        get training_plans_path, params: { date: start.to_date.tomorrow.iso8601 }
        expect(response.parsed_body.css("li.booking").size).to eq(1)
        expect(response.parsed_body.at_css("li.booking p time")["datetime"]).to eq((start + 1.day).iso8601)
      end
    end

    it "accepts a personal split with optional feedback only once the session ends" do
      login(coach)
      post training_plans_path, params: { training_plan: attributes }
      assignment = TrainingAssignment.find_by!(user: captain)
      login(captain)
      submit = ->(split) { patch training_result_path(assignment), params: { training_assignment: { split_time: split } } }
      submit.call("1:52.4")
      expect(response).to have_http_status(:unprocessable_entity)
      travel_to(start + Booking::SLOT_LENGTH) do
        get training_plans_path
        expect(response.parsed_body.at_css("li.booking").text).to include("Egret (4+)")
        expect(response.parsed_body.css('li.booking form, li.booking details')).to be_empty
        ["", "0:00", "1:72"].each do |invalid|
          submit.call(invalid)
          expect(response).to have_http_status(:unprocessable_entity)
        end
        submit.call("1:52.4")
        expect(assignment.reload.split_time).to eq("1:52.4")
        login(crew.first)
        own = TrainingAssignment.find_by!(user: crew.first)
        patch training_result_path(own), params: { training_assignment: { split_time: "2:01", feedback: "Steady pace" } }
        expect(own.reload.feedback).to eq("Steady pace")
        submit.call("2:11")
        expect(response).to have_http_status(:not_found)
        expect(assignment.reload.split_time).to eq("1:52.4")
      end
    end
  end
end

# Fictional accounts and records for the course demonstration.
return unless Rails.env.development? || (Rails.env.production? && ENV["ROWING_SEED_DEMO"] == "1")

if Rails.env.production?
  abort "Set DATABASE_URL to the cloud demo database before seeding." if ENV["DATABASE_URL"].blank?
  password = ENV.fetch("ROWING_DEMO_PASSWORD")
else
  password = ENV.fetch("ROWING_DEMO_PASSWORD", "RowingDemo2026")
end

def demo_account(email, name, role, college, password, previous_email: nil)
  user = User.find_by(email: email)
  user ||= User.find_by(email: previous_email, name: name, role: role, college: college) if previous_email
  user ||= User.find_or_initialize_by(name: name, role: role, college: college, email: nil)
  user.assign_attributes(email: email, name: name, role: role, college: college)
  user.password = password if !user.password_digest? || ENV.key?("ROWING_DEMO_PASSWORD")
  user.save!
  user
end

def demo_booking(boat, captain, rowers, slot, coach: nil, decision: nil)
  if slot.end.past?
    # Preserve an expired request for the coach's history view.
    return if Booking.expired.exists?(boat: boat, requester: captain)

    booking = Booking.new(boat: boat, requester: captain, cox: captain, participants: [*rowers, captain],
                          starts_at: slot.begin, ends_at: slot.end, created_at: slot.begin - 1.day,
                          status: :pending)
    booking.save!(context: :demo_history)
    return booking
  end

  booking = Booking.request(boat: boat, requester: captain, cox: captain, participants: rowers,
                            starts_at: slot.begin, ends_at: slot.end)
  raise booking.errors.full_messages.to_sentence unless booking.persisted?
  if decision && !booking.decide(coach: coach, decision: decision)
    raise booking.errors.full_messages.to_sentence
  end
  booking
end

def demo_training(boat, coach, cox, rowers, title, slot, instructions: nil)
  plan = TrainingPlan.new(boat: boat, coach: coach, cox: cox, title: title,
                          starts_at: slot.begin, ends_at: slot.end, instructions: instructions)
  if plan.ends_at.past?
    return if TrainingPlan.exists?(boat: boat, coach: coach, title: title, ends_at: ...Time.current)

    # Historical fixtures need assignments without the future-only scheduling check.
    plan.save!(context: :demo_history)
    plan.athletes = [*rowers, cox]
  elsif !plan.assign(rowers.map(&:id))
    raise plan.errors.full_messages.to_sentence
  end
end

def demo_report(boat, reporter, note, captain: nil, coach: nil, completion_note: nil, return_note: nil, restored: false)
  return if boat.boat_reports.exists?(reporter: reporter, note: note)

  report = BoatReport.submit(boat: boat, reporter: reporter, note: note)
  raise report.errors.full_messages.to_sentence unless report.persisted?
  report.update!(captain: captain, assigned_by: coach, completion_note: completion_note, return_note: return_note,
                 completed_at: (Time.current if completion_note && !return_note),
                 restored_at: (Time.current if restored))
  boat.update!(ready: true) if restored && !boat.boat_reports.exists?(restored_at: nil)
end

def available_demo_date(today, coach, people, boats)
  people_ids = people.map(&:id)
  booking_ids = BookingParticipant.where(user_id: people_ids).select(:booking_id)
  bookings = Booking.holding_slot.where(id: booking_ids).or(Booking.holding_slot.where(boat: boats))
  plans = TrainingPlan.for_athletes(people_ids).or(TrainingPlan.where(coach: coach)).or(TrainingPlan.where(boat: boats))

  (2..6).each do |days_ahead|
    date = today + days_ahead
    slots = Booking.slots_on(date)
    start = slots.first.begin
    finish = slots.last.end
    next if bookings.where("starts_at < ? AND ends_at > ?", finish, start).exists?
    next if plans.overlapping(start, finish).exists?

    return date
  end

  raise "No free demo day in the next week for the seeded boats, coach and lineups."
end

ApplicationRecord.transaction do
  chung_chi = College.find_or_create_by!(name: "Chung Chi College")
  shaw = College.find_or_create_by!(name: "Shaw College")

  captain = demo_account("captain.cc@example.test", "Alex Chan", :captain, chung_chi, password,
                         previous_email: "captain@example.test")
  crew = demo_account("crew.cc@example.test", "Mina Lee", :crew, chung_chi, password,
                      previous_email: "crew@example.test")
  shaw_captain = demo_account("captain.shaw@example.test", "Taylor Wong", :captain, shaw, password)
  shaw_crew = demo_account("crew.shaw@example.test", "Rae Wong", :crew, shaw, password)
  coach = demo_account("coach@example.test", "Sam Lau", :coach, nil, password)

  teammates = %w[Casey Erin Finn Iris Jamie Jordan Morgan].map do |name|
    User.find_or_create_by!(name: "#{name} Chan", role: :crew, college: chung_chi)
  end
  chung_chi_rowers = [crew, *teammates]
  shaw_teammates = %w[Ivy Kai Robin].map do |name|
    User.find_or_create_by!(name: "#{name} Wong", role: :crew, college: shaw)
  end
  shaw_rowers = [shaw_crew, *shaw_teammates]

  boats = %w[Beacon Drift Lark Raven Marlin Albatross Plover Petrel Pintail Tern Finch Tide Swift].to_h do |name|
    boat_class = %w[Tide Swift].include?(name) ? "8+" : "4+"
    [name, Boat.find_or_create_by!(name: "Demo #{name}", boat_class: boat_class)]
  end

  today = Time.find_zone!(Booking::TIME_ZONE).today
  yesterday_slots = Booking.slots_on(today.yesterday)
  four_rowers = chung_chi_rowers.first(4)
  mixed_lineup = [crew, captain, shaw_rowers.first, shaw_rowers.second]

  # The first booking identifies the upcoming set, even after the coach decides it.
  upcoming_demo = Booking.where(boat: boats.fetch("Beacon"), requester: captain,
                                starts_at: today.in_time_zone(Booking::TIME_ZONE)..)
  unless upcoming_demo.exists?
    scheduled_boats = boats.values_at("Beacon", "Drift", "Lark", "Raven", "Marlin", "Tide")
    people = [captain, shaw_captain, *chung_chi_rowers, *shaw_rowers]
    date = available_demo_date(today, coach, people, scheduled_boats)
    slots = Booking.slots_on(date)

    # Pending from both colleges; approved, declined and captain-cancelled.
    demo_booking(boats.fetch("Beacon"), captain, four_rowers, slots[0])
    demo_booking(boats.fetch("Drift"), shaw_captain, shaw_rowers, slots[1])
    demo_booking(boats.fetch("Lark"), captain, four_rowers, slots[2], coach: coach, decision: "approved")
    demo_booking(boats.fetch("Raven"), captain, four_rowers, slots[3], coach: coach, decision: "rejected")
    demo_booking(boats.fetch("Raven"), captain, four_rowers, slots[4]).cancel
    demo_booking(boats.fetch("Tide"), captain, chung_chi_rowers, slots[5], coach: coach, decision: "approved")

    # The coach's saved training cancels this booking through the normal scheduling rules.
    demo_booking(boats.fetch("Marlin"), captain, four_rowers, slots[6])
    demo_training(boats.fetch("Marlin"), coach, shaw_captain, mixed_lineup, "Cross-college technique", slots[6],
                  instructions: "Practise matched catches and review the final three strokes.")
    demo_training(boats.fetch("Tide"), coach, shaw_captain, [captain, *chung_chi_rowers.first(7)],
                  "Eight-seat coordination", slots[7])

    puts "Upcoming booking and training examples: #{date.iso8601} (Hong Kong)."
  end

  # Historical entries cover the coach's expired filter and personal date searches.
  demo_booking(boats.fetch("Raven"), captain, four_rowers, yesterday_slots[0])
  demo_training(boats.fetch("Lark"), coach, shaw_captain, mixed_lineup, "Completed rowing drills", yesterday_slots[5])

  # Each report starts at a different point in the maintenance workflow.
  demo_report(boats.fetch("Albatross"), crew, "Check the loose foot stretcher.")
  demo_report(boats.fetch("Plover"), crew, "Inspect the loose bow ball.", captain: captain, coach: coach)
  demo_report(boats.fetch("Petrel"), captain, "The seat sticks along the tracks.", captain: captain, coach: coach,
              completion_note: "Cleaned the tracks and tested the seat under load.")
  demo_report(boats.fetch("Pintail"), crew, "The steering feels stiff.", captain: captain, coach: coach,
              completion_note: "Cleaned the rudder linkage.", return_note: "Check the steering under load before resubmitting.")
  demo_report(boats.fetch("Tern"), crew, "Tighten the starboard rigger.", captain: captain, coach: coach,
              completion_note: "Tightened and tested the rigger.", restored: true)
end

puts "Demo accounts: captain.cc@example.test, crew.cc@example.test, " \
     "captain.shaw@example.test, crew.shaw@example.test, coach@example.test"

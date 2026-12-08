# Fictional accounts and records for the local course demonstration.
return unless Rails.env.development?

password = ENV.fetch("ROWING_DEMO_PASSWORD", "RowingDemo2026")

def demo_account(email, name, role, college, password)
  user = User.find_or_initialize_by(email: email)
  user.assign_attributes(name: name, role: role, college: college)
  user.password = password if user.new_record? || ENV.key?("ROWING_DEMO_PASSWORD")
  user.save!
  user
end

def demo_booking(boat, captain, rowers, slot, coach: nil, decision: nil)
  existing = Booking.find_by(boat: boat, requester: captain, starts_at: slot.begin)
  return existing if existing

  booking = Booking.request(boat: boat, requester: captain, cox: captain, participants: rowers,
                            starts_at: slot.begin, ends_at: slot.end)
  raise booking.errors.full_messages.to_sentence unless booking.persisted?
  if decision && !booking.decide(coach: coach, decision: decision)
    raise booking.errors.full_messages.to_sentence
  end
  booking
end

def demo_training(boat, coach, cox, rowers, title, slot)
  plan = TrainingPlan.find_by(coach: coach, boat: boat, title: title, starts_at: slot.begin)
  return plan if plan

  plan = TrainingPlan.new(boat: boat, coach: coach, cox: cox, title: title,
                          starts_at: slot.begin, ends_at: slot.end)
  if plan.ends_at.past?
    # Historical fixtures need assignments without the future-only scheduling check.
    plan.save!(context: :demo_history)
    plan.athletes = [*rowers, cox]
  elsif !plan.assign(rowers.map(&:id))
    raise plan.errors.full_messages.to_sentence
  end
end

def demo_report(boat, reporter, note, captain: nil, coach: nil, completion_note: nil)
  return if boat.boat_reports.exists?(reporter: reporter, note: note)

  report = BoatReport.submit(boat: boat, reporter: reporter, note: note)
  raise report.errors.full_messages.to_sentence unless report.persisted?
  report.update!(captain: captain, assigned_by: coach, completion_note: completion_note,
                 completed_at: completion_note && Time.current)
end

ApplicationRecord.transaction do
  chung_chi = College.find_or_create_by!(name: "Chung Chi College")
  shaw = College.find_or_create_by!(name: "Shaw College")

  captain = demo_account("captain@example.test", "Alex Chan", :captain, chung_chi, password)
  deputy = demo_account("captain.deputy@example.test", "Blair Chan", :captain, chung_chi, password)
  shaw_captain = demo_account("captain.shaw@example.test", "Taylor Wong", :captain, shaw, password)
  crew = demo_account("crew@example.test", "Mina Lee", :crew, chung_chi, password)
  coach = demo_account("coach@example.test", "Sam Lau", :coach, nil, password)

  teammates = %w[Casey Erin Finn Iris Jamie Jordan Morgan].map do |name|
    User.find_or_create_by!(name: "#{name} Chan", role: :crew, college: chung_chi)
  end
  chung_chi_rowers = [crew, *teammates]
  shaw_rowers = %w[Rae Ivy Kai Robin].map do |name|
    User.find_or_create_by!(name: "#{name} Wong", role: :crew, college: shaw)
  end

  boats = %w[Kingfisher Osprey Kestrel Sandpiper Egret Cormorant Merlin Heron].to_h do |name|
    [name, Boat.find_or_create_by!(name: name, boat_class: "4+")]
  end
  Boat.find_or_create_by!(name: "Harbour Swift", boat_class: "8+")

  today = Time.find_zone!(Booking::TIME_ZONE).today
  tomorrow_slots = Booking.slots_on(today.tomorrow)
  yesterday_slots = Booking.slots_on(today.yesterday)
  demo_booking(boats.fetch("Osprey"), captain, chung_chi_rowers.first(4), tomorrow_slots[0])
  demo_booking(boats.fetch("Kestrel"), shaw_captain, shaw_rowers, tomorrow_slots[1])
  demo_booking(boats.fetch("Kingfisher"), captain, chung_chi_rowers.first(4), tomorrow_slots[2],
               coach: coach, decision: "approved")
  demo_booking(boats.fetch("Osprey"), captain, chung_chi_rowers.first(4), tomorrow_slots[3],
               coach: coach, decision: "rejected")

  mixed_lineup = [crew, captain, shaw_rowers.first, shaw_rowers.second]
  demo_training(boats.fetch("Sandpiper"), coach, shaw_captain, mixed_lineup, "Inter-college technique",
                tomorrow_slots[4])
  demo_training(boats.fetch("Egret"), coach, deputy, mixed_lineup, "Completed rowing drills",
                yesterday_slots[5])

  demo_report(boats.fetch("Cormorant"), crew, "Check the loose foot stretcher.")
  demo_report(boats.fetch("Merlin"), crew, "Inspect the loose bow ball.", captain: captain, coach: coach)
  demo_report(boats.fetch("Heron"), captain, "The seat sticks along the tracks.", captain: captain, coach: coach,
              completion_note: "Cleaned the tracks and tested the seat under load.")
end

puts "Demo accounts: captain@example.test, crew@example.test, coach@example.test"

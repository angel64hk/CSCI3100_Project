# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.1].define(version: 2026_12_08_010000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "boat_reports", force: :cascade do |t|
    t.bigint "boat_id", null: false
    t.bigint "reporter_id", null: false
    t.text "note", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "captain_id"
    t.bigint "assigned_by_id"
    t.text "completion_note"
    t.datetime "completed_at"
    t.datetime "restored_at"
    t.text "return_note"
    t.index ["assigned_by_id"], name: "index_boat_reports_on_assigned_by_id"
    t.index ["boat_id"], name: "index_boat_reports_on_boat_id"
    t.index ["captain_id"], name: "index_boat_reports_on_captain_id"
    t.index ["reporter_id"], name: "index_boat_reports_on_reporter_id"
  end

  create_table "boats", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "ready", default: true, null: false
    t.string "boat_class", default: "4+", null: false
    t.check_constraint "boat_class::text = ANY (ARRAY['4+'::character varying::text, '8+'::character varying::text])", name: "boat_class_supported"
  end

  create_table "booking_participants", force: :cascade do |t|
    t.bigint "booking_id", null: false
    t.bigint "user_id", null: false
    t.index ["booking_id", "user_id"], name: "index_booking_participants_on_booking_id_and_user_id", unique: true
    t.index ["booking_id"], name: "index_booking_participants_on_booking_id"
    t.index ["user_id"], name: "index_booking_participants_on_user_id"
  end

  create_table "bookings", force: :cascade do |t|
    t.bigint "boat_id", null: false
    t.bigint "requester_id", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "cox_id"
    t.bigint "reviewer_id"
    t.datetime "reviewed_at"
    t.bigint "cancelling_plan_id"
    t.boolean "decision_unread", default: false, null: false
    t.datetime "cancelled_at"
    t.index ["boat_id"], name: "index_bookings_on_boat_id"
    t.index ["cancelling_plan_id"], name: "index_bookings_on_cancelling_plan_id"
    t.index ["cox_id"], name: "index_bookings_on_cox_id"
    t.index ["requester_id"], name: "index_bookings_on_requester_id"
    t.index ["reviewer_id"], name: "index_bookings_on_reviewer_id"
    t.check_constraint "ends_at > starts_at", name: "booking_time_order"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'approved'::character varying::text, 'rejected'::character varying::text])", name: "booking_status"
  end

  create_table "colleges", force: :cascade do |t|
    t.string "name", null: false
  end

  create_table "training_assignments", force: :cascade do |t|
    t.bigint "training_plan_id", null: false
    t.bigint "user_id", null: false
    t.datetime "seen_at"
    t.string "split_time"
    t.text "feedback"
    t.index ["training_plan_id", "user_id"], name: "index_training_assignments_on_training_plan_id_and_user_id", unique: true
    t.index ["training_plan_id"], name: "index_training_assignments_on_training_plan_id"
    t.index ["user_id"], name: "index_training_assignments_on_user_id"
  end

  create_table "training_plans", force: :cascade do |t|
    t.bigint "coach_id", null: false
    t.string "title", null: false
    t.text "instructions"
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "boat_id"
    t.datetime "cancelled_at"
    t.bigint "cox_id"
    t.index ["boat_id"], name: "index_training_plans_on_boat_id"
    t.index ["coach_id"], name: "index_training_plans_on_coach_id"
    t.index ["cox_id"], name: "index_training_plans_on_cox_id"
    t.check_constraint "ends_at > starts_at", name: "training_time_order"
  end

  create_table "users", force: :cascade do |t|
    t.bigint "college_id"
    t.string "name", null: false
    t.string "role", null: false
    t.string "email"
    t.string "password_digest"
    t.index ["college_id"], name: "index_users_on_college_id"
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "boat_reports", "boats"
  add_foreign_key "boat_reports", "users", column: "assigned_by_id"
  add_foreign_key "boat_reports", "users", column: "captain_id"
  add_foreign_key "boat_reports", "users", column: "reporter_id"
  add_foreign_key "booking_participants", "bookings"
  add_foreign_key "booking_participants", "users"
  add_foreign_key "bookings", "boats"
  add_foreign_key "bookings", "training_plans", column: "cancelling_plan_id"
  add_foreign_key "bookings", "users", column: "cox_id"
  add_foreign_key "bookings", "users", column: "requester_id"
  add_foreign_key "bookings", "users", column: "reviewer_id"
  add_foreign_key "training_assignments", "training_plans"
  add_foreign_key "training_assignments", "users"
  add_foreign_key "training_plans", "boats"
  add_foreign_key "training_plans", "users", column: "coach_id"
  add_foreign_key "training_plans", "users", column: "cox_id"
  add_foreign_key "users", "colleges"
end

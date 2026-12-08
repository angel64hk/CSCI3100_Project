module ApplicationHelper
  def navigation_notifications
    @navigation_notifications ||= begin
      booking = if current_user.coach?
        "Requests awaiting review" if Booking.awaiting_review.exists?
      elsif current_user.captain? && Booking.exists?(requester: current_user, decision_unread: true)
        "New booking decision"
      end
      {
        bookings: booking,
        training: ("New training assignment" if !current_user.coach? && TrainingAssignment.exists?(user_id: current_user.id, seen_at: nil, training_plan: TrainingPlan.active)),
        boats: ("Maintenance action required" if BoatReport.action_required_for?(current_user))
      }
    end
  end

  def notification_dot(label)
    return unless label

    tag.span(class: "notification-dot", role: "img", aria: { label: label }, title: label)
  end
end

(() => {
  const form = document.querySelector("[data-booking-status-filter]");
  if (!form) return;

  const status = form.querySelector("select");
  status.addEventListener("change", () => form.requestSubmit());
  form.querySelector('input[type="submit"]').remove();
})();

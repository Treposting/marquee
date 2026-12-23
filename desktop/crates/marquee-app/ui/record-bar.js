// The recording toolbar. Rust sends the time and paused state every quarter second.
"use strict";
const { invoke } = window.__TAURI__.core;
const { listen } = window.__TAURI__.event;

const time = document.getElementById("time");
const pause = document.getElementById("pause");
let discardArmed = null;

listen("record-status", ({ payload }) => {
  time.textContent = payload.time;
  document.body.classList.toggle("paused", payload.paused);
  const label = payload.paused ? "Resume" : "Pause";
  pause.title = label;
  pause.setAttribute("aria-label", label);
  // SVG elements have no .hidden property; set the attribute.
  document.getElementById("icon-pause").toggleAttribute("hidden", payload.paused);
  document.getElementById("icon-resume").toggleAttribute("hidden", !payload.paused);
});

pause.addEventListener("click", () => invoke("record_control", { action: "pause" }));
document.getElementById("stop").addEventListener("click", () => invoke("record_control", { action: "stop" }));

// Discarding can't be undone, so it takes a second click within three seconds.
const discard = document.getElementById("discard");
discard.addEventListener("click", () => {
  if (discardArmed) {
    clearTimeout(discardArmed);
    return invoke("record_control", { action: "discard" });
  }
  discard.title = "Click again to discard";
  discard.setAttribute("aria-label", "Click again to discard the recording");
  discard.style.color = "#FF453A";
  discardArmed = setTimeout(() => {
    discardArmed = null;
    discard.title = "Discard recording";
    discard.setAttribute("aria-label", "Discard recording");
    discard.style.color = "";
  }, 3000);
});

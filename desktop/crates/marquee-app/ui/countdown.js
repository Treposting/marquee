// Counts down from ?s=N once a second, before a screenshot or a recording (?what=). Marquee closes this window when the time is up.
"use strict";
const count = document.getElementById("count");
const params = new URLSearchParams(location.search);
let left = Number(params.get("s")) || 5;
document.getElementById("label").textContent = `${params.get("what") === "Recording" ? "Recording" : "Screenshot"} in`;
count.textContent = left;
const timer = setInterval(() => {
  left -= 1;
  if (left <= 0) return clearInterval(timer);
  count.textContent = left;
}, 1000);

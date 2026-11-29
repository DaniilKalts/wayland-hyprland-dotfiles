// Herdr's prompt for "New tab" / "New space": an empty name gives a fixed number
// (like the TUI) instead of the automatic name that follows the running program.
// props.what: "tab" (default) or "space".
import Prompt from "./prompt.js";
import { run, props, closeOverlay, spaces } from "herdr";

// First number not already used as a name (closing "2" of 1,2,3 gives "2", not a second "3").
const freeNumber = (names) => { const used = new Set(names); let n = 1; while (used.has(String(n))) n++; return String(n); };

export default class TabPrompt extends Prompt {
  submit() {
    const p = props();
    closeOverlay(p.overlay);
    const typed = this.text.trim();
    if (p.what === "space") {
      run("space.new", { name: typed || freeNumber(spaces().map((s) => s.name)), tab: "1" });
    } else {
      const tabs = spaces().find((s) => s.active)?.tabs ?? [];
      run("tab.new", { name: typed || freeNumber(tabs.map((t) => t.name)) });
    }
  }
}

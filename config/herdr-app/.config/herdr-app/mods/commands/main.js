// A 1px block in the layout: runs the "commands.<name>" keys of keys.json and
// my-palette, and toasts when a mouse selection is copied.
import { View, div } from "gpui-kit";
import { focused, run, notify, nextCommand, panes, exec, openOverlay, shared, setShared } from "herdr";

const toast = () => notify({ title: "Copied to clipboard", level: "success", timeout: 1500 });

async function clipboard() {
  try {
    const r = await exec("wl-paste", ["-n", "-t", "text"], { timeout: 1000 });
    return r.code === 0 ? r.stdout : "";
  } catch { return null; }
}

const tabPanes = () => {
  const tab = focused()?.tab;
  return panes().filter((p) => p.tab === tab);
};

function focusPane(step) {
  const list = tabPanes();
  const i = list.findIndex((p) => p.focused);
  if (list.length > 1) run("pane.focus", { pane: list[(i + step + list.length) % list.length].pane });
}

const confirm = (title, detail, command) =>
  openOverlay({ mod: "confirm", kind: "dialog", width: 380, height: 150, props: { title, detail, command } });

const prompt = (props) => openOverlay({ mod: "tab-prompt", kind: "dialog", width: 420, height: 195, props });

const COMMANDS = new Map(Object.entries({
  nextpane: () => focusPane(1),
  prevpane: () => focusPane(-1),
  // Hyprland-dwindle style: split the newest pane, alternating right and down.
  spiral() {
    const list = tabPanes();
    if (list.length) run("pane.split", { pane: list[list.length - 1].pane, direction: list.length % 2 ? "right" : "down" });
  },
  closetab() {
    const tab = focused()?.tab;
    if (tab) confirm("Close tab?", "Everything running in it will be closed.",
                     { name: "tab.close", args: { id: tab, confirmed: true } });
  },
  closepane() {
    const pane = focused()?.pane;
    if (pane) confirm("Close pane?", "What runs in it will be closed.", { name: "pane.close", args: { pane } });
  },
  newtab: () => prompt({ title: "New tab", label: "Name", value: "", command: { name: "tab.new", args: {} } }),
  newspace: () => prompt({ title: "New space", what: "space", value: "", command: { name: "space.new", args: {} } }),
  palette: () => openOverlay({ mod: "my-palette", kind: "dialog", width: 640, height: 460 }),
  keys: () => openOverlay({ mod: "my-keys", kind: "dialog", width: 640, height: 560 }),
  sortagents: () => setShared("agents.sort", (shared("agents.sort") ?? "priority") === "priority" ? "grouped" : "priority"),
  copy() {
    const f = focused();
    run("terminal.copy");
    if (f?.selection) {
      toast();
      run("terminal.clear_selection", { terminal: f.terminal });
    }
  },
}));

export default class Commands extends View {
  init(_props, cx) {
    cx.spawn(async () => {
      for (;;) {
        const name = await nextCommand();
        try {
          COMMANDS.get(name)?.();
        } catch (error) {
          notify({ title: `commands.${name} failed`, body: String(error), level: "error" });
        }
      }
    });

    // Herdr copies a mouse selection on release; toast once the clipboard changes.
    cx.spawn(async (cx) => {
      let before = null, term = null;
      for (;;) {
        await cx.sleep(150);
        const f = focused();
        if (!f?.terminal || !f.selection) { before = term = null; continue; }
        const now = await clipboard();
        if (term !== f.terminal || before === null) { term = f.terminal; before = now; continue; }
        if (now !== null && now !== before) {
          toast();
          run("terminal.clear_selection", { terminal: term });
          before = term = null;
        }
      }
    });
  }

  render() { return div().size_full(); }
}

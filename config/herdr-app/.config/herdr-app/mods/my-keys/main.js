// Keybinds, grouped and in plain words. Opened by ctrl-/ (copy-toast.keys).
// Reads keys.json through keys(), so it always shows what is really bound.
// Same action on several keys -> one row; "select 1..9" -> one row.
// Type to filter, Esc to close.

import { View, div } from "gpui-kit";
import { v_flex, h_flex, InputState, Input } from "gpui-base";
import { keys, props, closeOverlay, theme } from "herdr";

// action (without ":N" index) -> [group, label]
const NAMES = {
  "space.select": ["Spaces", "Go to space 1–9"],
  "space.next": ["Spaces", "Next space"],
  "space.prev": ["Spaces", "Previous space"],
  "space.rename": ["Spaces", "Rename space"],
  "space.close": ["Spaces", "Close space"],
  "copy-toast.newspace": ["Spaces", "New space"],
  "mod.open:picker": ["Spaces", "Go to space or tab…"],

  "tab.select": ["Tabs", "Go to tab 1–9"],
  "tab.next": ["Tabs", "Next tab"],
  "tab.prev": ["Tabs", "Previous tab"],
  "tab.rename": ["Tabs", "Rename tab"],
  "copy-toast.newtab": ["Tabs", "New tab"],
  "copy-toast.closetab": ["Tabs", "Close tab"],

  "pane.split:right": ["Panes", "Split right"],
  "pane.split:down": ["Panes", "Split down"],
  "copy-toast.spiral": ["Panes", "Spiral split"],
  "copy-toast.closepane": ["Panes", "Close pane"],
  "pane.zoom": ["Panes", "Zoom pane"],
  "copy-toast.nextpane": ["Panes", "Next pane"],
  "copy-toast.prevpane": ["Panes", "Previous pane"],
  "pane.go:left": ["Panes", "Focus left"],
  "pane.go:right": ["Panes", "Focus right"],
  "pane.go:up": ["Panes", "Focus up"],
  "pane.go:down": ["Panes", "Focus down"],
  "pane.swap:left": ["Panes", "Swap left"],
  "pane.swap:right": ["Panes", "Swap right"],
  "pane.swap:up": ["Panes", "Swap up"],
  "pane.swap:down": ["Panes", "Swap down"],

  "agent.next": ["Agents", "Next agent"],
  "agent.prev": ["Agents", "Previous agent"],
  "mod.open:find-agents": ["Agents", "Find agent…"],
  "copy-toast.sortagents": ["Agents", "Toggle agent sort"],

  "terminal.copy": ["Terminal", "Copy"],
  "copy-toast.copy": ["Terminal", "Copy"],
  "terminal.paste": ["Terminal", "Paste"],
  "terminal.search": ["Terminal", "Search in terminal"],

  "layout.toggle:sidebar": ["Window", "Toggle sidebar"],
  "copy-toast.files": ["Window", "Toggle Files panel"],
  "copy-toast.changes": ["Window", "Toggle Changes panel"],
  "layout.switch": ["Window", "Switch layout"],
  "app.zoom_in": ["Window", "Zoom in"],
  "app.zoom_out": ["Window", "Zoom out"],
  "app.zoom_reset": ["Window", "Reset zoom"],
  "app.settings": ["Window", "Settings"],
  "copy-toast.keys": ["Window", "This list"],
  "app.help": ["Window", "This list"],
};
const ORDER = ["Spaces", "Tabs", "Panes", "Agents", "Terminal", "Window", "Other"];
const SEND = { "\u0017": "Delete word back", "\u001bb": "Word left", "\u001bf": "Word right" };

function describe(k) {
  const a = typeof k.action === "string" ? k.action : k.action?.command ?? "?";
  if (a.startsWith("send:")) return ["Terminal", SEND[a.slice(5)] ?? "Type " + JSON.stringify(a.slice(5)), a];
  if (NAMES[a]) return [...NAMES[a], a];
  const base = a.replace(/:\d+$/, "");
  if (NAMES[base]) return [...NAMES[base], base];
  return ["Other", a.replace(/[._:-]/g, " "), a];
}

// "ctrl-shift-1".."9" -> "ctrl-shift-1…9"
function prettyKeys(list, collapsed) {
  if (collapsed) {
    const prefixes = [...new Set(list.map((k) => k.replace(/\d$/, "")))];
    return prefixes.map((p) => `${p}1…9`);
  }
  return list;
}

function rows(filter) {
  const byId = new Map();
  for (const k of keys()) {
    const [group, label, id] = describe(k);
    const sect = k.section !== "global" && k.section !== "terminal" ? k.section : "";
    const key = `${group}|${label}|${sect}`;
    if (!byId.has(key)) byId.set(key, { group, label, sect, keys: [], collapsed: /:\d+$/.test(id) || /select$/.test(id) });
    byId.get(key).keys.push(k.keys);
  }
  const f = filter.toLowerCase();
  const out = [...byId.values()]
    .map((r) => ({ ...r, keys: prettyKeys(r.keys, r.collapsed && r.keys.length > 2) }))
    .filter((r) => !f || r.label.toLowerCase().includes(f) || r.group.toLowerCase().includes(f) || r.keys.some((k) => k.includes(f)));
  return ORDER.map((g) => [g, out.filter((r) => r.group === g)]).filter(([, rs]) => rs.length);
}

const chip = (t, s) => div().px(6).py(1).rounded(5).bg(t.hover).text_color(t.foreground).text_size(11).child(s);

export default class MyKeys extends View {
  init(_props, cx) {
    this.filter = "";
    this.input = InputState.new({ placeholder: "Type to filter…" });
    this.input.on("change", (_e, cx) => { this.filter = this.input.value(); cx.notify(); });
    this.input.focus();
    cx.timer.after(600, () => this.input.focus());
    this.handle = cx.focus_handle();
  }

  render(cx) {
    const t = theme();
    return v_flex()
      .id("my-keys")
      .track_focus(this.handle)
      .on_key_down((e) => { if (e.key === "escape") return closeOverlay(props().overlay); })
      .size_full().min_h(0).p(18).gap(12)
      .bg(t.popover).text_size(12.5)
      .child(
        h_flex().h(22).items_center().justify_between()
          .child(div().text_size(15).font_semibold().text_color(t.foreground).child("Keybinds"))
          .child(div().id("my-keys-esc").px(6).py(2).rounded(5).text_size(11).text_color(t.dim).cursor_pointer()
            .hover((s) => s.bg(t.hover).text_color(t.foreground))
            .on_click(() => closeOverlay(props().overlay)).child("Esc")),
      )
      .child(Input.new(this.input).h(36).flex_none().px(10).rounded(9).border_1().border_color(t.accent)
        .bg(t.background).text_size(12.8).text_color(t.foreground))
      .child(
        v_flex().flex_1().min_h(0).overflow_y_scrollbar().py(2).gap(14).children(
          rows(this.filter).map(([name, rs]) =>
            v_flex().gap(1)
              .child(div().pb(3).mb(2).border_b_1().border_color(t.hover).text_size(12).font_semibold()
                .text_color(t.accent).child(name))
              .children(rs.map((r) =>
                h_flex().min_h(30).px(8).rounded(7).items_center().justify_between()
                  .child(div().text_color(t.foreground).child(r.label + (r.sect ? `  (${r.sect})` : "")))
                  .child(h_flex().gap(4).children(
                    r.keys.flatMap((k, i) => [
                      ...(i ? [div().text_color(t.dim).text_size(11).child("or")] : []),
                      h_flex().gap(2).children(k.split(/-(?=.)/).map((p) => chip(t, p))),
                    ]),
                  )),
              )),
          ),
        ),
      );
  }
}

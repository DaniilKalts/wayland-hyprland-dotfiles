// Herdr's toast, but when the window isn't active (another Hyprland workspace,
// another app focused) the notification goes to the desktop via notify-send.
//
// One file on purpose: this mod is linked file by file from the dotfiles, and Herdr
// refuses an import ("./toast.js") whose real path is outside the mod's folder.
import { View, div, image } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { props, closeOverlay, run, theme, exec, window } from "herdr";

// Herdr's shipped toast mod (mods/toast/main.js), unchanged. Anything can post one
// with notify({ title, body, level, icon, action }). Click to run its action
// (e.g. go to the agent) and dismiss it.
const DOT = { error: "blocked", warning: "working", success: "done", info: "accent" };

class Toast extends View {
  render(cx) {
    const t = theme();
    const p = props() ?? {};
    const login = /^([a-z0-9][a-z0-9_.-]{0,31}) needs login; run hc machine login \1$/.exec(p.body ?? "");
    const command = login ? `hc machine login ${login[1]}` : null;
    return h_flex()
      .id("toast")
      .size_full()
      .px(18)
      .gap(12)
      .items_center()
      .bg(t.popover)
      .cursor_pointer()
      .hover((s) => s.bg(t.hover))
      .on_click(() => {
        if (p.action?.name) run(p.action.name, p.action.args ?? {});
        closeOverlay(p.overlay);
      })
      .child(p.icon ? image(p.icon).w(18).h(18).flex_none() : div().size(8).rounded(4).flex_none().bg(t[DOT[p.level] ?? "accent"]))
      .child(
        v_flex()
          .flex_1()
          .overflow_hidden()
          .child(div().truncate().font_semibold().text_size(13).text_color(t.foreground).child(login ? `${login[1]} needs a login: run` : p.title ?? ""))
          .when(!login && Boolean(p.body), (el) => el.child(div().truncate().text_size(12).text_color(t.muted).child(p.body ?? "")))
          .when(Boolean(login), (el) => el.child(h_flex().gap(8).items_center()
            .child(div().flex_1().min_w(0).truncate().tooltip(command).text_size(12).text_color(t.muted).child(command))
            .child(div().id("toast-login-copy").flex_none().px(6).py(3).rounded(4).bg(t.raised)
              .text_size(12).text_color(t.foreground).cursor_pointer().hover(s => s.bg(t.hover))
              .on_click((_e, cx) => { cx.stop_propagation(); cx.write_to_clipboard(command); this.copied = true; cx.notify(); })
              .child(this.copied ? "Copied" : "Copy")))),
      );
  }
}

const ROOT = "/home/gopher/.config/herdr-app/";
// The notification's own icon, else an agent icon whose name appears in the title/body.
const AGENTS = ["claude", "codex", "gemini", "cursor", "copilot", "amp", "opencode", "crush", "droid"];
function iconFor(n) {
  const abs = (p) => (p.startsWith("/") ? p : ROOT + p);
  if (n.icon) return abs(n.icon);
  const text = `${n.title ?? ""} ${n.body ?? ""}`.toLowerCase();
  const hit = AGENTS.find((a) => new RegExp(`\\b${a}\\b`).test(text));
  return hit ? abs(`icons/${hit}.svg`) : abs("icons/agent.svg");
}

const URGENCY = { error: "critical", warning: "normal", success: "normal", info: "low" };

export default class ToastDesktop extends Toast {
  init(p, cx) {
    super.init?.(p, cx);
    this.desktop = !window()?.active;
    if (this.desktop) {
      const n = props() ?? {};
      const args = ["-a", "Herdr", "-u", URGENCY[n.level] ?? "normal"];
      const icon = iconFor(n);
      if (icon) args.push("-i", icon);
      if (n.timeout) args.push("-t", String(n.timeout));
      args.push(n.title ?? "Herdr");
      if (n.body) args.push(n.body);
      exec("notify-send", args).catch(() => {});
      if (n.overlay) closeOverlay(n.overlay);
    }
  }
}

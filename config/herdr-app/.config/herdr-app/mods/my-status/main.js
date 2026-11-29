// Bottom status bar (clone of Herdr's workspace-status): machine + agent count only.
import { View, div, svg } from "gpui-kit";
import { h_flex } from "gpui-base";
import { spaces, agents, theme, openOverlay } from "herdr";

export default class MyStatus extends View {
  render() {
    const t = theme();
    const space = spaces().find((s) => s.active);
    const list = agents();
    const needs = list.filter((a) => a.status === "blocked").length;
    return h_flex().size_full().px(14).gap(16).items_center().bg(t.chrome).border_t(1).border_color(t.border).text_size(11.8).text_color(t.muted)
      .child(h_flex().gap(6).items_center().child(svg(`mods/workspace-chrome/${space?.machine ? "server" : "monitor"}.svg`).size(13)).child(space?.machine ?? "This computer"))
      .child(h_flex().gap(6).items_center().child(div().size(6).rounded(3).bg(t.dim)).child(`${list.length} agents`)
        .when(needs > 0, (el) => el.child(div().text_color(t.blocked).child(`· ${needs} needs you`))))
      .child(div().flex_1())
      .child(h_flex().id("keys-hint").gap(5).cursor_pointer()
        .on_click(() => openOverlay({ mod: "my-keys", kind: "dialog", width: 640, height: 560 }))
        .child(div().text_color(t.muted).child("Ctrl+/")).child(div().text_color(t.dim).child("keybindings")));
  }
}

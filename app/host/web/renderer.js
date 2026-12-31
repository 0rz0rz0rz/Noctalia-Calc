// Adapted from Umbriel-Settings (MIT), reduced to the controls the calculator uses.
// Renders Noctalia `ui.*` trees (sent by the Python host) as HTML with keyed, retained updates.
// Inputs are uncontrolled like in Noctalia: their text is only set when the element is created.
"use strict";

let bridge = null;
let glyphs = {};
const root = () => document.getElementById("root");

// ------------------------------------------------------------------ helpers
const ALIGN = { start: "flex-start", center: "center", end: "flex-end", stretch: "stretch" };
const JUSTIFY = { start: "flex-start", center: "center", end: "flex-end", space_between: "space-between" };

function color(value) {
  if (!value || typeof value !== "string") return "";
  if (value.startsWith("#")) return value;
  const [role, alpha] = value.split("/");
  const base = `var(--${role})`;
  return alpha ? `color-mix(in srgb, ${base} ${Math.round(parseFloat(alpha) * 100)}%, transparent)` : base;
}
function px(value) { return typeof value === "number" ? `${value}px` : ""; }
// Corner radii follow Noctalia's corner radius setting (--radius-scale), like the shell's own widgets.
function radius(value) { return typeof value === "number" ? `calc(${value}px * var(--radius-scale, 1))` : ""; }
function attr(el, name, value) {
  if (value == null || value === "") el.removeAttribute(name); else el.setAttribute(name, String(value));
}
function invoke(callback, ...args) {
  if (!callback || !bridge) return;
  bridge.invoke(JSON.stringify(callback), JSON.stringify(args.map((a) => String(a))));
}

// ------------------------------------------------------------------ tooltip
let tip = null;
function showTip(el) {
  const text = el.__props && el.__props.tooltip;
  // a render may have replaced the element, or the pointer left without a mouseleave (scrolling)
  if (!text || !el.isConnected || !el.matches(":hover")) return;
  if (!tip) { tip = document.createElement("div"); tip.className = "tooltip"; document.body.appendChild(tip); }
  tip.textContent = text;
  const r = el.getBoundingClientRect();
  tip.style.display = "block";
  const top = r.bottom + 6 + tip.offsetHeight > innerHeight ? r.top - tip.offsetHeight - 6 : r.bottom + 6;
  tip.style.top = `${Math.max(4, top)}px`;
  tip.style.left = `${Math.min(Math.max(4, r.left), innerWidth - tip.offsetWidth - 4)}px`;
}
function hideTip() { if (tip) tip.style.display = "none"; }

// ------------------------------------------------------------------ creation
const CONTAINERS = ["column", "row", "scroll"];

function create(node) {
  const kind = node.kind;
  let el;
  if (kind === "button") {
    el = document.createElement("button");
    el.innerHTML = '<i class="glyph" aria-hidden="true"></i><span class="text"></span>';
    el.addEventListener("mousedown", (e) => e.preventDefault());  // the keyboard stays with the text field
    el.addEventListener("click", (e) => { e.stopPropagation(); hideTip(); invoke(el.__props.onClick); });
  } else if (kind === "input") {
    el = document.createElement("input");
    el.type = "text";
    el.spellcheck = false;
    el.value = node.props.value == null ? "" : String(node.props.value);
    el.addEventListener("input", () => invoke(el.__props.onChange, el.value));
    el.addEventListener("keydown", (e) => {
      if (e.key === "Enter" && el.__props.onSubmit) { e.preventDefault(); invoke(el.__props.onSubmit, el.value); }
    });
  } else if (kind === "select") {
    el = document.createElement("div");
    el.innerHTML = '<select></select><i class="glyph" aria-hidden="true"></i>';
    const list = el.firstChild;
    list.addEventListener("change", () => {
      const picked = list.selectedIndex;
      list.selectedIndex = el.__props.selectedIndex; // value-driven, too
      invoke(el.__props.onChange, picked);
    });
  } else if (kind === "toggle") {
    el = document.createElement("label");
    el.className = "switch";
    el.innerHTML = '<input type="checkbox" role="switch"><span class="track" aria-hidden="true"></span>';
    el.querySelector("input").addEventListener("change", (e) => {
      const checked = e.target.checked;
      e.target.checked = !!el.__props.checked; // value-driven: the next render decides
      invoke(el.__props.onChange, checked ? "true" : "false");
    });
  } else if (kind === "glyph") {
    el = document.createElement("i");
    el.setAttribute("aria-hidden", "true");
  } else {
    el = document.createElement("div"); // column, row, scroll, label, separator, spacer
  }
  if (kind === "scroll") {
    el.__host = document.createElement("div");
    el.__host.className = "inner";
    el.appendChild(el.__host);
  }
  el.__kind = kind;
  el.classList.add(kind);
  if (kind === "button" || kind === "column" || kind === "row") {
    el.addEventListener("mouseenter", () => { el.__tipTimer = setTimeout(() => showTip(el), 450); });
    el.addEventListener("mouseleave", () => { clearTimeout(el.__tipTimer); hideTip(); });
  }
  if (kind === "column" || kind === "row") {  // onClick makes them buttons (role, Enter/Space)
    const run = (e) => { e.stopPropagation(); hideTip(); invoke(el.__props.onClick); };
    el.addEventListener("click", (e) => { if (el.__props.onClick) run(e); });
    el.addEventListener("keydown", (e) => {
      if (el.__props.onClick && (e.key === "Enter" || e.key === " ") && e.target === el) { e.preventDefault(); run(e); }
    });
  }
  return el;
}

// ------------------------------------------------------------------ props
function layout(el, p, kind) {
  const s = el.style;
  if (CONTAINERS.includes(kind)) {
    const target = el.__host || el;  // a scroll lays out its inner column
    target.style.gap = px(p.gap);
    target.style.alignItems = ALIGN[p.align] || "stretch";
    target.style.justifyContent = JUSTIFY[p.justify] || "flex-start";
    target.style.padding = `${px(p.paddingV ?? p.padding) || 0} ${px(p.paddingH ?? p.padding) || 0}`;
    s.background = color(p.fill);
    s.borderRadius = radius(p.radius);
    s.border = p.border ? `${p.borderWidth || 1}px solid ${color(p.border)}` : "";
    el.classList.toggle("clickable", !!p.onClick);
    attr(el, "tabindex", p.onClick ? 0 : null);
    attr(el, "role", p.onClick ? "button" : null);
  }
  s.width = px(p.width);
  // a growing button is as tall as asked for and fills its row (the keypad in a large window)
  const fills = kind === "button" && p.flexGrow != null && p.height != null;
  el.classList.toggle("fills", fills);
  s.minHeight = px(fills ? p.height : p.minHeight);
  s.height = fills ? "" : px(p.height);
  // a reused element may lose these props: "" drops what an earlier render set
  s.flexShrink = p.width != null ? "0" : "";
  s.flexGrow = p.flexGrow != null ? String(p.flexGrow) : "";
  el.classList.toggle("grows", p.flexGrow != null);
  s.opacity = p.opacity != null ? String(p.opacity) : "";
}

function apply(el, node) {
  const p = node.props || {};
  const kind = node.kind;
  const old = el.__props || {};
  el.__props = p;
  el.dataset.key = p.key == null ? "" : String(p.key);
  layout(el, p, kind);
  if (kind === "label") {
    el.textContent = p.text == null ? "" : String(p.text);
    el.style.fontSize = px(p.fontSize);
    el.style.color = color(p.color);
    el.style.fontWeight = p.fontWeight === "bold" ? "700" : "";
    el.style.textAlign = p.textAlign || "";
    el.classList.toggle("clamp", !!p.maxLines);
    el.style.webkitLineClamp = p.maxLines ? String(p.maxLines) : "";
  } else if (kind === "glyph") {
    const code = glyphs[p.name];
    el.textContent = code ? String.fromCodePoint(code) : "";
    el.style.fontSize = px(p.size || 16);
    el.style.color = color(p.color || "on_surface");
  } else if (kind === "button") {
    for (const name of [old.variant, old.controlSize]) if (name) el.classList.remove(name);
    el.classList.add(p.variant || "default");
    if (p.controlSize) el.classList.add(p.controlSize);
    el.classList.toggle("icon", !!p.glyph && !p.text);
    const icon = el.firstChild, text = el.lastChild;
    const code = p.glyph && glyphs[p.glyph];
    icon.textContent = code ? String.fromCodePoint(code) : "";
    icon.style.display = code ? "" : "none";
    icon.style.fontSize = px(p.glyphSize || (p.controlSize === "sm" ? 16 : 18));
    text.textContent = p.text || "";
    text.style.display = p.text ? "" : "none";
    text.style.fontSize = px(p.fontSize);
    attr(el, "aria-label", p.text ? null : p.tooltip);
    el.disabled = p.enabled === false;
  } else if (kind === "input") {
    el.classList.toggle("sm", p.controlSize === "sm");
    el.classList.toggle("frameless", p.frameVisible === false);
    el.placeholder = p.placeholder || "";
    attr(el, "aria-label", p.tooltip || p.placeholder);
    el.style.fontSize = px(p.fontSize);
  } else if (kind === "select") {
    el.classList.toggle("sm", p.controlSize === "sm");
    const list = el.firstChild, options = p.options || [];
    el.lastChild.textContent = glyphs["chevron-down"] ? String.fromCodePoint(glyphs["chevron-down"]) : "";
    if (JSON.stringify(options) !== JSON.stringify(old.options)) {
      list.replaceChildren(...options.map((option) => {
        const o = document.createElement("option");
        o.textContent = option;
        return o;
      }));
    }
    list.selectedIndex = typeof p.selectedIndex === "number" ? p.selectedIndex : -1;
    attr(list, "aria-label", p.tooltip);
  } else if (kind === "toggle") {
    const box = el.querySelector("input");
    box.checked = !!p.checked;
    attr(box, "aria-label", p.tooltip);
  } else if (kind === "separator") {
    el.style.background = color(p.color);
  } else if (kind === "spacer") {
    if (p.flexGrow == null) el.style.flexGrow = p.width || p.height ? "" : "1";
  }
  if (p.tooltip == null) clearTimeout(el.__tipTimer);
}

// ------------------------------------------------------------------ reconciliation
function identity(node, index) {
  return node.props && node.props.key != null ? `k:${node.props.key}` : `i:${node.kind}:${index}`;
}

let toFocus = null;

function patchChildren(host, children) {
  const existing = new Map();
  const stale = [];  // a second element with the same key (a page bug) is never reused: it must still go
  for (const el of host.children) { if (existing.has(el.__id)) stale.push(el); else existing.set(el.__id, el); }
  const used = children.map((child, index) => {
    const id = identity(child, index);
    let el = existing.get(id);
    if (!el || el.__kind !== child.kind) {
      el = create(child);
      el.__id = id;
      if (child.kind === "input" && child.props.focus) toFocus = el;
    } else {
      existing.delete(id);
    }
    apply(el, child);
    if (CONTAINERS.includes(child.kind)) patchChildren(el.__host || el, child.children || []);
    return el;
  });
  for (const el of [...existing.values(), ...stale]) el.remove();
  used.forEach((el, index) => { if (host.children[index] !== el) host.insertBefore(el, host.children[index] || null); });
}

function render(tree) {
  hideTip();
  patchChildren(root(), tree ? [tree] : []);
  if (toFocus) {  // now, not later: the next key press may be waiting already
    toFocus.focus();
    toFocus.setSelectionRange(toFocus.value.length, toFocus.value.length);
    toFocus.scrollLeft = toFocus.scrollWidth;
    toFocus = null;
  }
  reportHeight();
}

// The height the page takes when nothing stretches or squeezes it; the window follows it.
function reportHeight() {
  const host = root();
  host.classList.add("measuring");
  const height = Math.ceil(host.getBoundingClientRect().height);
  host.classList.remove("measuring");
  if (bridge && height > 0) bridge.contentHeight(height);
}

// ------------------------------------------------------------------ keys and startup
const ctrl = (e) => e.ctrlKey && !e.altKey && !e.shiftKey && !e.metaKey;
const plain = (e) => !e.ctrlKey && !e.altKey && !e.shiftKey && !e.metaKey;
const typing = (e) => e.target instanceof HTMLElement && e.target.matches("input[type=text]");
// by position as well: on some layouts (French) the digits need Shift
const digit = (n) => (e) => ctrl(e) && (e.key === n || e.code === `Digit${n}`);
const letter = (c) => (e) => ctrl(e) && e.key.toLowerCase() === c;
const KEYS = { "ctrl+1": digit("1"), "ctrl+2": digit("2"), "ctrl+3": digit("3"), "ctrl+e": letter("e"), "ctrl+q": letter("q"),
               "up": (e) => plain(e) && e.key === "ArrowUp" && typing(e),
               "down": (e) => plain(e) && e.key === "ArrowDown" && typing(e),
               "Escape": (e) => plain(e) && e.key === "Escape" };

document.addEventListener("keydown", (e) => {
  for (const [chord, test] of Object.entries(KEYS)) {
    if (test(e)) { e.preventDefault(); if (bridge) bridge.key(chord); return; }
  }
});
document.addEventListener("contextmenu", (e) => { if (!typing(e)) e.preventDefault(); });
// the tooltip is fixed on screen: scrolling would leave it next to another control
document.addEventListener("scroll", hideTip, { capture: true, passive: true });

window.addEventListener("load", () => {
  new QWebChannel(qt.webChannelTransport, (channel) => {
    bridge = channel.objects.host;
    bridge.glyphMap.connect((json) => { glyphs = JSON.parse(json); });
    bridge.renderTree.connect((json) => render(JSON.parse(json)));
    bridge.themeCss.connect((css) => {
      document.getElementById("theme").textContent = css;
      if (root().firstChild) document.fonts.ready.then(reportHeight);  // another font may need another height
    });
    document.fonts.load('16px "Tabler Icons"').finally(() => bridge.ready());
  });
});

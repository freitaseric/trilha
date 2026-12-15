import { isMac } from "./platform";

const isEditable = (target) =>
	target instanceof HTMLElement &&
	["INPUT", "TEXTAREA", "SELECT"].includes(target.tagName);

// Alt (Option on macOS) and Shift change `event.key`, so letters and digits
// are read from the physical key instead
const pressedKey = (event) => {
	const physical = event.altKey || event.shiftKey;
	const match = physical && event.code.match(/^(?:Key|Digit)(.)$/);

	return (match ? match[1] : event.key)?.toLowerCase();
};

// `shortcut` comes from `data-shortcut`, such as "mod+k" or "alt+n"
const matches = (shortcut, event) => {
	const modifiers = shortcut.toLowerCase().split("+");
	const key = modifiers.pop();
	const has = (name) => modifiers.includes(name);

	return (
		key === pressedKey(event) &&
		event.ctrlKey === (has("ctrl") || (has("mod") && !isMac)) &&
		event.metaKey === (has("meta") || (has("mod") && isMac)) &&
		event.altKey === has("alt") &&
		event.shiftKey === has("shift")
	);
};

window.addEventListener("keydown", (event) => {
	if (event.repeat) return;
	if (document.querySelector("dialog[open]")) return;

	// without a modifier the key is just text being typed
	const modified = event.ctrlKey || event.metaKey || event.altKey;
	if (!modified && isEditable(event.target)) return;

	const targets = [...document.querySelectorAll("[data-shortcut]")].filter(
		(element) => matches(element.dataset.shortcut, event),
	);
	// the same shortcut may exist in layouts hidden at this screen size
	const element =
		targets.find((target) => target.checkVisibility()) ?? targets[0];

	if (!element) return;

	event.preventDefault();

	if (isEditable(element)) element.focus();
	else element.click();
});

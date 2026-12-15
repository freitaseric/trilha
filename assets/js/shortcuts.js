const isEditable = (target) =>
	target instanceof HTMLElement &&
	["INPUT", "TEXTAREA", "SELECT"].includes(target.tagName);

window.addEventListener("keydown", (event) => {
	if (event.metaKey || event.ctrlKey || event.altKey) return;
	if (document.querySelector("dialog[open]")) return;
	if (isEditable(event.target)) return;

	const element = document.querySelector(`[data-shortcut="${event.key}"]`);

	if (element) {
		event.preventDefault();
		element.click();
	}
});

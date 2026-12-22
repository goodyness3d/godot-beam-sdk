class_name DemoSimulatedPage
extends Control
## Stands in for the web page that Beam opens in the browser. Simulated mode only.

const PAGES := {
	"login": ["Log in to connect a wallet", "Pick any login. Nothing is sent, and no account is used.", ["Google", "Discord", "Apple"]],
	"session": ["Let Firefly Jar sign for you?", "For 24 hours, the game may claim items for you without asking again. It can only use its own contracts.", ["Approve"]],
	"confirm": ["Approve this claim?", "The Firefly Jar will be sent to your wallet.", ["Approve"]],
}

var buttons: Array[Button] = []

var _flow: DemoBeamFlow
var _content: VBoxContainer


func _init(flow: DemoBeamFlow) -> void:
	_flow = flow
	DemoUi.dim(self)
	_content = DemoUi.centered_panel(self, 520)


func open(page: String) -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	buttons.clear()
	var info: Array = PAGES[page]
	_content.add_child(DemoUi.badge("SIMULATION"))
	_content.add_child(DemoUi.paragraph("In the live version, Beam's own page opens in your browser here.", 15, DemoUi.MUTED))
	_content.add_child(HSeparator.new())
	_content.add_child(DemoUi.label(info[0], 26, DemoUi.CREAM, true))
	_content.add_child(DemoUi.paragraph(info[1], 17))
	for text: String in info[2]:
		var caption := text if page != "login" else "Continue with " + text
		_add_button(caption, _answer.bind(true), true)
	if page == "login":
		_add_button("Cancel", _cancel)
	else:
		_add_button("Decline", _answer.bind(false))


func _add_button(text: String, action: Callable, primary: bool = false) -> void:
	var button := DemoUi.button(text, action, primary)
	buttons.append(button)
	_content.add_child(button)


func _answer(approved: bool) -> void:
	hide()
	if _flow.simulation != null:
		_flow.simulation.answer(approved)


func _cancel() -> void:
	hide()
	_flow.cancel()

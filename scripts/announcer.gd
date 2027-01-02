class_name Announcer
extends Node
## Station announcements and the tea seller, spoken by the browser's own Hindi voice.
## Devices without one stay silent; the words are also shown on screen.

var spoken: Array = [] # most recent last, used by the tests

func speak(text: String, pitch: float = 1.0, rate: float = 0.95) -> void:
	spoken.append(text)
	if spoken.size() > 20:
		spoken.pop_front()
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("""(function(){
		if (!window.speechSynthesis) return;
		var u = new SpeechSynthesisUtterance(%s);
		u.lang = 'hi-IN'; u.pitch = %f; u.rate = %f;
		window.speechSynthesis.speak(u);
	})()""" % [JSON.stringify(text), pitch, rate])

func hush() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.speechSynthesis && window.speechSynthesis.cancel()")

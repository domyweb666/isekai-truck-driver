class_name Pool
extends Node
## 物件池。用完的節點從場景樹拿下來存著，下次直接拿出來用，不重新建立。
## 手機上反覆建立、銷毀節點會造成卡頓，所以路人、布娃娃、障礙都走這裡。

var created := 0
var reused := 0

var _free := {}  # key -> Array[Node]


## 拿一個閒置的節點。沒有就回傳 null，由呼叫的人自己 new。
func take(key: String) -> Node:
	var list: Array = _free.get(key, [])
	if list.is_empty():
		created += 1
		return null
	reused += 1
	return list.pop_back()


## 歸還。實際從場景樹移除會延到這一幀結束，避免在物理運算途中動到場景樹。
func give(key: String, node: Node) -> void:
	_do_give.call_deferred(key, node)


func _do_give(key: String, node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.get_parent():
		node.get_parent().remove_child(node)
	if not _free.has(key):
		_free[key] = []
	_free[key].append(node)


func idle_count() -> int:
	var n := 0
	for key: String in _free:
		n += _free[key].size()
	return n


func _exit_tree() -> void:
	# 重開一局時整個場景會重載，閒置的節點不在樹上，要自己清掉
	for key: String in _free:
		for node: Node in _free[key]:
			if is_instance_valid(node):
				node.free()
	_free.clear()

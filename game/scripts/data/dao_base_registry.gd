extends RefCounted
class_name DaoBaseRegistry
## 道基註冊表：掃描 data/dao_bases/*.tres，依 id 與職業索引。
## 新增道基只需把 .tres 放進該目錄，不必改任何程式。

const DIR: String = "res://data/dao_bases"

static var _by_id: Dictionary = {}
static var _by_profession: Dictionary = {}
static var _loaded: bool = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var dir := DirAccess.open(DIR)
	if dir == null:
		push_error("道基目錄不存在：%s" % DIR)
		return
	for f in dir.get_files():
		if not f.ends_with(".tres"):
			continue
		var res: Resource = load("%s/%s" % [DIR, f])
		if res == null or not (res is DaoBaseResource):
			push_warning("道基檔載入失敗或型別錯誤：%s" % f)
			continue
		var dao: DaoBaseResource = res
		if dao.id == &"":
			push_warning("道基檔缺 id：%s" % f)
			continue
		_by_id[dao.id] = dao
		var prof := String(dao.profession)
		if not _by_profession.has(prof):
			_by_profession[prof] = []
		(_by_profession[prof] as Array).append(dao)


static func reload() -> void:
	_by_id.clear()
	_by_profession.clear()
	_loaded = false
	_ensure_loaded()


## 依顯示名或 id 取得道基（存檔與舊程式都用顯示名，故兩者都接受）
static func get_base(key: Variant) -> DaoBaseResource:
	_ensure_loaded()
	var k := str(key)
	if _by_id.has(k):
		return _by_id[k] as DaoBaseResource
	for id in _by_id.keys():
		var d: DaoBaseResource = _by_id[id]
		if d.display_name == k:
			return d
	return null


static func has_base(key: Variant) -> bool:
	return get_base(key) != null


## 某職業的全部道基（招賢池用）
static func for_profession(profession: String) -> Array:
	_ensure_loaded()
	var out: Array = []
	for d_v in (_by_profession.get(profession, []) as Array):
		out.append(d_v)
	return out


static func all() -> Array:
	_ensure_loaded()
	var out: Array = []
	for id in _by_id.keys():
		out.append(_by_id[id])
	return out


## 道基所屬職業（給 dao_path_of_base 用）
static func profession_of(key: Variant) -> String:
	var d := get_base(key)
	return String(d.profession) if d != null else ""

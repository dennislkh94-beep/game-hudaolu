extends Resource
class_name DaoBaseResource
## 道基資料（天生體質＋改命詞條池）。
## 新增一個道基＝新增一個 .tres，不必改程式。
## 見 docs/DUOJI.md §2、docs/DAO_BASES.md。

## 唯一 id（存檔用；改動會使舊存檔失效）
@export var id: StringName = &""

## 顯示名（如「銳金」）
@export var display_name: String = ""

## 一句話（DAO_BASES 的「一句話」欄）
@export_multiline var one_liner: String = ""

## 所屬職業（劍修／體修／藥修）——決定招賢池與技能表
@export var profession: StringName = &"劍修"

## ---- 天生體質層 ----
## 對基礎屬性的加減；鍵＝roster entry 欄位名
## （attack_power / max_hp / speed / crit_chance / heal_taken_mult / heart_demon）
@export var innate_deltas: Dictionary = {}

## max_hp 變動後當前 HP 的處理：clamp＝夾到上限；full＝回滿
@export_enum("clamp", "full") var innate_hp_policy: String = "clamp"

## 名冊／招賢顯示：天生被動說明
@export var innate_title: String = ""
@export var innate_summary: String = ""
@export var innate_numbers: String = ""
@export var innate_growth: String = ""

## ---- 改命層（異化）----
## 固有負面詞條 id（必填；對應 AFFIX_INFO 的鍵）
@export var negative_id: StringName = &""

## 正面詞條池：{技能五類 tag → [詞條 id…]}；空陣列＝該類不可改命
@export var positive_pools: Dictionary = {}


## 取某技能類的正面候選（回傳副本，避免外部改動污染資源）
func positives_for(tag_key: String) -> Array:
	var arr: Variant = positive_pools.get(tag_key, [])
	if arr is Array:
		return (arr as Array).duplicate()
	return []


## 是否可對該技能類改命（空池＝不可付費）
func can_alter(tag_key: String) -> bool:
	return positives_for(tag_key).size() > 0

## 詞條數值表：{詞條名 → 常數名 → 值}
## 讓 battle_state 不必依賴 GameSession；數值隨道基走。
## 例：{"噬心": {"team_demon": 1}, "飲血": {"ratio": 0.20}}
@export var affix_values: Dictionary = {}


## 取某詞條的某數值（找不到回傳 fallback）
func affix_value(affix: String, key: String, fallback: Variant = 0.0) -> Variant:
	var a: Variant = affix_values.get(affix, null)
	if a is Dictionary:
		var d: Dictionary = a
		if d.has(key):
			return d[key]
	return fallback

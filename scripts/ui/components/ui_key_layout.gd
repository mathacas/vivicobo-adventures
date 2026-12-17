@tool
class_name UIKeyLayout
extends Resource
## The keys of an on-screen keyboard as DATA (planos/ui-navegacao.md, 4): pages -> rows -> keys.
## Each row is one String of keys split by spaces. A key is what it types ("a", "1", "@"), or a
## special in braces; "*N" after it = N columns wide (default 1):
##   {bs} erase   {ok} confirm   {space} space   {shift} Shift   {gap} empty cell
##   {page:NAME} go to page NAME (the key shows NAME)
## Example (PIN): ["1 2 3", "4 5 6", "7 8 9", "{bs} 0 {ok}"]. Used by UIKeyGrid (UIKeypad,
## UIKeyboard); a custom layout is just another UIKeyLayout.

## Page name -> its rows (in order). The first page is the one that opens.
@export var pages := {}
## Page order (L1 / R1 and the {page:} keys); empty = the dictionary's order.
@export var page_order := PackedStringArray()


## One parsed key: {text, kind ("char" / "bs" / "ok" / "space" / "shift" / "gap" / "page"), cols, page}.
static func parse_key(token: String) -> Dictionary:
	var cols := 1
	var t := token
	var star := t.rfind("*")
	if star > 0 and t.substr(star + 1).is_valid_int():
		cols = maxi(t.substr(star + 1).to_int(), 1)
		t = t.left(star)
	if t.begins_with("{") and t.ends_with("}"):
		var inner := t.substr(1, t.length() - 2)
		if inner.begins_with("page:"):
			return {"text": inner.substr(5), "kind": "page", "cols": cols, "page": inner.substr(5)}
		return {"text": "", "kind": inner, "cols": cols, "page": ""}
	return {"text": t, "kind": "char", "cols": cols, "page": ""}


## The page names in order.
func names() -> PackedStringArray:
	return page_order if not page_order.is_empty() else PackedStringArray(pages.keys())


## Rows of page `name`, each an Array of parsed keys.
func rows(name: String) -> Array:
	var out := []
	for row: String in pages.get(name, PackedStringArray()):
		var keys := []
		for token in row.split(" ", false):
			keys.append(parse_key(token))
		out.append(keys)
	return out


## A layout of one page from its rows.
static func single(rows_list: PackedStringArray, name := "main") -> UIKeyLayout:
	var l := UIKeyLayout.new()
	l.pages = {name: rows_list}
	l.page_order = PackedStringArray([name])
	return l

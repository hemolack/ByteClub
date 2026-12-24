extends RefCounted

const Parts = preload("res://parts.gd")
const S = Parts.Structure
const FILE = "robot_fighters_chassis.json"
const TERMS = "https://steamcommunity.com/sharedfiles/workshoplegalagreement"
const MAX_BYTES = 12288
signal changed
var api
var pending = {}
var status = ""
var items = []
var downloads = {}

func attach(steam):
	if api==steam:
		return
	api = steam
	api.item_created.connect(created)
	api.item_updated.connect(updated)
	api.item_downloaded.connect(downloaded)

func available() -> bool:
	return api!=null and api.loggedOn() and api.getAppID()>0

func browse():
	if available():
		api.activateGameOverlayToWebPage("https://steamcommunity.com/workshop/browse/?appid=%d&searchtext=Robot+Fighters"%api.getAppID(),0)

func read_item(folder:String) -> Dictionary:
	if not folder.is_absolute_path():
		return {}
	var dir = DirAccess.open(folder)
	if not dir or dir.is_link(FILE):
		return {}
	var path = folder.path_join(FILE)
	if not FileAccess.file_exists(path):
		return {}
	var file = FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>MAX_BYTES:
		return {}
	var json = JSON.new()
	if json.parse(file.get_as_text())!=OK:
		return {}
	return Parts.read_design(json.data)

func refresh():
	items.clear()
	if not available():
		status = "Sign in to Steam to sync subscriptions."
		return
	var waiting = 0
	for id in api.getSubscribedItems(false):
		var state = api.getItemState(id)
		if not (state & 4) or state & 8:
			if not downloads.has(id) and api.downloadItem(id,true):
				downloads[id] = true
			waiting += 1
			continue
		var info = api.getItemInstallInfo(id)
		var doc = read_item(info.get("folder",""))
		if not doc.is_empty():
			items.append(doc)
	if pending.is_empty():
		status = "%d chassis found   /   %d pending"%[items.size(),waiting]

func downloaded(result:int,id:int,app_id:int):
	if not downloads.has(id) or app_id!=api.getAppID():
		return
	downloads.erase(id)
	if result==1:
		refresh()
	elif pending.is_empty():
		status = "Download failed (%d). Retry sync."%result
	changed.emit()

# A blueprint thumbnail contains no garage UI, persona, decals or other robot data.
func thumbnail(d:Dictionary) -> Image:
	var image = Image.create(512,512,false,Image.FORMAT_RGB8)
	image.fill(Color("0b121c"))
	for i in range(16,512,20):
		image.fill_rect(Rect2i(i,0,1,512),Color("1e3648"))
		image.fill_rect(Rect2i(0,i,512,1),Color("1e3648"))
	var hull = S.polygon(d)
	for y in range(8,504,2):
		for x in range(8,504,2):
			var p = (Vector2(256,256)-Vector2(x,y))/20
			if Geometry2D.is_point_in_polygon(p,hull):
				image.fill_rect(Rect2i(x,y,2,2),Color("3987a7") if x<256 else Color("57b1cc"))
	for cut in d.cuts:
		image.fill_rect(Rect2i(256-cut[2]*20,256-cut[3]*20,(cut[2]-cut[0])*20,(cut[3]-cut[1])*20),Color("0b121c"))
	for j in d.joints:
		image.fill_rect(Rect2i(98,253-j[0]*20,316,6),Color("ffb226"))
	return image

func publish(doc:Dictionary):
	if not pending.is_empty():
		return
	var data = Parts.read_design(doc)
	if not available() or data.is_empty():
		status = "Connect Steam and check the design."
		return
	var path = ProjectSettings.globalize_path("user://upload_%d_%d"%[Time.get_unix_time_from_system(),Time.get_ticks_usec()])
	var content = path.path_join("content")
	if DirAccess.dir_exists_absolute(path) or DirAccess.make_dir_recursive_absolute(content)!=OK:
		status = "Could not prepare the upload folder."
		return
	pending = {"app":api.getAppID(),"path":path,"content":content,"id":0,"name":data.shape.name,"terms":false}
	var file = FileAccess.open(content.path_join(FILE),FileAccess.WRITE)
	if not file or not file.store_string(JSON.stringify(data)):
		finish("Could not save the design for upload.")
		return
	file.close()
	if thumbnail(data.shape).save_png(path.path_join("preview.png"))!=OK:
		finish("Could not create the preview.")
		return
	status = "Creating Workshop item…"
	api.createItem(pending.app,0)

func created(result:int,id:int,terms:bool):
	if pending.is_empty() or pending.id!=0:
		return
	if result!=1 or id<=0:
		finish("Steam could not create the item (%d)."%result)
		return
	pending.id = id
	pending.terms = terms
	var handle = api.startItemUpdate(pending.app,id)
	if handle==-1 or not api.setItemTitle(handle,"Robot Fighters • "+pending.name) or not api.setItemDescription(handle,"Custom chassis for Robot Fighters. Subscribe, then sync in Chassis Studio.") or not api.setItemTags(handle,["Robot Fighters","Chassis"],false) or not api.setItemContent(handle,pending.content) or not api.setItemPreview(handle,pending.path.path_join("preview.png")) or not api.setItemVisibility(handle,0):
		finish("Steam rejected item data. Check item %d."%id)
		return
	status = "Uploading "+pending.name+"…"
	api.submitItemUpdate(handle,"New chassis design")

func updated(result:int,terms:bool,id:int):
	if pending.is_empty() or id!=pending.id:
		return
	if result!=1:
		finish("Upload failed (%d). Check item %d."%[result,id])
		return
	var agree = terms or pending.terms
	finish("Accept the Workshop agreement on Steam." if agree else "Published item %d."%id)
	api.activateGameOverlayToWebPage("steam://url/CommunityFilePage/"+str(id),0)

func finish(message:String):
	for path in [pending.content.path_join(FILE),pending.path.path_join("preview.png"),pending.content,pending.path]:
		DirAccess.remove_absolute(path)
	pending.clear()
	status = message
	changed.emit()

class_name WeightReplayViewer
extends Node2D
## Optional PC review, separate from the live match and from progression.
signal closed
const INK:=Color("171412")
const BONE:=Color("f2e6d3")
const DIM:=Color("b6a798")
const LINE:=Color("55463e")
const NEG:=Color("e56849")
const POS:=Color("80c9be")
const FONT=preload("res://assets/weight/menu/PlexRegular.ttf")
const BOLD=preload("res://assets/weight/menu/PlexBold.ttf")
var tape:WeightReplay
var source_view:WeightView
var sim:Weight
var view:WeightView
var overlay:CanvasLayer
var panel:Control
var cursor:=0
var seeking:Weight
var seek_at:=0
var seek_target:=0
var resume_after_seek:=false
var playing:=false
var rate_index:=1
const RATES:=[0.5,1.0,2.0]
var accumulator:=0.0
var timeline:=Rect2()
var areas:Array=[]
var dragging:=false
var drag_at:=0
var last_size:=Vector2.ZERO
var sfx_enabled:=true
var reduce_flashes:=false
var sfx_level:=100
var gamepad_help:=false
var sound:AudioStreamPlayer
var saved_sfx:Dictionary={}
var closing:=false
var selected_mark:=-1
var pressed_action:=""

func _ready()->void:
	if tape==null or not tape.valid():
		closed.emit()
		queue_free()
		return
	view=WeightView.new()
	overlay=CanvasLayer.new()
	panel=Control.new()
	sound=AudioStreamPlayer.new()
	view.shared_art=source_view
	source_view=null
	add_child(view)
	view.tactical=true
	view.close_camera=false
	view.motion_scale=0
	view.reduce_flashes=reduce_flashes
	view.helms=tape.equipment.get("helms",[0,1,2,3]).duplicate()
	view.balls=tape.equipment.get("balls",[0,0,0,0]).duplicate()
	view.metals=tape.equipment.get("metals",[0,0,0,0]).duplicate()
	sim=tape.new_sim()
	view.start(sim)
	overlay.layer=12
	add_child(overlay)
	overlay.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(_paint)
	add_child(sound)
	sound.volume_db=-10.0+linear_to_db(maxf(0.001,float(sfx_level)/100.0))
	for n in ["hit","smash","ruin","perfect","precise","miss","clash"]:
		var path:="res://assets/weight/%s.wav"%n
		if ResourceLoader.exists(path):saved_sfx[n]=load(path)
	_layout()
	# Start near the last meaningful mistake, or the last successful interaction.
	var first:=0
	for m in tape.marks:
		if int(m.mood)<0:first=int(m.at)
	if first==0 and not tape.marks.is_empty():first=int(tape.marks[-1].at)
	if first>0:seek(maxi(0,first-3*Weight.TPS),false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _layout()->void:
	var s:=get_viewport_rect().size
	if s==last_size:return
	last_size=s
	# view._combat_box reserves another 84 px from its bottom.
	view.box=Rect2(0,64,s.x,maxf(1,s.y-64-78))
	panel.queue_redraw()

func _process(dt:float)->void:
	if closing or tape==null or not tape.valid():return
	_layout()
	if seeking!=null:
		# Bounded seek work per frame, not an unbroken resimulation on the UI thread.
		var until:=Time.get_ticks_usec()+7500
		var n:=0
		while seek_at<seek_target and n<300 and Time.get_ticks_usec()<until:
			tape.advance(seeking,seek_at)
			seek_at+=1;n+=1
		if seek_at>=seek_target:
			sim=seeking;seeking=null
			cursor=seek_target
			view.start(sim)
			view.prev=view.cur
			playing=resume_after_seek and cursor<tape.length()
			accumulator=0.0
	elif playing:
		accumulator+=minf(dt,0.1)*Weight.TPS*RATES[rate_index]
		var n:=mini(14,int(accumulator))
		if n>0:accumulator-=n
		for k in n:
			if cursor>=tape.length():
				playing=false;break
			tape.advance(sim,cursor)
			cursor+=1
			view.sync()
			_play_event(sim.events)
		if cursor>=tape.length():playing=false
		if selected_mark>=0 and cursor>int(tape.marks[selected_mark].at)+4*Weight.TPS:selected_mark=-1
	if not playing:view.prev=view.cur
	panel.queue_redraw()

func _play_event(events:Array)->void:
	if not sfx_enabled:return
	for e in events:
		if e.get("p",-1)!=0 and e.get("by",-1)!=0 and e.get("q",-1)!=0:continue
		var name:=""
		match e.get("e",""):
			"hit":name="ruin" if e.get("kill",false) else ("smash" if e.get("dmg",1)>=2 else "hit")
			"perfect":name="precise" if e.get("precise",false) else "perfect"
			"miss":name="miss"
			"clash":name="clash"
		if saved_sfx.has(name):
			sound.stream=saved_sfx[name]
			sound.pitch_scale=clampf(sqrt(float(RATES[rate_index])),0.78,1.35)
			sound.play()
			return

func seek(at:int,resume:=false,keep_mark:=false)->void:
	if tape==null:return
	if not keep_mark:selected_mark=-1
	seek_target=clampi(at,0,tape.length())
	playing=false
	sound.stop()
	resume_after_seek=resume
	if seek_target==cursor and seeking==null:
		playing=resume and cursor<tape.length()
		return
	# Reconstruct a separate sim; previous committed frame remains on screen.
	var base:Array=tape.seek_base(seek_target)
	seeking=base[0]
	seek_at=int(base[1])
	accumulator=0.0

func _event_index(forward:bool)->int:
	var index:=-1
	if selected_mark>=0:
		index=selected_mark+(1 if forward else -1)
	elif forward:
		for i in tape.marks.size():
			if int(tape.marks[i].at)>cursor:
				index=i;break
	else:
		for i in range(tape.marks.size()-1,-1,-1):
			if int(tape.marks[i].at)<cursor:
				index=i;break
	return index if index>=0 and index<tape.marks.size() else -1

func _jump(forward:bool)->void:
	var index:=_event_index(forward)
	if index>=0:
		selected_mark=index
		seek(maxi(0,int(tape.marks[index].at)-2*Weight.TPS),false,true)

func _action(a:String)->void:
	if a.begins_with("focus_"):
		view.me=clampi(int(a.trim_prefix("focus_")),0,sim.PLAYERS-1)
		view.close_camera=true
		view.aim_look=Vector2.ZERO
		return
	match a:
		"close":_close()
		"toggle":
			if seeking!=null:resume_after_seek=not resume_after_seek
			elif cursor>=tape.length():seek(0,true)
			else:playing=not playing
		"prev":_jump(false)
		"next":_jump(true)
		"speed":rate_index=(rate_index+1)%RATES.size()
		"camera":view.close_camera=not view.close_camera
		"start":seek(0,false)

func _close()->void:
	if closing:return
	closing=true
	sound.stop()
	closed.emit()
	queue_free()

func _tick_at(x:float)->int:
	return roundi(clampf((x-timeline.position.x)/maxf(1,timeline.size.x),0,1)*tape.length())

func _input(e:InputEvent)->void:
	if closing or tape==null:return
	if e is InputEventJoypadButton and e.pressed:
		gamepad_help=true
		match e.button_index:
			JOY_BUTTON_B:_action("close")
			JOY_BUTTON_A,JOY_BUTTON_START:_action("toggle")
			JOY_BUTTON_DPAD_LEFT:seek(cursor-5*Weight.TPS,false)
			JOY_BUTTON_DPAD_RIGHT:seek(cursor+5*Weight.TPS,false)
			JOY_BUTTON_DPAD_UP:_action("prev")
			JOY_BUTTON_DPAD_DOWN:_action("next")
			JOY_BUTTON_Y:_action("camera")
			JOY_BUTTON_X:_action("speed")
			JOY_BUTTON_LEFT_SHOULDER:_action("focus_%d"%posmod(view.me-1,sim.PLAYERS))
			JOY_BUTTON_RIGHT_SHOULDER:_action("focus_%d"%posmod(view.me+1,sim.PLAYERS))
			_:return
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo:
		gamepad_help=false
		var k:Key=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if k>=KEY_1 and k<=KEY_8:
			_action("focus_%d"%(k-KEY_1))
			get_viewport().set_input_as_handled()
			return
		match k:
			KEY_ESCAPE:_action("close")
			KEY_SPACE:_action("toggle")
			KEY_LEFT:seek(cursor-5*Weight.TPS,false)
			KEY_RIGHT:seek(cursor+5*Weight.TPS,false)
			KEY_UP:_action("prev")
			KEY_DOWN:_action("next")
			KEY_V:_action("camera")
			KEY_R:_action("start")
			_:return
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		gamepad_help=false
		if e.pressed and timeline.grow(7).has_point(e.position):
			dragging=true
			drag_at=_tick_at(e.position.x)
			playing=false
			# Keep the last committed scene while the player chooses a new frame.
			seeking=null;resume_after_seek=false;selected_mark=-1
			sound.stop()
			get_viewport().set_input_as_handled()
		elif not e.pressed and dragging:
			dragging=false
			seek(_tick_at(e.position.x),false)
			get_viewport().set_input_as_handled()
		elif e.pressed:
			pressed_action=""
			for a in areas:
				if a[0].has_point(e.position):
					pressed_action=a[1]
					get_viewport().set_input_as_handled()
					break
		else:
			for a in areas:
				if a[0].has_point(e.position) and a[1]==pressed_action:
					_action(a[1])
					get_viewport().set_input_as_handled()
					break
			pressed_action=""
	elif e is InputEventMouseMotion and dragging:
		drag_at=_tick_at(e.position.x)
		get_viewport().set_input_as_handled()

func _text(text_:String,at:Vector2,size:int,color:Color,font:Font=FONT,align:=0,width:float=-1)->void:
	var n:=size
	var m:=font.get_string_size(text_,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	while width>0 and m>width and n>11:
		n-=1;m=font.get_string_size(text_,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	var x:=at.x if align==1 else (at.x-m if align==2 else at.x-m/2)
	panel.draw_string(font,Vector2(x,at.y+font.get_ascent(n)*0.5-font.get_descent(n)*0.5),text_,HORIZONTAL_ALIGNMENT_LEFT,-1,n,color)

func _time(n:int)->String:
	var seconds:=n/Weight.TPS
	return "%d:%02d"%[seconds/60,seconds%60]

func _button(r:Rect2,caption:String,action:String,emph:=false,enabled:=true)->void:
	var hover:=r.has_point(panel.get_local_mouse_position()) and enabled
	var c:=Color("d1432e") if emph else (Color("382c26") if hover else Color("2b241f"))
	if pressed_action==action and hover:c=c.darkened(0.16)
	panel.draw_rect(r,c if enabled else Color(0.12,0.11,0.10,1))
	panel.draw_rect(r,LINE if enabled else Color("332c27"),false,1.0)
	_text(caption,r.get_center(),15,BONE if enabled else DIM,BOLD,0,r.size.x-8)
	if enabled:areas.append([r,action])

func _nearest_mark(at:int)->Dictionary:
	var candidate:Dictionary={}
	for m in tape.marks:
		if int(m.at)>at:break
		candidate=m
	if candidate.is_empty() or at-int(candidate.at)>4*Weight.TPS:
		for m in tape.marks:
			if int(m.at)>=at:return m
	return candidate

func _paint()->void:
	if tape==null or not tape.valid() or sim==null:return
	var s:=panel.size
	if s.x<100 or s.y<100:return
	areas.clear()
	panel.draw_rect(Rect2(0,0,s.x,60),INK)
	panel.draw_rect(Rect2(0,59,s.x,1),LINE)
	_text("ПОВТОР БОЯ",Vector2(22,22),24,BONE,BOLD,1)
	_text(WeightLadder.ARENAS[int(tape.rules.get("arena",0))]+"  /  "+("%d-е место"%tape.finish_place),Vector2(22,46),15,DIM,FONT,1)
	# Actual health of the fighters on the frame being reviewed.
	var left:=minf(240.0,s.x*0.25)
	var right:=s.x-135
	var w:=(right-left)/maxf(1.0,sim.PLAYERS)
	for p in sim.players:
		var x:=left+w*p.id
		if w<28:break
		var c:=WeightView.TEAM[p.id]
		var r:=Rect2(x,5,w,48)
		areas.append([r,"focus_%d"%p.id])
		if p.id==view.me or r.has_point(panel.get_local_mouse_position()):panel.draw_rect(r,Color("322922"))
		if p.id==view.me:panel.draw_rect(Rect2(x+4,49,w-8,2),c)
		var nm:="Ты" if p.id==0 else tape._name(p.id)
		_text(nm,Vector2(x+w/2,20),15,BONE if p.alive else DIM,BOLD,0,w-5)
		for i in int(sim.rules.hp):
			var a:=(w-10)/int(sim.rules.hp)
			panel.draw_rect(Rect2(x+5+i*a,37,a-2,6),c if p.alive and i<p.hp else Color("50433d"))
	_button(Rect2(s.x-116,10,96,40),"B · Выход" if gamepad_help else "ESC · Выход","close")
	var top:=s.y-155
	panel.draw_rect(Rect2(0,top,s.x,155),INK)
	panel.draw_rect(Rect2(0,top,s.x,1),LINE)
	var at:=drag_at if dragging else (seek_target if seeking!=null else cursor)
	var m:Dictionary=tape.marks[selected_mark] if selected_mark>=0 and not dragging else _nearest_mark(at)
	var left_text:="Выбери кадр для разбора"
	var detail:=""
	var mood:=0
	if not m.is_empty():
		left_text=("Далее · " if int(m.at)>at else "")+_time(int(m.at))+"  "+str(m.title)
		detail=str(m.detail)
		mood=int(m.mood)
	_text(left_text,Vector2(22,top+19),20,NEG if mood<0 else (POS if mood>0 else BONE),BOLD,1,s.x*0.57)
	_text(detail,Vector2(22,top+42),14,DIM,FONT,1,s.x*0.56)
	if seeking!=null:
		_text("Переход к кадру…",Vector2(s.x-22,top+22),16,DIM,FONT,2)
	else:_text(_time(at)+" / "+_time(tape.length()),Vector2(s.x-22,top+23),24,BONE,BOLD,2)
	if not tape.marks.is_empty() and s.x>=960:
		panel.draw_rect(Rect2(s.x-245,top+38,7,7),NEG)
		_text("Ошибка / урон",Vector2(s.x-232,top+42),12,DIM,FONT,1)
		panel.draw_rect(Rect2(s.x-132,top+38,7,7),POS)
		_text("Удачный приём",Vector2(s.x-119,top+42),12,DIM,FONT,1)
	timeline=Rect2(22,top+62,s.x-44,13)
	panel.draw_rect(timeline,Color("3b322c"))
	var frac:=float(at)/maxf(1,tape.length())
	panel.draw_rect(Rect2(timeline.position,Vector2(timeline.size.x*frac,timeline.size.y)),Color("a07b62"))
	for q in tape.marks:
		var xx:=timeline.position.x+timeline.size.x*float(q.at)/maxf(1,tape.length())
		var c:=NEG if q.mood<0 else (POS if q.mood>0 else DIM)
		panel.draw_rect(Rect2(xx-1,timeline.position.y-4,2,timeline.size.y+8),c)
	var head:=timeline.position+Vector2(timeline.size.x*frac,timeline.size.y/2)
	panel.draw_rect(Rect2(head-Vector2(3,12),Vector2(6,24)),BONE)
	var bw:=minf(132.0,(s.x-70)/6.0)
	var gap:=8.0
	var x0:=s.x/2-(6*bw+5*gap)/2
	var y:=top+91
	var buttons:=[["К началу","start"],["‹ Событие","prev"],["Пауза" if playing or seeking!=null and resume_after_seek else "Смотреть","toggle"],["Событие ›","next"],["%.1f×"%RATES[rate_index],"speed"],["Крупно" if not view.close_camera else "Обзор","camera"]]
	for i in buttons.size():
		var enabled:=(_event_index(false)>=0 if i==1 else (_event_index(true)>=0 if i==3 else true))
		_button(Rect2(x0+i*(bw+gap),y,bw,40),buttons[i][0],buttons[i][1],i==2,enabled)
	var help:="A · воспроизведение    ← → · 5 секунд    ↑ ↓ · события    X · скорость    Y · камера    LB/RB · боец" if gamepad_help else "SPACE · воспроизведение    ← → · 5 секунд    ↑ ↓ · события    V · камера    1–8 · боец"
	_text(help,Vector2(s.x/2,s.y-11),12,DIM,FONT,0,s.x-20)

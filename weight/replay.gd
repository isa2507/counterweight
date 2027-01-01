class_name WeightReplay
extends RefCounted
## Local single-match review. Only actual per-tick commands enter this tape;
## replay never re-runs bots, saves progress or modifies the live simulation.
## 6 bytes per player per simulation tick; at 330s and 8 players ≈950 KB.
const STRIDE := 6
const LIMIT := 60*420
# In-memory exact states every six seconds. Playback still uses original input;
# checkpointing prevents a long match from taking seconds to jump near its end.
const CHECKPOINT := 6*60
var checkpoints:Array[Dictionary]=[]
var sim_fields:PackedStringArray
var player_fields:PackedStringArray
var core_fields:PackedStringArray
var rules:Dictionary
var identities:Array
var equipment:Dictionary
var data := PackedByteArray()
var marks:Array[Dictionary]=[]
var players:=0
var coasts:=0
var sealed:=false
var invalid:=false
var finish_place:=0

func _init(s:Weight=null,names:Array=[],kit:Dictionary={}) -> void:
	if s==null: return
	rules=s.rules.duplicate(true)
	identities=names.duplicate()
	equipment=kit.duplicate(true)
	players=s.PLAYERS
	if players<2 or players>8 or s.tick!=0:invalid=true
	if not invalid:
		sim_fields=_fields(s,["players","cores"])
		player_fields=_fields(s.players[0])
		core_fields=_fields(s.cores[0])

func count()->int:
	return data.size()/(players*STRIDE) if players>0 else 0

func length()->int:
	return count()+coasts

func valid()->bool:
	return sealed and not invalid and count()>0 and players>=2 and players<=8

func capture(inp:Array,events:Array,sim:Weight=null)->void:
	if sealed or invalid: return
	if count()>=LIMIT or inp.size()!=players:
		invalid=true
		return
	for f in inp:
		if not f is Array or f.size()<7:
			invalid=true;return
		var x:=int(f[0])
		var y:=int(f[1])
		var a:=int(f[3])+2
		if abs(x)>127 or abs(y)>127 or a<0 or a>Weight.N+1:
			invalid=true;return
		data.append(x+127)
		data.append(y+127)
		data.append(int(bool(f[2])) | (int(bool(f[4]))<<1) | (int(bool(f[5]))<<2) | (int(bool(f[6]))<<3) | (int(f.size()>7 and f[7]>0)<<4) | (int(int(f[4])==2)<<5) | (int(f.size()>7 and int(f[7])&3==2)<<6) | (int(f.size()>7 and int(f[7])>=4)<<7))      # пятый бит - толчок щитом, шестой - ложная способность
		data.append(a & 255)
		data.append(a>>8)
		data.append(clampi(int(f[8]),0,255) if f.size()>8 else 0)
	var tick:=count()
	if sim!=null and tick%CHECKPOINT==0 and sim.tick==tick:
		checkpoints.append({"at":tick,"sim":_dump(sim,sim_fields),"players":sim.players.map(func(p):return _dump(p,player_fields)),"cores":sim.cores.map(func(c):return _dump(c,core_fields))})
	for e in events:
		_mark(e,tick)

func coast()->void:
	if not sealed and not invalid:coasts+=1

func finish(place:int)->void:
	sealed=true
	finish_place=place

func commands(at:int)->Array:
	if at<0 or at>=count():return []
	var out:Array=[]
	var i:=at*players*STRIDE
	for n in players:
		var flags:=int(data[i+2])
		var a:=int(data[i+3])+(int(data[i+4])<<8)-2
		out.append([int(data[i])-127,int(data[i+1])-127,flags&1,a,((flags>>1)&1)*(1+((flags>>5)&1)),(flags>>2)&1,(flags>>3)&1,((flags>>4)&1)*(1+((flags>>6)&1)+4*((flags>>7)&1)),int(data[i+5])])
		i+=STRIDE
	return out

func new_sim()->Weight:
	return Weight.new(rules.duplicate(true))

func _fields(o:Object,exclude:Array=[])->PackedStringArray:
	var names:=PackedStringArray()
	for p in o.get_property_list():
		if (int(p.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE)!=0 and p.name not in exclude:names.append(p.name)
	return names

func _copy(v:Variant)->Variant:
	match typeof(v):
		TYPE_ARRAY,TYPE_DICTIONARY:return v.duplicate(true)
		TYPE_OBJECT:                               # великан и событие арены: своя копия, иначе живой бой испортит снимок
			if v==null:return null
			var twin:Object=v.get_script().new()
			for k in _fields(v):twin.set(k,_copy(v.get(k)))
			return twin
		TYPE_PACKED_BYTE_ARRAY,TYPE_PACKED_INT32_ARRAY,TYPE_PACKED_INT64_ARRAY,TYPE_PACKED_FLOAT32_ARRAY,TYPE_PACKED_FLOAT64_ARRAY,TYPE_PACKED_STRING_ARRAY,TYPE_PACKED_VECTOR2_ARRAY,TYPE_PACKED_VECTOR3_ARRAY,TYPE_PACKED_COLOR_ARRAY:return v.duplicate()
	return v

func _dump(o:Object,fields:PackedStringArray)->Array:
	var out:Array=[]
	for k in fields:out.append(_copy(o.get(k)))
	return out

func _restore(o:Object,fields:PackedStringArray,values:Array)->void:
	for i in fields.size():o.set(fields[i],_copy(values[i]))

## Return a separate exact state at the best checkpoint not later than the target.
func seek_base(at:int)->Array:
	var s:=new_sim()
	for i in range(checkpoints.size()-1,-1,-1):
		var q:Dictionary=checkpoints[i]
		if int(q.at)>at:continue
		_restore(s,sim_fields,q.sim)
		for n in s.PLAYERS:
			_restore(s.players[n],player_fields,q.players[n])
			_restore(s.cores[n],core_fields,q.cores[n])
		return [s,int(q.at)]
	return [s,0]

func advance(s:Weight,at:int)->bool:
	if at<0 or at>=length():return false
	if at>=count():return s.coast()
	s.step(commands(at))
	return true

func _name(id:int)->String:
	return str(identities[id]) if id>=0 and id<identities.size() else "Арена"

func _mark(e:Dictionary,at:int)->void:
	var id:=int(e.get("p",-1))
	var by:=int(e.get("by",-1))
	var q:=int(e.get("q",-1))
	var title:=""
	var mood:=0
	var detail:=""
	match str(e.get("e","")):
		"hit":
			var dmg:=int(e.get("dmg",1))
			if id==0:
				title="Получен удар · −%d"%dmg
				detail="Пар" if e.get("how","")=="steam" else "Железный великан" if e.get("how","")=="giant" else "Событие арены" if e.get("how","")=="event" else ("Обвал" if e.get("how","")=="fall" else (_name(by)+" · возврат цепи" if e.get("how","")=="back" else _name(by)))
				mood=-1
			elif by==0:
				title="Попадание · −%d"%dmg;detail=_name(id);mood=1
				if int(e.get("bank",0))>0:detail+=" · рикошет"
		"perfect":
			if id==0:title="Точный перехват" if e.get("precise",false) else "Перехват";detail=_name(q);mood=1
			elif q==0:title="Ядро перехвачено";detail=_name(id);mood=-1
		"miss":
			if id==0:
				title="Перехват не удался"
				detail={"early":"Слишком рано","late":"Слишком поздно","side":"Не лицом к ядру"}.get(str(e.get("why","")),"Нет контакта")
				mood=-1
		"whiff":
			if id==0:title="Сильный удар мимо";detail="Цепь удерживает бойца";mood=-1
		"dodge":
			if id==0:title="Уклонение";detail=_name(q);mood=1
		"clash":
			if id==0 or q==0:
				title="Столкновение ядер"
				var win:=int(e.get("win",-1))
				detail="Твоё ядро сильнее" if win==0 else ("Соперник пробил" if win>0 else ("Оба ослабли и летят дальше" if e.get("soft",false) else "Одинаковая сила"))
				mood=1 if win==0 else (-1 if win>0 else 0)
		"ram_stop":
			if id==0:title="Таран остановлен";detail="Щит удержал";mood=1
			elif q==0:title="Таран упёрся в щит";detail=_name(id);mood=-1
		"help":
			if id==0:title="Помощь";detail=_name(q);mood=1
		"out":
			if id==0:title="Выбытие";detail=_name(by);mood=-1
			elif by==0:title="Соперник выбит";detail=_name(id);mood=1
	if title!="":
		marks.append({"at":at,"title":title,"detail":detail,"mood":mood,"kind":str(e.get("e","")),"cause":str(e.get("how",e.get("why","")))})

## Post-fight feedback from actual recorded events, not a mid-match advantage.
## Prefer a concrete repeated mistake; do not infer player intent from a loss.
func coaching(stats:Dictionary,place:int) -> String:
	var causes:={}
	for m in marks:
		if int(m.get("mood",0))>=0:continue
		var key:=str(m.get("kind",""))+":"+str(m.get("cause",""))
		causes[key]=int(causes.get(key,0))+1
	if int(causes.get("hit:fall",0))>0:
		return "Совет: край покраснел, значит, сейчас упадёт. Уходи на целую плиту заранее."
	if int(causes.get("miss:side",0))>=2:
		return "Совет: прежде чем жать ПКМ, наведи курсор на летящее ядро."
	if int(causes.get("miss:early",0))>=2:
		return "Совет: ПКМ жми в последний миг, когда ядро уже почти у тебя."
	if int(causes.get("whiff:",0))>=2:
		return "Совет: враг ушёл с линии? Подними блок, и замах сбросится. Не бей сильно в пустоту."
	if int(causes.get("hit:back",0))>=2:
		return "Совет: не стой между врагом и его ядром. Возвращаясь, оно тоже бьёт."
	if int(causes.get("hit:steam",0))>0 or int(causes.get("hit:blast",0))>0:
		return "Совет: решётка раскалилась или котёл загудел, сразу уходи."
	if int(stats.get("tries",0))>=3 and int(stats.get("catches",0))==0:
		return "Совет: лови ядро в последний миг и лицом к нему."
	if int(stats.get("throws",0))>=4 and int(stats.get("hits",0))==0:
		return "Совет: целься туда, где враг будет, а не туда, где он стоит."
	if int(stats.get("precise",0))>0:
		return "Совет: поймал чужое ядро, сразу бросай его обратно."
	if int(stats.get("dodges",0))==0 and place>1:
		return "Совет: увидел красную дорожку, уходи рывком. Сильный удар проходит сквозь блок."
	return "Совет: попал, сразу меняй место. Пока ядро возвращается, ты открыт."

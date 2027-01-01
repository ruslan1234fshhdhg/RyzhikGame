extends "res://ui/kit.gd"

const AndroidCards = preload("res://systems/android_cards.gd")
const Ads = preload("res://systems/test_ads.gd")
const Pay = preload("res://systems/test_pay.gd")
const Card = preload("res://ui/postcard.gd")
const W = 862
var ads = Ads.new()
var pay = Pay.new()
var app
var profile
var p
var kind
var arg
var body
var title
var scroll
var box
var y = 0.0
var close_action
var timer_label
var postcard
var recipient
var occasion = 0
var status
var saving = false
var starters = []
var choices = []
var start_count
var start_base = 0
var parcel_time

func show_dialog(main, page, param):
	app = main
	profile = app.profile
	profile.tick()
	p = profile.p
	kind = page
	arg = param
	size = app.screen.size
	mouse_filter = MOUSE_FILTER_STOP
	paint(self,0,0,size.x,size.y,"061936b9")
	box = panel(self,54,0,972,600,"fff5df","ffd292",68,15)
	scroll = ScrollContainer.new()
	put(box,scroll,51,149,882,300)
	scroll.mouse_filter = MOUSE_FILTER_STOP
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body = layer(scroll,0,0,W,300)
	close_action = app.dismiss
	build()
	body.custom_minimum_size = Vector2(W,y)
	scroll.size.y = minf(y,size.y-367)
	box.size.y = scroll.size.y+190
	box.position.y = (size.y-box.size.y)*0.5
	label(box,title,118,18,736,111,71,INK,HEAD)
	if close_action:
		button(box,"",859,20,91,91,back,"paper",35,"close")
	box.pivot_offset = box.size*0.5
	box.scale = Vector2.ONE*0.94
	box.create_tween().tween_property(box,"scale",Vector2.ONE,0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func back():
	if close_action and not saving:
		close_action.call()

func tick():
	if is_instance_valid(parcel_time) and profile.now()>=p.parcel_time:
		app.dialog("parcel")
	elif is_instance_valid(parcel_time):
		parcel_time.text = "Откроется через "+app.parcel_countdown()
	if is_instance_valid(timer_label):
		timer_label.text = life_text()

func go(page,param = null):
	return app.dialog.bind(page,param)

func text_line(s,height = 114,px = 44,tint = INK):
	var node = label(body,s,2,y,W-4,height,px,tint,BODY,0,true)
	y += height+14
	return node

func heading(s):
	label(body,s,4,y,W-8,85,54,INK,HEAD)
	y += 100

func action(s,fn,style_name = "gold",off = false,icon = ""):
	var node = button(body,s,4,y,W-8,114,fn,style_name,46,icon,off)
	y += 143
	return node

func row(s,caption,fn,off = false,icon = ""):
	var paper = panel(body,0,y,W,126,"f6e2bf","f6e2bf",33)
	var padding = 18
	if icon:
		picture(paper,icon,20,25,76,76,INK if icon in ["bowl","paw"] else Color.WHITE)
		padding = 104
	label(paper,s,padding,0,536-padding,126,42)
	button(paper,caption,557,12,287,94,fn,"paper",39,"",off)
	y += 149

func portrait(key = "gift"):
	var frame = panel(body,302,y,258,258,"fffefd","ffdb8d",129)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	picture(frame,key,0,0,258,258)
	y += 275

func cat(key):
	var node = picture(body,key,293,y,276,268)
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	y += 276

func balance():
	picture(body,"coin",123,y,73,73)
	label(body,p.coins,200,y,194,74,50)
	picture(body,"gem",452,y,76,76)
	label(body,p.gems,534,y,194,74,50)
	y += 98

func build():
	match kind:
		"pause":
			title = "Пауза"
			text_line(app.mission(p.round))
			action("Продолжить",app.dismiss)
			action("Выйти" if profile.unlimited() else "Выйти  ·  −1 жизнь",abandon,"mint")
			action("Заново" if profile.unlimited() else "Заново  ·  −1 жизнь",app.retry.bind(p.round.id),"paper",false,"restart")
			action("Отчёт о проблеме",go("report"),"paper")
		"level": level()
		"parcel": parcel()
		"diary": diary()
		"bank": bank()
		"mission":
			title = app.mission(p.round)
			cat("watch")
			for i in 5:
				picture(body,"t",37+161*i,y,136,136).texture = flower("t",i+1)
				label(body,["1","2","3","4–6","7–9"][i],36+161*i,y+129,136,63,41)
			y += 204
			text_line("Золотое кольцо отмечает цветок, которому хватит одной вспышки рядом.",144,37)
			if app.game.enabled("cat"):
				text_line("За каждые 6 цветений Рыжик бьёт лапкой.",96,37)
			if app.game.enabled("long_chain") and app.game.enabled("rainbow"):
				text_line("За 7, 10 и 14 звеньев получишь 1, 2 и 3 радужных бутона.",148,37)
			text_line("От 10 силы соседи получат +3. От 37 первый круг получит +6, второй +3.",140,37)
			text_line(app.TIPS.get(app.game.spec(p.round).mode,"Сила складывается на последнем цветке."),136,37)
			var ts = app.game.thresholds(p.round)
			if p.round.get("v6",false):
				text_line("Победа даёт звезду. Каждый сбережённый базовый ход раскрывает цветок в солнечном букете.",212,37)
				text_line("За цветок — 100 очков, ещё 20 за единицу силы и 40 за каждого соседа в букете.",174,37)
				text_line("Три звезды также даст линия от 8 цветов с 20 раскрытиями за ход, если в конце останется хотя бы %d базовых хода." % app.game.required_savings(p.round,2),249,37)
				text_line("Очки после базовых ходов не повышают оценку.",120,37)
			else:
				text_line("За победу даётся одна звезда. Больше можно получить за очки или за экономию ходов.",164,37)
			if app.game.balance(p.round).get("rating_model","score")=="efficiency":
				text_line("Считаются только %d базовых ходов. Дополнительные ходы не увеличивают запас." % app.game.spec(p.round).moves,156,37)
				text_line("2 звезды · %d очк. или запас от %d\n3 звезды · %d очк. или запас от %d" % [ts[1],app.game.required_savings(p.round,2),ts[2],app.game.required_savings(p.round,3)],130,37)
			else:
				text_line("Две звезды от %d\nТри звезды от %d" % [ts[1],ts[2]],136,42)
			action("Попробовать",app.dismiss)
			action("Подсказка для цели",reveal,"mint",false,"hint")
			action("Подсказка на очки",score_reveal,"plum",false,"star")
		"win": victory()
		"lost": defeat()
		"tool":
			title = app.TOOLS[arg]
			text_line(app.INFO[arg],157)
			if profile.available(arg):
				balance()
				action("Купить за %d крист." % profile.PRICES[arg],purchase_tool.bind(arg),"gold",p.gems<profile.PRICES[arg],"gem")
				action("Три за %d крист." % profile.PACK_PRICES[arg],purchase_tool.bind(arg,true),"plum",p.gems<profile.PACK_PRICES[arg],"gem")
				action("Магазин",go("market"),"paper")
			else:
				text_line("Откроется после уровня %d" % profile.OPEN[arg],107)
		"feed": feed()
		"decor": decor()
		"wardrobe": wardrobe()
		"events": events()
		"market": market()
		"lives":
			title = "Жизни"
			cat("happy")
			balance()
			timer_label = text_line(life_text(),140)
			action("Заполнить за 12 кристаллов",refill,"gold",p.lives>=5 or p.gems<12,"gem")
			action("30 минут без потерь  ·  18 крист.",buy_time,"plum",p.gems<18,"gem")
			action("Магазин",go("market"),"mint")
			text_line("Одна жизнь восстанавливается за 10 минут.",126,38)
		"ad":
			title = "Тест рекламы"
			ads.request(arg)
			close_action = null
			var reward = {"moves":"+3 хода","double":"Удвоение монет","parcel":"Два супербутона"}.get(arg,"Усилитель")
			heading(reward)
			text_line("Реального ролика нет. Можно проверить выдачу награды или отменить просмотр.",193)
			action("Завершить просмотр",finish_ad.bind(true))
			action("Отмена",finish_ad.bind(false),"paper")
		"payment":
			title = "Тестовая покупка"
			close_action = finish_payment.bind(false)
			pay.request(p,arg)
			if arg in Pay.SPECIAL:
				var desc = "Копилка  ·  %d монет" % p.jar if arg==7 else Pay.SPECIAL[arg][0]
				cat({6:"coin",7:"bank",8:"santa",9:"beehat"}[arg])
				heading(desc+"  ·  %d ₽" % Pay.SPECIAL[arg][1])
				text_line("Демо покупки. Деньги не списываются.",135,40)
			else:
				text_line("Будет добавлено %d кристаллов. Списания денег нет." % Pay.PACKS[arg][0],172)
			action("Подтвердить тест",finish_payment.bind(true),"gold",false,"gem")
			action("Отмена",finish_payment.bind(false),"paper")
		"card": card()
		"settings":
			title = "Настройки"
			action("Звук включён" if p.settings.audio else "Звук выключен",sound,"mint",false,"sound" if p.settings.audio else "mute")
			action("Музыка включена" if p.settings.music else "Музыка выключена",music,"mint",false,"sound" if p.settings.music else "mute")
			for key in ["auto_hint","marks","calm","vibrate","magnet","adaptive","retry_help","record_help"]:
				var on = p.settings.get(key,key in ["auto_hint","vibrate","magnet","retry_help","record_help"])
				row({"record_help":"Помощь для звёзд","retry_help":"Помощь при повторах","adaptive":"Баланс цветов","vibrate":"Вибрация","magnet":"Притяжение цветов","auto_hint":"Автоподсказки","marks":"Сила на цветах","calm":"Меньше эффектов"}[key],"Вкл." if on else "Выкл.",preference.bind(key))
			text_line("Баланс цветов помогает на последних трёх ходах. После 3 и 5 поражений на одном заказе Рыжик может дать +2 или +4 хода и усилить цепочку. Помощь для звёзд работает при повторе заказа с 1–2 звёздами. Настройки действуют со старта.",374,36)
			row("Награды за рекламу","Вкл." if p.settings.get("rewarded",true) else "Выкл.",preference.bind("rewarded"))
			action("Моя статистика",go("statistics"),"paper",false,"medal")
			action("Как играть",go("help"),"paper",false,"hint")
			action("Отчёт о проблеме",go("report"),"paper",false,"mail")
			if OS.is_debug_build():
				if p.get("journal",{}):
					action("Экспорт партии · JSON",export_journal,"mint",false,"share")
				action("Панель разработчика  ·  F10",app.developer,"paper")
			if profile.sandbox:
				action("Вернуться в свой профиль",app.leave_test)
			text_line("Версия "+ProjectSettings.get_setting("application/config/version")+"   ·   "+("Тестовый профиль" if profile.sandbox else ("Сохранено на устройстве" if app.saving_ok else "Ошибка сохранения")),91,35)
		"statistics": statistics()
		"help":
			title = "Как играть"
			text_line("Соедини от трёх соседних цветов одного вида. Веди обратно, чтобы убрать звено. Отпусти за полем для отмены.",248)
			text_line("Сила складывается на последнем цветке. До 10 он растёт. От 10 зацветает и даёт соседям +3. От 37 даёт +6 рядом и +3 через клетку.",301)
			text_line("Для победы выполни цель справа вверху. Нажми на неё, чтобы узнать подробности. У большого бутона закончи цепочку на самом бутоне его цвета или вызови цветение рядом.",255)
			text_line("За силу и длинные линии даются очки. В V6 цена раскрытия растёт от 100 до 310 очков. В V5 — от 100 до 200.",266)
			text_line("Очки нужны для победы в заказах с медалью. В остальных они определяют звёзды.",200)
			action("Понятно",app.dismiss)
		"report": report()
		"developer": developer()
		"reset":
			title = "Сбросить тест?"
			text_line("Основной профиль сохранится. Тестовые монеты, звёзды и партия будут сброшены.",196)
			action("Сбросить тестовый профиль",reset_test)
			action("Отмена",go("developer"),"paper")
		"check":
			title = "Самопроверка"
			text_line(arg,194)
			action("К уровням",go("developer"))

func statistics():
	title = "Моя статистика"
	close_action = go("settings")
	var st = p.stats
	var on = p.settings.get("stats",true)
	row("Хранить на устройстве","Да" if on else "Нет",toggle_stats)
	text_line("История последних 60 попыток и общие счётчики хранятся только в этой игре.",152,36)
	var played = st.wins+st.losses
	heading("Побед  ·  %d из %d" % [st.wins,played])
	text_line("Выходы до конца ходов  ·  %d\nПродолжения  ·  %d     Из них побед  ·  %d\nПоражения в 1–2 ходах от цели  ·  %d" % [st.quit,st.revives,st.saved,st.near],184,37)
	text_line("Тестовые просмотры  ·  %d     Покупки  ·  %d" % [st.ads,st.orders],88,36)
	if arg=="confirm":
		action("Подтвердить очистку",confirm_clear,"berry")
		action("Отмена",go("statistics"),"paper")
		return
	if st.history:
		heading("Последние попытки")
		text_line("Время с начала сеанса. Для незакрытых целей показан остаток в процентах.",132,35)
		for index in range(st.history.size()-1,-1,-1):
			var event = st.history[index]
			var status_text = {"wins":"Победа","losses":"Поражение","quit":"Выход"}[event.type]
			var progress = "%d очк." % event.score if event.type=="wins" else "Осталось %d%%" % event.percent
			var detail = "Ходов %d  ·  Каскад ×%d" % [event.turn,event.depth]
			if event.extra:
				detail += "  ·  +%d хода" % event.extra
			var stamp = "%02d:%02d" % [int(event.sec/60.0),event.sec%60]
			text_line("№%d    %s    %s    %s\n%s" % [event.level,stamp,status_text,progress,detail],136,35)
		action("Очистить историю и счётчики",confirm_clear,"paper")
	action("К настройкам",go("settings"),"mint")

func toggle_stats():
	p.settings.stats = not p.settings.get("stats",true)
	app.save()
	app.dialog("statistics")

func confirm_clear():
	if arg!="confirm":
		app.dialog("statistics","confirm")
		return
	p.stats = profile.SessionStats.empty()
	app.save()
	app.dialog("statistics")

func music():
	p.settings.music = not p.settings.music
	app.audio.soundtrack(p.settings.music,app.view=="play")
	app.save()
	app.dialog("settings")

func preference(key):
	p.settings[key] = not p.settings.get(key,key in ["auto_hint","vibrate","magnet","retry_help","record_help","rewarded"])
	app.save()
	app.refresh()
	app.dialog("settings")

func reveal():
	app.dismiss()
	app.select_tool(4)

func score_reveal():
	app.dismiss()
	app.board.hint(true,true)

func victory():
	var r = p.result
	title = "Год с Рыжиком!" if r.id==100 else ("Новый рекорд!" if r.record and not r.first else "Заказ выполнен!")
	close_action = null
	stars_row(body,r.s,168,y,175,true)
	y += 193
	var score = label(body,str(r.score),40,y,W-80,154,116,Color("ba4b24"),BODY,4)
	score.pivot_offset = score.size/2
	score.create_tween().tween_property(score,"scale",Vector2.ONE,0.42).from(Vector2.ONE*0.58).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	y += 165
	text_line(app.rating_caption(r),76,38)
	if r.get("rays",0):
		text_line("Солнечный букет  ·  %d цветов  ·  +%d" % [r.rays,r.bouquet],82,38)
	elif not r.has("bouquet") and r.moves and app.game.enabled("bees"):
		text_line("Пчёлы  ·  %d     Каскады и цветы  +%d" % [r.moves,r.get("bee_points",r.moves*300)],79,38)
	picture(body,"coin",280,y,80,80)
	label(body,"+"+str(r.coins*(2 if r.doubled else 1)),364,y,218,80,56)
	y += 108
	if r.get("guest",false):
		text_line("В дневнике новая открытка! В награде 25 монет из сундука.",128,39)
	if r.id%4==0 and r.counted:
		text_line("Цветочный дождь  ·  +24 в награде",73,39)
	if r.get("saved",0):
		var bank_icon = picture(body,"bank",614,y,119,119)
		label(body,"В копилку +%d   ·   %d/300" % [r.saved,p.jar],90,y,504,119,40)
		if not p.settings.get("calm",false):
			for i in 7:
				var coin = picture(body,"coin",214+i*11,y-90,54,54)
				coin.modulate.a = 0.0
				var fly = coin.create_tween()
				fly.tween_property(coin,"modulate:a",1.0,0.12).set_delay(0.35)
				fly.tween_property(coin,"position",bank_icon.position+Vector2(35,21),0.52).set_delay(i*0.075)
				fly.tween_callback(coin.queue_free)
		y += 134
	if r.first and r.id in profile.OPEN:
		text_line("В магазине открыт усилитель «%s»" % app.TOOLS[profile.OPEN.find(r.id)],123,42)
	if r.id == 100:
		cat("happy")
		text_line("Четыре сезона вместе. Продолжение ждёт нас за поворотом!",152,43)
		action("Карта",app.map_screen)
	else:
		if r.first and r.id%25==0:
			text_line(["За окном зацвела вишня!","Впереди летние луга!","Закружились первые листья!"][int(r.id/25.0)-1],105)
		action("Далее  ·  "+str(r.id+1),go("level",r.id+1),"gold",false,"paw" if p.coins>=profile.FOOD else "")
	if r.s<3:
		var next = app.game.thresholds(p.last)[r.s] if p.last else app.game.LEVELS[r.id-1].thresholds[r.s]
		if p.last and app.game.balance(p.last).get("rating_model","score")=="efficiency":
			text_line("Для %d зв. нужно %d очк. или запас от %d" % [r.s+1,next,app.game.required_savings(p.last,r.s+1)],98,36)
		else:
			text_line("До следующей звезды  ·  %d очк." % maxi(0,next-p.last.get("rating_limit",r.score)),80,38)
		action("Улучшить результат",go("level",r.id),"plum",false,"star")
	if not r.doubled and r.coins and profile.rewarded_available():
		action("Удвоить монеты  ·  тест рекламы",go("ad","double"),"mint",false,"coin")
	action("К миске" if profile.hungry() and p.coins>=profile.FOOD else "В лавку",app.home,"paper",false,"bowl")

func defeat():
	var g = p.round
	var left = app.game.main_left(g)
	var mode = app.game.spec(g).mode
	var close = app.game.enabled("moves") and g.get("near",false)
	title = "Ещё чуть-чуть!" if close else "Ходы закончились"
	close_action = null
	if not profile.unlimited():
		var heart = picture(body,"heart",104,y+43,145,145)
		if not p.settings.get("calm",false):
			heart.pivot_offset = Vector2(72,72)
			heart.create_tween().tween_property(heart,"scale",Vector2.ONE*0.77,0.55).from(Vector2.ONE*1.1)
		var crack = Line2D.new()
		crack.points = PackedVector2Array([Vector2(72,18),Vector2(58,65),Vector2(88,74),Vector2(71,134)])
		crack.width = 9
		crack.default_color = CREAM
		heart.add_child(crack)
	cat("sad")
	if p.streak:
		text_line("При выходе прервётся серия из %d побед" % p.streak,105,39)
	heading("До цели  ·  "+str(left)+" очк." if mode=="score" else app.mission(g))
	var aid = profile.retry_help(g.id,g.turn>0)
	if aid:
		text_line("При повторе Рыжик усилит цепочку и даст ещё %d хода." % aid,140,39,Color("117462"))
	else:
		text_line(app.tip(g),140,40)
	if not g.extra and app.game.enabled("moves"):
		balance()
		var video_first = profile.rewarded_available() and profile.session.promote_video(p)
		if video_first:
			action("+3 хода  ·  тест рекламы",go("ad","moves"),"mint")
		action("+5 ходов  ·  90 монет",extra.bind(90) if p.coins>=90 else go("payment",6),"mint",false,"coin")
		if p.coins<90:
			text_line("Не хватает %d монет. Кнопка откроет тестовый набор." % (90-p.coins),108,36)
			if p.jar:
				action("Открыть копилку  ·  %d мон." % p.jar,go("bank"),"paper",false,"bank")
		if p.gems >= 9:
			action("+5 ходов за 9 кристаллов",extra,"gold",false,"gem")
		else:
			action("+5 ходов за 9  ·  В магазин",go("market"),"gold",false,"gem")
		if profile.rewarded_available() and not video_first:
			action("+3 хода  ·  тест рекламы",go("ad","moves"),"mint")
		text_line("При продолжении Рыжик поможет с новыми цветами. Можно продолжить один раз.",119,35)
	action("Сыграть заново",app.retry.bind(g.id),"paper",false,"restart")
	action("Закончить попытку",abandon,"paper")
	text_line("Жизни не тратятся" if profile.unlimited() else "Повтор или выход стоит одну жизнь",93,37)
	if profile.sandbox:
		action("Код партии",go("report","lost"),"paper")

func extra(price=9):
	if profile.more(price):
		app.save()
		app.play()

func abandon():
	profile.lose()
	app.save()
	app.boot()

func feed():
	title = "Миска"
	var hungry = profile.hungry()
	cat("hungry" if hungry else "blink")
	heading(p.name)
	balance()
	text_line("Кажется, пора подкрепиться!" if hungry else "Сыт! До обеда  ·  "+app.clock(profile.MEAL+p.fed),90)
	var price = profile.FOOD if hungry else profile.TREAT
	action(("Покормить" if hungry else "Угостить")+"  ·  %d монет" % price,meal.bind(not hungry),"gold",p.coins<price,"meal")
	var next = profile.age()+1
	text_line("Миска насыщает на 8 часов. Порция и лакомство дают по одному шагу роста.",193,40)
	if next<profile.AGES.size():
		var goal = profile.AGES[next]
		panel(body,31,y,800,33,"dcc4a1","dcc4a1",16)
		panel(body,31,y,maxf(28,800.0*p.meals/goal),33,"25be9e","25be9e",16)
		y += 44
		text_line("Рост %d / %d   ·   Осталось %d" % [p.meals,goal,goal-p.meals],86,42)
	else:
		text_line("Кот вырос! Теперь угощения просто радуют его.",130,39)
	if p.coins<price:
		action("Заработать на карте",app.map_screen,"mint")

func meal(special):
	var before = profile.age()
	if profile.feed(special):
		app.save()
		app.home()
		app.kitten.respond(true)
		app.audio.effect(true)
		app.toast("Я подрос!  ·  "+app.hunger() if profile.age()>before else ("Мур-р! Рост +1  ·  "+app.hunger() if before<4 else "Мур-р! Как вкусно!"))
	else:
		app.dialog("feed")

func wardrobe():
	title = "Гардероб"
	balance()
	text_line("Покупка сразу появится на котёнке. Нажми ещё раз, чтобы снять.",148,40)
	for key in profile.WARDROBE:
		var item = profile.WARDROBE[key]
		var owned = key in p.items
		var active = p.worn.get(item[1])==key
		var price = str(item[2])+(" мон." if item[3]=="coins" else " крист.")
		var pack = item[3]=="pack"
		var fn = go("payment",8 if key=="santa" else 9) if pack and not owned else wear.bind(key)
		if pack:
			price = "Тест · %d ₽" % item[2]
		row(item[0]+"\n"+profile.PERKS[key],("Снять" if active else "Надеть") if owned else price,fn,not owned and not pack and p[item[3]]<item[2],{"moon":"spark","honey":"awake"}.get(key,key))
	action("Магазин",go("market"),"mint")

func wear(key):
	if profile.wear(key):
		app.save()
		app.home()
		app.kitten.respond()

func decor():
	title = "Моя лавка"
	text_line("Звёзды  ·  %d      Монеты  ·  %d" % [profile.total(),p.coins],76)
	for i in 3:
		var cat = profile.DECOR[i]
		heading(cat[0])
		var owned = i in p.decor
		text_line("Можно менять бесплатно" if owned else "Нужно звёзд  ·  %d    Монет  ·  %d" % [cat[1],cat[2]],65,39)
		for j in 3:
			var picked = p.decor.get(i) == cat[j+3]
			button(body,"",8+j*287,y,267,154,decorate.bind(i,j),"mint" if picked else "paper",84,cat[j+3],not owned and (profile.total()<cat[1] or p.coins<cat[2]))
		y += 195
	text_line("Звёзды открывают доступ и остаются у тебя.",104,38)

func decorate(i,j):
	if profile.decorate(i,j):
		app.save()
		app.home()

func events():
	title = "События"
	var done = p.day == p.claimed
	var slot = posmod(p.daily-int(done),7)
	for i in 7:
		var active = i==slot
		var cell = panel(body,5+i*122,y,114,142,"ffe099" if active else "f6e5c4","d99235" if active else "ebcc98",27)
		var taken = i<slot or (active and done)
		var key = "check" if taken else "coin"
		picture(cell,key,22,12,70,70,Color("177864") if key in ["check","paw"] else Color.WHITE)
		label(cell,i+1,2,80,110,56,40)
	y += 158
	text_line("Подарок %d из 7\n%s" % [slot+1,str(profile.GIFTS[slot])+" мон."],129)
	action("Сегодня получено" if done else "Забрать подарок",daily,"mint",done,"coin")
	heading("Письмо из лавки")
	text_line("Заказ дня  ·  "+app.game.LEVELS[p.order_id-1].title+"\nНаграда  ·  12 монет",128,42)
	action("Письмо доставлено" if p.order_done else "К заказу "+str(p.order_id),go("level",p.order_id),"gold",p.order_done,"mail")
	heading("Задания на сегодня")
	for i in 4:
		var task = profile.TASKS[i]
		var count = mini(p[task[1]],task[2])
		row("%s\n%d / %d" % [task[0],count,task[2]],"Получено" if i in p.prizes else "+6 монет",claim.bind(i),i in p.prizes or count < task[2])
	heading("Цветочная неделя")
	row("Победы\n%d / 10" % mini(p.season,10),"Получено" if p.weekClaim else "+30 монет",claim.bind(4),p.weekClaim or p.season<10)
	text_line("Побед подряд · %d. За каждую +1 Мур на старте, до +3. Каждая третья даёт 6 монет, если это первая победа на заказе за день." % p.streak,240,37)
	heading("Шкатулки за звёзды")
	for i in range(1,5):
		row("25 монет   ·   %d / %d" % [mini(profile.total(),i*45),i*45],"Получено" if i in p.chests else "Забрать",chest.bind(i),i in p.chests or profile.total()<i*45,"star")

func chest(i):
	if profile.chest(i):
		app.save()
		app.refresh()
		app.dialog("events")
		app.toast("+25 монет")

func daily():
	profile.tick()
	if profile.gift():
		app.save()
		app.home()
		app.toast("Получено  ·  %d монет" % profile.GIFTS[(p.daily-1)%7])

func claim(i):
	profile.tick()
	var ok = profile.weekly() if i == 4 else profile.quest(i)
	if ok:
		app.save()
		app.refresh()
		app.dialog("events")

func market():
	title = "Магазин"
	balance()
	action("Копилка   ·   %d / 300" % p.jar,go("bank"),"paper",false,"bank")
	if profile.session.preference(p)=="shop" and p.gems>=profile.PRICES[0] and profile.available(0):
		action("Усилители  ·  Лапка",go("tool",0),"mint",false,"paw")
	row("120 монет","Тест · 79 ₽",go("payment",6),false,"coin")
	if not p.round and p.name:
		action("Наряды и игрушки",go("wardrobe"),"paper",false,"cap")
	for i in 4:
		var open = profile.available(i)
		row(app.TOOLS[i]+"  ×"+str(p.stock[i]),"%d крист." % profile.PRICES[i] if open else "После "+str(profile.OPEN[i]),go("tool",i),not open,app.TOOL_ICONS[i])
	heading("Демо покупок")
	text_line("Виртуальные товары. Деньги не списываются.",121,38)
	for i in Pay.PACKS.size():
		var pair = Pay.PACKS[i]
		if i == 5:
			text_line("В стартовый набор также входят шарф, 90 монет и 30 минут без потери жизней.",145,37)
		row(("Старт  ·  " if i == 5 else "")+str(pair[0]),"Тест  ·  %d ₽" % pair[1],go("payment",i),i==5 and p.items.has("starter"),"gem")
	action("Жизни",go("lives"),"mint",false,"heart")

func buy_time():
	if profile.buy_time():
		app.save()
		app.refresh()

func purchase_tool(i,pack = false):
	if profile.buy_tool(i,pack):
		app.save()
		app.refresh()
		app.toast(app.TOOLS[i]+("  +3" if pack else "  +1"))

func life_text():
	if profile.unlimited():
		return "Бесконечные жизни  ·  "+app.life()
	return "Жизни  ·  %d / 5\n%s" % [p.lives,"До следующей  ·  "+app.clock(p.refill) if p.refill else "Все жизни на месте"]

func refill():
	if profile.refill():
		app.save()
		app.refresh()

func finish_ad(accepted):
	var ok = ads.finish(profile,accepted)
	app.save()
	if arg=="parcel":
		app.refresh()
		if ok:
			app.toast("Два супербутона на следующем поле!")
	elif arg == "double":
		app.dialog("win")
	elif arg == "moves" and not ok:
		app.dialog("lost")
	else:
		app.refresh()
		if ok:
			app.toast("Награда получена")

func finish_payment(accepted):
	var ok = pay.finish(p,accepted)
	app.save()
	if arg in Pay.SPECIAL:
		if p.round and not p.round.moves:
			app.dialog("lost")
		elif ok:
			app.refresh()
			app.toast("Готово! Покупка тестовая")
		else:
			app.dialog("wardrobe" if arg>=8 else "market")
	elif ok:
		app.refresh()
		app.toast("Тестовая покупка  ·  +%d кристаллов" % Pay.PACKS[arg][0])
	else:
		app.dialog("market")

func sound():
	p.settings.audio = not p.settings.audio
	app.audio.enabled = p.settings.audio
	app.audio.link(1)
	app.save()
	app.dialog("settings")

func report():
	title = "Отчёт о проблеме"
	if str(arg) == "lost":
		close_action = go("lost")
	var g = p.round if p.round else p.last
	var info = {"build":ProjectSettings.get_setting("application/config/version"),"retry_moves":g.get("retry_moves",0),"view":app.view,"qa":profile.sandbox,"level":g.get("id"),"seed":g.get("origin"),"log":g.get("log",[]),"moves":g.get("moves"),"screen":[get_window().size.x,get_window().size.y],"platform":OS.get_name(),"infinite_moves":profile.infinite_moves}
	var output = TextEdit.new()
	output.editable = false
	output.add_theme_color_override("font_readonly_color",INK)
	output.add_theme_stylebox_override("read_only",style("fffdf5","cf9967",25))
	output.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	output.add_theme_font_size_override("font_size",34)
	output.text = JSON.stringify(info,"  ")
	put(body,output,0,y,W,542)
	output.mouse_filter = MOUSE_FILTER_STOP
	y += 577
	action("Скопировать",copy.bind(output))
	text_line("Ничего не отправляется автоматически. Имена в отчёт не включены.",165,39)

func copy(output):
	output.select_all()
	DisplayServer.clipboard_set(output.text)
	app.toast("Скопировано" if DisplayServer.clipboard_get()==output.text else "Выделено для копирования")

func export_journal():
	if not OS.is_debug_build() or not p.get("journal",{}):
		return
	var journal = p.journal
	var name = "Ryzhik-%s-L%d-%d.json"%[journal.mechanics,journal.level,int(Time.get_unix_time_from_system())]
	var path = ("res://builds/" if app.no_save else "user://")+name
	if not profile.Journal.save(journal,path):
		app.toast("Не удалось сохранить журнал")
		return
	if AndroidCards.supported() and AndroidCards.publish(path,true,true):
		app.toast("Журнал в Download/Ryzhik")
		return
	DisplayServer.clipboard_set(JSON.stringify(journal))
	if OS.has_feature("pc") and not app.no_save:
		OS.shell_open(ProjectSettings.globalize_path("user://"))
	app.toast("Журнал сохранён. JSON скопирован")

func toggle_version():
	if OS.is_debug_build() and profile.sandbox:
		app.game.use_v6 = not app.game.use_v6
		restart_test()

func pure_start():
	if OS.is_debug_build() and profile.sandbox:
		app.game.profile_name = "PURE_GAMEPLAY"
		app.game.modifiers.clear()
		profile.infinite_moves = false
		restart_test()

func restart_test():
	var g = p.round if p.round else p.last
	app.test_level(g.get("id",1),g.get("origin",1001))

func developer():
	if not OS.is_debug_build() or not profile.sandbox:
		return
	title = "Разработчик"
	if OS.has_feature("pc"):
		action("Редактор уровней",app.open_editor,"mint")
	row("Заказы 1–3", "V6" if app.game.use_v6 else "V5",toggle_version)
	action("Старт без усилителей",pure_start,"gold")
	if p.get("journal",{}):
		action("Экспорт партии · JSON",export_journal,"paper",false,"share")
	text_line("Тестовый профиль. Переключение перезапускает заказ с тем же seed. Без партии стартует заказ 1.",176,36)
	var season = int(arg) if arg!=null else floori(((p.round.id if p.round else profile.unlocked())-1)/25.0)
	for i in 4:
		button(body,app.CHAPTERS[i],4+i*214,y,203,85,go("developer",i),"mint" if season==i else "paper",39)
	y += 115
	for i in 25:
		var id = season*25+i+1
		button(body,str(id),4+(i%5)*172,y+floori(i/5.0)*112,156,94,app.test_level.bind(id),"mint" if p.round and p.round.id==id else ["paper","plum","berry"][app.game.LEVELS[id-1].difficulty],49)
	y += 580
	action("Вернуться в свой профиль",app.leave_test,"mint")
	var g = p.round if p.round else p.last
	action("Повторить с тем же seed",replay,"paper",not g,"restart")
	action("Новый seed",new_seed,"paper",not g)
	row("PURE_GAMEPLAY","Да" if app.game.profile_name=="PURE_GAMEPLAY" else "Нет",switch_mode)
	row("Волны",["Обычно","Медленно","Шаг","Сразу"][app.playback],speed)
	if app.playback==2:
		text_line("Коснись поля или нажми пробел для следующей волны.",104,34)
	action("Сохранить JSON хода",app.save_move,"paper",not profile.last_report)
	action("Повторить из JSON",app.replay_move,"paper")
	if g:
		text_line("Seed "+str(g.origin),70,35)
	if app.game.profile_name=="FULL":
		heading("Изменение начнёт уровень заново")
		var labels = ["Лапка Рыжика","Усиление","Доп. ходы","Серия","Одежда","Рекорды","После проигрыша","Длина цепочки","Радужные","Дождь","Роза","Инструменты","Пчёлы","Адаптация","Помощь цветом"]
		for k in labels.size():
			var key = app.game.Balance.FEATURES[k]
			row(labels[k],"Да" if app.game.enabled(key) else "Нет",switch_mode.bind(key))
	for i in 2:
		button(body,["Победа","Поражение"][i],6+i*435,y,416,106,force_result.bind(i==0),"gold",44,"",not p.round)
	y += 137
	for field_name in ["infinite_lives","infinite_moves","show_fps"]:
		var enabled = app.show_fps if field_name=="show_fps" else profile.get(field_name)
		var caption = {"infinite_lives":"Бесконечные жизни","infinite_moves":"Бесконечные ходы","show_fps":"Показ FPS"}[field_name]
		row(caption,"Вкл." if enabled else "Выкл.",toggle.bind(field_name))
	balance()
	for i in 2:
		button(body,["+500","+100"][i],6+i*435,y,416,106,funds.bind(i),"gold",47,["coin","gem"][i])
	y += 137
	row("Ролик готов","Да" if profile.ad_ready else "Нет",toggle.bind("ad_ready"))
	action("Все усилители  ×10",unlock,"paper",false,"paw")
	action("Проверить покупку  ·  10",go("payment",0),"paper",false,"gem")
	action("Отчёт о проблеме",go("report"),"paper")
	action("Самопроверка 100 уровней",self_check,"mint")
	action("Сброс тестового профиля",go("reset"),"paper")

func speed():
	app.playback = (app.playback+1)%4
	if is_instance_valid(app.board):
		app.board.playback = app.playback
	app.dialog("developer")

func switch_mode(key=""):
	if not OS.is_debug_build() or not profile.sandbox:
		return
	if key:
		app.game.modifiers[key] = not app.game.enabled(key)
	else:
		app.game.profile_name = "FULL" if app.game.profile_name=="PURE_GAMEPLAY" else "PURE_GAMEPLAY"
		app.game.modifiers.clear()
	if p.round:
		app.test_level(p.round.id,p.round.origin)
	app.dialog("developer")

func new_seed():
	var g = p.round if p.round else p.last
	app.test_level(g.id,(g.origin+0x9e3779b9) & 0xffffffff)

func replay():
	var g = p.round if p.round else p.last
	app.test_level(g.id,g.origin)

func force_result(win):
	if not profile.sandbox or not p.round:
		return
	p.round = p.round.duplicate(true)
	var g = p.round
	if not win:
		g.moves = 0
		app.play()
		return
	var spec = app.game.spec(g)
	match spec.mode:
		"buds","pots","crates","leaves","snow": g.block.clear()
		"ice","weed": g[spec.mode].clear()
		"drop": g.delivered = spec.target.size()
		_: g[spec.mode] = spec.target
	g.score = maxi(g.score,spec.thresholds[0])
	profile.win()
	app.dialog("win")

func toggle(field_name):
	if field_name == "show_fps":
		app.show_fps = not app.show_fps
	else:
		profile.set(field_name,not profile.get(field_name))
	app.refresh()
	app.dialog("developer")

func funds(i):
	if i == 0:
		p.coins += 500
	else:
		p.gems += 100
	app.refresh()
	app.dialog("developer")

func unlock():
	p.stock = [10,10,10,10]
	app.refresh()
	app.toast("Все усилители доступны")

func reset_test():
	profile.test_profile()
	app.show_fps = false
	app.home()
	app.dialog("developer")

func self_check():
	var wins = 0
	var steps = 0
	for id in range(1,101):
		var g = app.game.start(id,1000+id)
		for n in g.moves:
			if not app.game.left(g):
				break
			var r = app.game.turn(g,app.game.hint(g))
			if not r:
				break
			g = r.g
			steps += 1
		if not app.game.left(g):
			wins += 1
	app.dialog("check","По подсказкам пройдено %d из 100 уровней. Сделано ходов · %d." % [wins,steps])

func card():
	title = "Открытка"
	postcard = SubViewport.new()
	postcard.size = Vector2i(900,1200)
	postcard.disable_3d = true
	postcard.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(postcard)
	var canvas = Card.new()
	postcard.add_child(canvas)
	canvas.setup(p)
	var preview = TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.texture = postcard.get_texture()
	put(body,preview,131,0,600,800)
	y = 830
	button(body,"",5,y,109,105,change_card.bind(-1),"paper",47,"back")
	var right = button(body,"",748,y,109,105,change_card.bind(1),"paper",47,"back")
	right.get_child(0).flip_h = true
	status = label(body,Card.MESSAGES[0][0],126,y,612,105,47)
	y += 139
	recipient = field(body,"","Кому? Например, маме",24,5,y,W-10)
	recipient.text_changed.connect(func(_value): change_card(0))
	y += 141
	action("Сохранить PNG",save_card,"mint",false,"save")
	if AndroidCards.supported():
		action("Сохранить и поделиться",save_card.bind(true),"paper",false,"share")
	elif OS.has_feature("pc"):
		action("Открыть папку",open_dir,"paper")

func change_card(delta):
	occasion = posmod(occasion+delta,Card.MESSAGES.size())
	status.text = Card.MESSAGES[occasion][0]
	postcard.get_child(0).update_card(occasion,recipient.text.strip_edges())
	postcard.render_target_update_mode = SubViewport.UPDATE_ONCE

func open_dir():
	OS.shell_open(ProjectSettings.globalize_path("user://"))

func save_card(share = false):
	if saving:
		return
	saving = true
	postcard.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var filename = "Ryzhik-%d.png" % profile.now()
	var path = ("res://builds/" if app.no_save else "user://") + filename
	var image = postcard.get_texture().get_image()
	var ok = image != null and image.save_png(path) == OK
	var message = "Сохранено  ·  "+filename if ok else "Не удалось сохранить открытку"
	if ok and AndroidCards.supported():
		message = "Открытка сохранена в галерее" if AndroidCards.publish(path,share) else "Сохранено только внутри игры"
	saving = false
	app.toast(message)

func level():
	var g = app.game.start(arg,1)
	title = app.game.spec(g).title
	var tier = app.game.spec(g).difficulty
	var aid = profile.retry_help(arg)
	if tier:
		var tint = "844096" if tier==1 else "aa2851"
		var ribbon = panel(body,130,y,602,80,tint,"ffc76c",40)
		label(ribbon,app.game.DIFFICULTY[tier]+" заказ",0,0,602,77,42,CREAM)
		y += 94
	if arg%5==0:
		var letter = profile.Diary.LETTERS[int(arg/5.0)-1]
		heading("Письмо  ·  "+letter[0])
		text_line(letter[1],182,40)
		if not arg in p.album:
			text_line("Открытка и сундук с 25 монетами",78,38,Color("9b5025"))
	if g.bloom_rain:
		text_line("Цветочный дождь  ·  +24 монеты раз в день",92,36,Color("a24c78"))
	heading(app.mission(g))
	stars_row(body,p.stars.get(arg,0),280,y,100)
	y += 114
	var outfit = profile.outfit()
	var plate = panel(body,20,y,W-40,101,"f6e2bf","f6e2bf",33)
	label(plate,"Уровень %d   ·   Ходов %d" % [arg,g.moves+aid],16,0,586,99,44)
	if outfit.moves:
		picture(plate,"scarf" if p.worn.get("neck")=="scarf" else "santa",605,7,85,85)
		label(plate,"+"+str(outfit.moves),687,0,121,99,51,Color("128451"))
	y += 117
	if aid:
		var help = "Включена помощь Рыжика\n+%d хода уже в запасе" % aid
		text_line(help if g.has("generation") else help+" и усилена цепочка",132,38,Color("117462"))
	if not g.has("generation") and profile.record_help(arg):
		text_line("Для рекорда есть готовая цепочка. Частый цвет будет выпадать чуть чаще.",142,36,Color("117462"))
	if arg in p.best:
		text_line("Рекорд  "+str(p.best[arg]),60,37)
	if outfit.charge or outfit.gold or outfit.stars:
		text_line("Наряд   ·   Мур +%d   ·   Золото +%d%%   ·   Бутоны +%d" % [outfit.charge,outfit.gold,outfit.stars],92,33)
	text_line("Выбери усилители для старта" if app.game.enabled("tools") else "Чистая игра без усилителей",70,41)
	var paw = profile.start_charge(true)-profile.start_charge()
	for i in 3:
		var b = button(body,"",6+i*285,y,269,165,toggle_start.bind(i),"paper",45,"",not profile.can_start(i) or not profile.available(i) or not p.stock[i] or (i==0 and not paw))
		picture(b,app.TOOL_ICONS[i],22,13,83,83,INK if i==0 else Color.WHITE)
		label(b,"×"+str(p.stock[i]) if profile.available(i) else "Ур. "+str(profile.OPEN[i]),104,4,150,90,39)
		label(b,"Выкл." if not profile.can_start(i) else ["Мур полон" if not paw else "+%d Мур" % paw,"6 цветков","2 бутона"][i],7,94,255,60,37)
		choices.append(b)
	y += 194
	var series = profile.streak_charge()
	for i in 3:
		picture(body,"paw",234+i*145,y,105,95,Color("ef8d28" if i<series else "d4c2ad"))
	y += 101
	start_base = mini(2,p.surprise)+outfit.stars+(2 if g.bloom_rain else 0)
	start_count = text_line(start_summary(),92,36)
	action("Играть",launch,"gold",false,"paw")
	if profile.available(0):
		action("Магазин усилителей",go("market"),"paper")

func start_summary():
	if not app.game.enabled("tools"):
		return "Выбирай, где вырастить следующий цветок"
	return "Серия +%d Мур   ·   Мур %d/6   ·   Бутонов %d" % [profile.streak_charge(),profile.start_charge(0 in starters),start_base+2*int(2 in starters)]

func toggle_start(i):
	if i in starters:
		starters.erase(i)
	else:
		starters.append(i)
	start_count.text = start_summary()
	choices[i].self_modulate = Color("7debb8") if i in starters else Color.WHITE

func launch():
	app.begin(arg,-1,starters)

func diary():
	title = "Дневник  ·  "+p.name
	p.unread = false
	app.save()
	close_action = app.map_screen
	cat("journal")
	action("Создать открытку",go("card"),"mint",false,"mail")
	var days = p.diary.keys()
	days.reverse()
	for day in days:
		heading(day)
		text_line(p.diary[day],224,40)
	heading("Открытки гостей  ·  %d/20" % p.album.size())
	if not p.album:
		text_line("Ищи на карте заказы с конвертами. Каждый пятый гость оставляет открытку.",179,39)
	for id in p.album:
		var card_info = profile.Diary.LETTERS[int(id/5.0)-1]
		var paper = panel(body,5,y,W-10,286,"fffcef","d7a268",29)
		picture(paper,["winter_map","spring_map","summer_map","fall_map"][floori((id-1)/25.0)],17,17,210,252)
		label(paper,card_info[0]+"   ·   № "+str(id),240,2,592,77,43)
		label(paper,card_info[1],245,73,581,202,35,INK,BODY,0,true)
		y += 309

func parcel():
	title = "Кошачья посылка"
	cat("parcel")
	text_line(p.name+" нашёл свёрток! Внутри два супербутона для следующего поля.",182,42)
	if p.parcel_day==p.day:
		text_line("Посылка уже открыта",103)
	elif p.parcel_time<=profile.now():
		action("Забрать бесплатно",open_parcel.bind("wait"))
	else:
		parcel_time = text_line("Откроется через "+app.parcel_countdown(),80)
		balance()
		action("Открыть за 50 монет",open_parcel.bind("coins"),"gold",p.coins<50,"coin")
		if profile.rewarded_available():
			action("Открыть  ·  тест рекламы",go("ad","parcel"),"mint")
		action("Подождать",app.dismiss,"paper")

func open_parcel(method):
	profile.tick()
	if profile.parcel(method):
		app.save()
		app.map_screen()
		app.toast("Два супербутона на следующем поле!")

func bank():
	title = "Копилка"
	cat("bank")
	heading("%d / 300 монет" % p.jar)
	text_line("Кот откладывает 20–30 дополнительных монет за победу. Каждый номер учитывается раз в день.",181,38)
	action("Забрать  ·  тест 99 ₽",go("payment",7),"gold",not p.jar,"coin")

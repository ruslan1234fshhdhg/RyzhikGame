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
			action("В лавку с сохранением" if p.name else "К окну",app.home if p.name else app.intro,"mint")
			action("Заново" if profile.unlimited() else "Заново  ·  −1 жизнь",app.retry.bind(p.round.id),"paper",false,"restart")
			action("Отчёт о проблеме",go("report"),"paper")
		"level":
			var g = p.round if p.round and p.round.id == arg else app.game.start(arg,1)
			title = app.game.spec(g).title
			cat("wink" if arg in p.stars else "watch")
			heading(app.mission(g))
			text_line(("Мастер %d   ·   Ходов %d" if g.get("master",false) else "Уровень %d   ·   Ходов %d") % [arg,g.moves],75)
			var records = p.master_best if g.get("master",false) else p.best
			if arg in records:
				text_line("Рекорд  "+str(records[arg]),75)
			if g == p.round:
				action("Продолжить"+("  ·  Мастер" if g.get("master",false) else ""),app.play,"gold",false,"paw")
			else:
				action("Играть",app.begin.bind(arg),"gold",false,"paw")
				if arg in p.stars or profile.sandbox:
					var trial = app.game.start(arg,1,true)
					text_line("Сложная клумба  ·  Ходов %d\n%s" % [trial.moves,app.mission(trial)],132,41)
					if arg in p.master_best:
						text_line("Мастер  ·  рекорд "+str(p.master_best[arg])+"  ·  звёзд "+str(p.master_stars[arg]),76,39)
					action("Мастер"+("  ·  +2 кристалла" if not arg in p.medals else ""),app.begin.bind(arg,-1,true),"plum",false,"star")
				else:
					text_line("После победы откроется испытание мастера",132,39)
		"mission":
			title = app.mission(p.round)
			cat("watch")
			for i in 5:
				picture(body,"t",37+161*i,y,136,136).texture = flower("t",i+1)
				label(body,i+1,36+161*i,y+129,136,63,41)
			y += 204
			text_line("Сложи силу цветов. От 10 — взрыв, от 15 — мегацветение.",127,40)
			text_line(app.tip(p.round),189)
			var ts = app.game.spec(p.round).thresholds
			text_line("Пороги звёзд\n%d   /   %d   /   %d" % ts,136,42)
			action("Попробовать",app.dismiss)
			action("Показать цепочку",reveal,"mint",false,"hint")
		"replace":
			title = "Сменить заказ?"
			text_line("Прежняя попытка завершится." + ("" if profile.unlimited() else " Ты потеряешь жизнь."),160)
			action("Сменить заказ",app.retry.bind(arg[0],arg[1]))
			action("Продолжить прежний",app.play,"mint")
		"win": victory()
		"lost": defeat()
		"tool":
			title = app.TOOLS[arg]
			text_line(app.INFO[arg],157)
			if profile.available(arg):
				balance()
				action("Купить за %d монет" % profile.PRICES[arg],purchase_tool.bind(arg),"gold",p.coins<profile.PRICES[arg],"coin")
				action("Три за %d крист." % profile.PACK_PRICES[arg],purchase_tool.bind(arg,true),"plum",p.gems<profile.PACK_PRICES[arg],"gem")
				action("Получить  ·  тест рекламы",go("ad","tool"+str(arg)),"mint",not profile.sandbox and p.ad_tools>=3)
				text_line("Усилителей за рекламу сегодня  ·  %d / 3" % p.ad_tools if not profile.sandbox else "В тестовом профиле нет лимита просмотров.",107,37)
				action("Магазин",go("market"),"paper")
			else:
				text_line("Откроется после уровня %d" % ((arg+1)*4),107)
		"feed": feed()
		"decor": decor()
		"events": events()
		"market": market()
		"lives":
			title = "Жизни"
			portrait("shop")
			timer_label = text_line(life_text(),140)
			action("Заполнить за 12 кристаллов",refill,"gold",p.lives>=5 or p.gems<12,"gem")
			action("+1 жизнь  ·  тест рекламы",go("ad","life"),"mint",p.lives>=5,"heart")
			action("В лавку" if p.name else "К окну",app.home if p.name else app.intro,"paper")
		"friends":
			title = "Вызов другу"
			text_line("Сравните очки на одинаковом поле. Каждый играет со своими усилителями и жизнями.",178,42)
			var code = profile.challenge_code()
			if code:
				heading("Твой код")
				var mine = field(body,code,"",36,6,y,846)
				mine.editable = false
				mine.add_theme_stylebox_override("read_only",style("fffdf5","cf9967",30))
				mine.add_theme_color_override("font_uneditable_color",INK)
				y += 132
				action("Скопировать код",copy.bind(mine),"mint",false,"mail")
			heading("Код друга")
			recipient = field(body,"","Вставь код",36,6,y,846)
			y += 136
			action("Принять вызов",accept_challenge,"gold",p.round!=null)
			text_line("Сначала заверши текущий заказ." if p.round else "Подойдут только открытые у тебя заказы.",125,39)
		"ad":
			title = "Тест рекламы"
			ads.request(arg)
			close_action = null
			var reward = {"moves":"+3 хода","life":"+1 жизнь","double":"Удвоение монет"}.get(arg,"Усилитель")
			heading(reward)
			text_line("Реального ролика нет. Можно проверить выдачу награды или отменить просмотр.",193)
			action("Завершить просмотр",finish_ad.bind(true))
			action("Отмена",finish_ad.bind(false),"paper")
		"payment":
			title = "Тестовая покупка"
			close_action = finish_payment.bind(false)
			pay.request(p,arg)
			text_line("Будет добавлено %d кристаллов. Списания денег нет." % Pay.PACKS[arg][0],172)
			action("Подтвердить тест",finish_payment.bind(true),"gold",false,"gem")
			action("Отмена",finish_payment.bind(false),"paper")
		"card": card()
		"settings":
			title = "Настройки"
			action("Звук включён" if p.settings.audio else "Звук выключен",sound,"mint",false,"sound" if p.settings.audio else "mute")
			for key in ["auto_hint","marks","calm"]:
				var on = p.settings.get(key,key=="auto_hint")
				row({"auto_hint":"Автоподсказки","marks":"Сила на цветах","calm":"Меньше эффектов"}[key],"Вкл." if on else "Выкл.",preference.bind(key))
			action("Как играть",go("help"),"paper",false,"hint")
			action("Отчёт о проблеме",go("report"),"paper",false,"mail")
			if OS.is_debug_build():
				action("Панель разработчика  ·  F10",app.developer,"paper")
			if profile.sandbox:
				action("Вернуться в свой профиль",app.leave_test)
			text_line("Версия 0.4.0   ·   "+("Тестовый профиль" if profile.sandbox else ("Сохранено на устройстве" if app.saving_ok else "Ошибка сохранения")),91,35)
		"help":
			title = "Как играть"
			text_line("Соедини от трёх соседних цветов одного вида. Веди обратно, чтобы убрать звено. Отпусти за полем для отмены.",248)
			text_line("Сила зависит от размера цветов. Сила 10 вызывает взрыв в конце цепочки, 15 даёт мегацветение. После пятой стадии цветок раскроется сам.",301)
			text_line("Для победы выполни цель справа вверху. Нажми на неё, чтобы узнать подробности. За каждый оставшийся ход получишь 500 очков.",255)
			text_line("После уровня 4 сытый котёнок с дружбой от 5 сердец даёт бесплатную лапку раз за попытку.",200)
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

func accept_challenge():
	if profile.challenge(recipient.text):
		app.save()
		app.play()
	elif not p.lives and not profile.unlimited():
		app.dialog("lives")
	else:
		app.toast("Проверь код и доступность заказа")

func preference(key):
	p.settings[key] = not p.settings.get(key,key=="auto_hint")
	app.save()
	app.refresh()
	app.dialog("settings")

func reveal():
	app.dismiss()
	app.select_tool(4)

func victory():
	var r = p.result
	title = "Мастер цветения!" if r.master else ("Весна пришла!" if r.id == 20 else "Заказ выполнен!")
	close_action = null
	stars_row(body,r.s,168,y,175,true)
	y += 193
	heading("%d очков" % r.score)
	if r.rival:
		text_line(("Ничья!" if r.score==r.rival else ("Ты впереди!" if r.score>r.rival else "Друг впереди!"))+"  ·  "+str(r.rival),88)
	text_line("За оставшиеся ходы  +%d" % (r.moves*500),70,41)
	picture(body,"coin",172,y,80,80)
	label(body,"+"+str(r.coins*(2 if r.doubled else 1)),260,y,160,80,56)
	picture(body,"heart",505,y,80,80)
	label(body,"+1" if r.counted else "+0",600,y,90,80,56)
	y += 108
	if r.first and not r.master and r.id%4 == 0 and r.id <= 16:
		text_line("Открыт усилитель «%s» ×3" % app.TOOLS[(r.id>>2)-1],90)
	if r.gems:
		text_line("Бонус  ·  +%d крист." % r.gems,78)
	if not r.counted:
		text_line("Сегодня за этот заказ уже выдана награда. Улучшай звёзды или выбери другой.",147,37)
	if r.master:
		cat("happy")
		text_line("Медали мастера  ·  %d / 20" % p.medals.size(),82)
		action("Карта",app.map_screen)
	elif r.id == 20:
		portrait()
		text_line("За стеклом распустились первые цветы. А "+p.name+" теперь встречает тебя изнутри.",204)
		action("Карта",app.map_screen)
	else:
		if r.first and r.id in [5,10,15]:
			text_line(["Загорелись фонари на Цветочной улочке!","Слышишь капель? Снег уже тает.","Первый бутон распустился в саду!"][int(r.id/5.0)-1],130,40)
		action("Далее  ·  "+str(r.id+1),app.begin.bind(r.id+1))
		if r.id not in p.medals:
			action("Мастер  ·  +2 кристалла",app.begin.bind(r.id,-1,true),"plum",false,"star")
	if not r.doubled and r.coins:
		action("Удвоить монеты  ·  тест рекламы",go("ad","double"),"mint",false,"coin")
	action("В лавку",app.home,"paper")
	action("Вызов другу",go("friends"),"paper",false,"mail")

func defeat():
	var g = p.round
	var left = app.game.left(g)
	var mode = app.game.spec(g).mode
	var close = left <= (2500 if mode=="score" else 2) and g.turn
	title = "Ещё чуть-чуть!" if close else "Ходы закончились"
	close_action = null
	cat("sad")
	heading("До цели  ·  "+str(left)+" очк." if mode=="score" else app.mission(g))
	text_line(app.tip(g),140,40)
	if not g.extra:
		text_line("Кристаллов  ·  "+str(p.gems),75)
		if p.gems >= 9:
			action("+5 ходов за 9 кристаллов",extra,"gold",false,"gem")
		else:
			action("Пополнить кристаллы",go("market"),"gold",false,"gem")
		action("+3 хода  ·  тест рекламы",go("ad","moves"),"mint")
	action("Сыграть заново",app.retry.bind(g.id),"paper",false,"restart")
	action("Закончить попытку",abandon,"paper")
	text_line("Жизни не тратятся" if profile.unlimited() else "Повтор или выход стоит одну жизнь",93,37)
	if profile.sandbox:
		action("Код партии",go("report","lost"),"paper")

func extra():
	if profile.more(9):
		app.save()
		app.play()

func abandon():
	profile.lose()
	app.save()
	app.boot()

func feed():
	title = "Миска"
	portrait("shop")
	heading(p.name+"   ·   Дружба "+str(p.bond))
	var free = profile.now()-p.fed >= profile.MEAL
	var treat = profile.now()-p.treat >= profile.TREAT
	text_line("Пора подкрепиться!" if free else "Мур-р, как вкусно!",90)
	action("Покормить бесплатно" if free else "Корм через %d мин" % ceili((profile.MEAL+p.fed-profile.now())/60000.0),meal.bind(false),"mint",not free,"bowl")
	action("Лакомство  ·  8 монет" if treat else "Лакомство позже",meal.bind(true),"gold",not treat or p.coins<8,"coin")
	text_line("За корм +1 к дружбе, за лакомство +2. От 5 сердец сытый котёнок помогает лапкой раз за уровень после открытия усилителя.",234,40)

func meal(special):
	if profile.feed(special):
		app.save()
		app.home()
		app.audio.effect(true)
		app.toast("Мур-р! Дружба +"+str(2 if special else 1))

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
		var key = "check" if taken else ["coin","paw","gem","heart","can","gem","gift"][i]
		picture(cell,key,22,12,70,70,Color("177864") if key in ["check","paw"] else Color.WHITE)
		label(cell,i+1,2,80,110,56,40)
	y += 158
	text_line("Подарок %d из 7\n%s" % [slot+1,profile.GIFTS[slot]],129)
	action("Сегодня получено" if done else "Забрать подарок",daily,"mint",done,"heart")
	heading("Письмо из лавки")
	text_line("Заказ дня  ·  "+app.game.LEVELS[p.order_id-1].title+"\nНаграда  ·  2 кристалла",128,42)
	action("Письмо доставлено" if p.order_done else "К заказу "+str(p.order_id),go("level",p.order_id),"gold",p.order_done,"mail")
	action("Вызов другу",go("friends"),"paper",false,"mail")
	heading("Задания на сегодня")
	for i in 4:
		var task = profile.TASKS[i]
		var count = mini(p[task[1]],task[2])
		row("%s\n%d / %d" % [task[0],count,task[2]],"Получено" if i in p.prizes else "+25 монет",claim.bind(i),i in p.prizes or count < task[2])
	heading("Цветочная неделя")
	row("Победы\n%d / 10" % mini(p.season,10),"Получено" if p.weekClaim else "+15 крист.",claim.bind(4),p.weekClaim or p.season<10)
	text_line("Серия  ·  %d   /   +3 кристалла за каждые 3 победы. Каждый заказ и его вариант мастера идут в зачёт раз в день." % p.streak,192,38)
	heading("Шкатулки за звёзды")
	text_line("За каждую получишь 50 монет и два усилителя. Звёзды останутся у тебя.",136,38)
	for i in range(1,5):
		row("%s ×2   ·   %d / %d" % [app.TOOLS[i-1],mini(profile.total(),i*12),i*12],"Получено" if i in p.chests else "Забрать",chest.bind(i),i in p.chests or profile.total()<i*12,app.TOOL_ICONS[i-1])
	heading("Медали мастера")
	text_line("Пройди сложные варианты на карте. Каждая первая победа даёт медаль и 2 кристалла.",155,38)
	for i in 20:
		var won = i+1 in p.medals
		button(body,str(i+1),8+i%5*170,y+floori(i/5.0)*122,153,100,go("level",i+1),"plum" if won else "paper",44,"star" if won else "",not (profile.sandbox or i+1 in p.stars))
	y += 508

func chest(i):
	if profile.chest(i):
		app.save()
		app.refresh()
		app.dialog("events")
		app.toast("+50 монет  ·  "+app.TOOLS[i-1]+" ×2")

func daily():
	profile.tick()
	if profile.gift():
		app.save()
		app.home()
		app.toast("Получено  ·  "+profile.GIFTS[(p.daily-1)%7])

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
	row("Кошачий шарф","Куплен" if p.items.has("scarf") else "15 крист.",scarf,p.items.has("scarf") or p.gems < 15,"scarf")
	for i in 4:
		var open = profile.available(i)
		row(app.TOOLS[i]+"  ×"+str(p.stock[i]),"%d мон." % profile.PRICES[i] if open else "Ур. "+str((i+1)*4),go("tool",i),not open,app.TOOL_ICONS[i])
	heading("Демо покупок")
	text_line("Виртуальные товары. Деньги не списываются.",121,38)
	for i in Pay.PACKS.size():
		var pair = Pay.PACKS[i]
		if i == 5:
			text_line("В стартовый набор также входят шарф, три лапки и 30 минут без потери жизней.",145,37)
		row(("Старт  ·  " if i == 5 else "")+str(pair[0]),"Тест  ·  %d ₽" % pair[1],go("payment",i),i==5 and p.items.has("starter"),"gem")
	action("Жизни",go("lives"),"mint",false,"heart")

func scarf():
	if p.gems >= 15 and not p.items.has("scarf"):
		p.gems -= 15
		p.items.scarf = true
		app.save()
		app.home()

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
	if arg == "double":
		app.dialog("win")
	elif arg == "moves" and not ok:
		app.dialog("lost")
	elif arg == "life" and not ok:
		app.dialog("lives")
	else:
		app.refresh()
		if ok:
			app.toast("Награда получена")

func finish_payment(accepted):
	var ok = pay.finish(p,accepted)
	app.save()
	if ok:
		app.refresh()
		app.toast("Тестовая покупка  ·  +%d кристаллов" % Pay.PACKS[arg][0])
	else:
		app.dialog("market")

func sound():
	p.settings.audio = not p.settings.audio
	app.audio.enabled = p.settings.audio
	app.audio.play([523,659])
	app.save()
	app.dialog("settings")

func report():
	title = "Отчёт о проблеме"
	if str(arg) == "lost":
		close_action = go("lost")
	var g = p.round if p.round else p.last
	var info = {"build":"0.4.0","view":app.view,"qa":profile.sandbox,"level":g.get("id"),"master":g.get("master",false),"seed":g.get("origin"),"log":g.get("log",[]),"moves":g.get("moves"),"screen":[get_window().size.x,get_window().size.y],"platform":OS.get_name(),"infinite_moves":profile.infinite_moves}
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

func developer():
	if not OS.is_debug_build() or not profile.sandbox:
		return
	title = "Разработчик"
	text_line("Отдельный тестовый профиль. При выходе изменения теста исчезнут.",117,39)
	for i in 20:
		button(body,str(i+1),4+(i%5)*172,y+floori(i/5.0)*112,156,94,app.test_level.bind(i+1),"mint" if p.round and p.round.id==i+1 else "paper",49)
	y += 467
	action("Мастер  ·  текущий заказ",master_test,"plum",not p.round,"star")
	action("Вернуться в свой профиль",app.leave_test,"mint")
	var g = p.round if p.round else p.last
	action("Повторить с тем же seed",replay,"paper",not g,"restart")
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
	action("Все усилители  ×10",unlock,"paper",false,"paw")
	action("Проверить рекламу  ·  Лапка",go("ad","tool0"),"paper")
	action("Проверить покупку  ·  10",go("payment",0),"paper",false,"gem")
	action("Отчёт о проблеме",go("report"),"paper")
	action("Самопроверка 20 уровней",self_check,"mint")
	action("Сброс тестового профиля",go("reset"),"paper")

func master_test():
	if p.round and profile.sandbox:
		app.test_level(p.round.id,p.round.origin,true)

func replay():
	var g = p.round if p.round else p.last
	app.test_level(g.id,g.origin,g.get("master",false))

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
		"buds": g.block.clear()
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
	for id in range(1,21):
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
	app.dialog("check","По подсказкам пройдено %d из 20 уровней. Сделано ходов · %d." % [wins,steps])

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

import 'cycle.dart';
import 'snapshot.dart';

class SupportIdea {
  const SupportIdea(
    this.id,
    this.title,
    this.body, {
    this.phases = const {},
    this.window = false,
  });
  final String id, title, body;
  final Set<String> phases;
  final bool window;
  bool get partner => id.startsWith('partner-');
}

const _quiet = {'menstrual', 'luteal'};
const _active = {'follicular', 'ovulation'};
const supportCatalog = [
  SupportIdea(
    'owner-slow-morning',
    'Начать без спешки',
    'Выберите одно дело, которое можно перенести с утра на вечер. Освободившееся время оставьте себе.',
    phases: _quiet,
  ),
  SupportIdea(
    'owner-travel-kit',
    'Маленький запас',
    'Перед выходом проверьте, есть ли в сумке запасное бельё и привычные средства гигиены.',
    window: true,
  ),
  SupportIdea(
    'owner-day-limit',
    'Одна граница',
    'Если сегодня тяжело быть на связи, скажите, когда сможете ответить. Объяснять причину не обязательно.',
    phases: _quiet,
  ),
  SupportIdea(
    'owner-company-choice',
    'Вместе или одной',
    'Подумайте, чего хочется сейчас: побыть одной, посидеть рядом или поговорить. Это можно прямо сказать партнёру.',
  ),
  SupportIdea(
    'owner-simplify-food',
    'Простой ужин',
    'Выберите знакомое блюдо из того, что уже есть дома. Если хочется разделить хлопоты, попросите помочь с покупками.',
    phases: _quiet,
  ),
  SupportIdea(
    'owner-move-optional',
    'Смена обстановки',
    'Если хочется выйти из дома, выберите короткий маршрут с местом, где можно присесть.',
    phases: _active,
  ),
  SupportIdea(
    'owner-distance-ritual',
    'На расстоянии',
    'Предложите выбрать одну песню на сегодня и послушать её в удобное каждому время.',
  ),
  SupportIdea(
    'owner-after-work',
    'Переход от дел к отдыху',
    'Перед домашними делами дайте себе несколько минут переодеться, умыться или просто посидеть в тишине.',
  ),
  SupportIdea(
    'owner-one-note',
    'Наблюдение без оценки',
    'Отметьте в дневнике что-то, что помогло сегодня. В следующий раз это можно будет найти по своей метке.',
  ),
  SupportIdea(
    'owner-soft-linen',
    'Комфорт в мелочах',
    'Если одежда сегодня мешает, попробуйте более свободный вариант. Выбирайте то, в чём удобно именно вам.',
    phases: {'menstrual'},
  ),
  SupportIdea(
    'owner-room-to-change',
    'Планы с запасом',
    'Перед насыщенным днём оставьте промежуток между встречами. Можно использовать его для отдыха или дороги.',
    window: true,
  ),
  SupportIdea(
    'owner-safe-close',
    'Близость в своём темпе',
    'Назовите один приятный сейчас жест: держаться за руки, обняться или просто посидеть рядом. Выбор можно изменить.',
  ),
  SupportIdea(
    'owner-notice-sleep',
    'Утро после короткой ночи',
    'Если хочется понять свой режим, запишите длительность сна. Один день не определяет закономерность.',
  ),
  SupportIdea(
    'owner-small-project',
    'Время для своего',
    'Выберите небольшую часть занятия, которое давно хотели попробовать. Не нужно заканчивать всё сегодня.',
    phases: _active,
  ),
  SupportIdea(
    'partner-distance-call',
    'Разговор без расписания',
    'Если вы далеко, предложите короткий звонок и вариант без звонка. Неожиданная тишина не требует объяснений.',
  ),
  SupportIdea(
    'partner-delivery',
    'Помощь на расстоянии',
    'Сначала спросите, нужна ли доставка. Если да, уточните удобное время и что именно заказать.',
  ),
  SupportIdea(
    'partner-no-repeat',
    'Запомнить предпочтение',
    'Уточните, что в прошлый раз действительно помогло. Сегодня ответ может быть другим.',
  ),
  SupportIdea(
    'partner-spare-kit',
    'Перед поездкой',
    'Предложите проверить список вещей или взять на себя билеты. Личные вещи оставьте на её усмотрение.',
    window: true,
  ),
  SupportIdea(
    'partner-change-plan',
    'Два варианта встречи',
    'Предложите встречу рядом с домом и возможность перенести её без объяснений.',
    phases: _quiet,
  ),
  SupportIdea(
    'partner-listen-first',
    'Дать договорить',
    'Когда хочется сразу предложить решение, сначала перескажите услышанное и спросите, правильно ли поняли.',
  ),
  SupportIdea(
    'partner-quiet-hour',
    'Час без хлопот',
    'Можно взять на себя посуду, звонки или другие мелкие дела. Начните с одного конкретного предложения.',
    phases: _quiet,
  ),
  SupportIdea(
    'partner-warm-drink',
    'Привычная мелочь',
    'Если собираетесь на кухню, спросите, принести ли воды или что-нибудь ещё.',
    phases: {'menstrual'},
  ),
  SupportIdea(
    'partner-gentle-contact',
    'Спросить об объятиях',
    '«Хочешь, обниму, или лучше просто посижу рядом?» Не нужно угадывать ответ по календарю.',
  ),
  SupportIdea(
    'partner-shared-project',
    'Небольшое общее дело',
    'Предложите выбрать фотографии для альбома или придумать маршрут прогулки. Остановиться можно в любой момент.',
    phases: _active,
  ),
  SupportIdea(
    'partner-voice',
    'Голос вместо переписки',
    'Если обоим удобно, оставьте короткое голосовое с добрым пожеланием. Не просите немедленного ответа.',
  ),
  SupportIdea(
    'partner-topic',
    'Подходящее время',
    'Спросите, когда удобно вернуться к сложной теме. Не объясняйте разногласия фазой цикла.',
  ),
  SupportIdea(
    'partner-comedy',
    'Лёгкий вечер',
    'Предложите выбрать знакомый фильм или по одной короткой истории. Если хочется тишины, оставьте кино на другой раз.',
    phases: _quiet,
  ),
  SupportIdea(
    'partner-gratitude',
    'Сказать спасибо',
    'Вспомните одну небольшую вещь, за которую вы сегодня благодарны. Назовите её без просьбы об ответном комплименте.',
  ),
  SupportIdea(
    'owner-everyday-comfort',
    'Всё под рукой',
    'Положите в сумку то, что обычно выручает в эти дни. Тогда не придётся искать это в дороге.',
    phases: {'menstrual'},
  ),
  SupportIdea(
    'owner-flexible-plans',
    'Запасной вариант',
    'Если встреча попадает в окно прогноза, заранее выберите и более спокойный вариант. Менять планы не обязательно.',
    window: true,
  ),
  SupportIdea(
    'owner-self-checkin',
    'Минута для себя',
    'Закончите фразу «Сейчас мне хочется…». Если нужна помощь, выберите одну просьбу во вкладке «Пара».',
  ),
  SupportIdea(
    'owner-low-decision-day',
    'Меньше решений',
    'Можно снова приготовить знакомое блюдо или надеть любимую одежду. Не каждый день требует новых решений.',
    phases: _quiet,
  ),
  SupportIdea(
    'owner-quiet-playlist',
    'Тихая пауза',
    'Выберите одну композицию или несколько минут тишины. Остальные дела могут подождать до конца паузы.',
    phases: _quiet,
  ),
  SupportIdea(
    'owner-warmth-ritual',
    'Уютное место',
    'Если хочется уюта, найдите удобное место, возьмите плед и любимую кружку.',
    phases: {'menstrual'},
  ),
  SupportIdea(
    'owner-fresh-start-energy',
    'Первый шаг',
    'Если есть интерес к отложенному делу, попробуйте только первый шаг. Продолжать сегодня необязательно.',
    phases: {'follicular'},
  ),
  SupportIdea(
    'owner-light-movement',
    'Прогулка без цели',
    'Если хочется подвигаться, пройдитесь вокруг дома. Длину прогулки можно выбрать по ходу.',
    phases: _active,
  ),
  SupportIdea(
    'owner-social-spark',
    'Время для общения',
    'Если хочется компании, предложите короткий разговор или прогулку без сложной подготовки.',
    phases: {'ovulation'},
  ),
  SupportIdea(
    'owner-evening-wind-down',
    'Плавное завершение дня',
    'Выберите время, после которого сегодня не будете начинать новых дел.',
    phases: {'luteal'},
  ),
  SupportIdea(
    'owner-small-joy',
    'Небольшая радость',
    'Оставьте в сегодняшних планах место для чего-то приятного, даже если это всего несколько страниц книги.',
  ),
  SupportIdea(
    'owner-kind-boundaries',
    'Можно ответить позже',
    'Если пока не готовы согласиться, попробуйте: «Я подумаю и отвечу, когда пойму, сколько у меня сил».',
  ),
  SupportIdea(
    'partner-ask-directly',
    'Уточнить вместо догадки',
    'Спросите: «Помочь с делом, послушать или дать тебе время?» Любой ответ подходит.',
  ),
  SupportIdea(
    'partner-everyday-chores',
    'Одно дело целиком',
    'Предложите взять на себя ужин или уборку вместе с подготовкой, чтобы не пришлось распределять задачи.',
    phases: {'menstrual'},
  ),
  SupportIdea(
    'partner-flexible-plans',
    'Оставить выбор',
    'Для ближайших планов предложите два варианта: выйти куда-нибудь или остаться дома. Прогноз не решает за вас.',
    window: true,
  ),
  SupportIdea(
    'partner-warm-gesture',
    'Простой жест',
    'Предложите чай или плед. Иногда достаточно поставить кружку рядом и не ждать разговора.',
    phases: {'menstrual'},
  ),
  SupportIdea(
    'partner-reduce-noise',
    'Освободить вечер',
    'Спросите, какие звонки или покупки можно взять на себя сегодня.',
    phases: _quiet,
  ),
  SupportIdea(
    'partner-no-fixing',
    'Послушать без советов',
    'Спросите: «Тебе хочется просто рассказать или вместе поискать решение?»',
    phases: _quiet,
  ),
  SupportIdea(
    'partner-shared-walk',
    'Прогулка вдвоём',
    'Предложите недолгую прогулку, которую можно закончить в любой момент.',
    phases: _active,
  ),
  SupportIdea(
    'partner-appreciate-energy',
    'Назвать конкретную мелочь',
    'Расскажите, какой момент сегодняшнего дня вместе вам особенно понравился.',
    phases: _active,
  ),
  SupportIdea(
    'partner-buffer-stress',
    'Разговор без спешки',
    'Перед важным разговором спросите, удобно ли обсудить его сейчас или выбрать другое время.',
    phases: {'luteal'},
  ),
  SupportIdea(
    'partner-check-in-format',
    'Если вы далеко',
    'Можно спросить: «Тебе удобнее созвониться, обменяться сообщениями или отдохнуть без телефона?»',
  ),
  SupportIdea(
    'partner-surprise-care',
    'Без ожидания ответа',
    'Отправьте короткое тёплое сообщение. Добавьте, что отвечать сразу не нужно.',
  ),
];

Set<String> knownHidden(Object? input) {
  if (input is! List) return {};
  final known = supportCatalog.map((e) => e.id).toSet();
  return input.whereType<String>().where(known.contains).toSet();
}

List<String> cleanNotes(Object? input) {
  if (input is! List) return [];
  final items = <String, String>{};
  for (final raw in input.whereType<String>()) {
    final value = raw.trim();
    if (value.isNotEmpty) items.putIfAbsent(value.toLowerCase(), () => value);
  }
  return items.values.toList();
}

List<SupportIdea> ideasForDay(
  DateTime today, {
  required bool partner,
  required Set<String> hidden,
  String? phase,
  bool window = false,
  Snapshot? shared,
}) {
  if (partner) {
    final fresh = shared?.isForDay(today) ?? false;
    phase = fresh ? shared?.phase : null;
    window =
        fresh &&
        shared?.end != null &&
        !date(shared!.end!).isBefore(civil(today));
  }
  final pool = supportCatalog
      .where(
        (card) =>
            card.partner == partner &&
            !hidden.contains(card.id) &&
            (!card.window || window) &&
            (card.phases.isEmpty || card.phases.contains(phase)),
      )
      .toList();
  if (pool.isEmpty) return pool;
  final start =
      civil(today).difference(DateTime.utc(2000)).inDays % pool.length;
  return [...pool.skip(start), ...pool.take(start)];
}

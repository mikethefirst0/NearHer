import 'package:flutter/services.dart'
    show MethodChannel, PlatformException, MissingPluginException;
import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'style.dart';

const intimateReading = [
  (
    'CDC · английский',
    'Когда нужна постконтактная профилактика ВИЧ',
    'https://www.cdc.gov/hivnexus/hcp/pep/index.html',
  ),
  (
    'CDC · английский',
    'Оральный секс и профилактика ИППП',
    'https://www.cdc.gov/sti/about/about-sti-risk-and-oral-sex.html',
  ),
  (
    'CDC · английский',
    'Как пользоваться латексной салфеткой',
    'https://www.cdc.gov/condom-use/resources/dental-dam.html',
  ),
  (
    'Better Health Channel · английский',
    'Оральный секс и контакт с кровью',
    'https://www.betterhealth.vic.gov.au/health/HealthyLiving/Oral-sex',
  ),
  (
    'NHS · английский',
    'Презервативы и смазка',
    'https://www.nhs.uk/contraception/methods-of-contraception/condoms/',
  ),
  (
    'NHS · английский',
    'Цикл и вероятность беременности',
    'https://www.nhs.uk/conditions/periods/fertility-in-the-menstrual-cycle/',
  ),
  (
    'Sex Therapy London, NHS · английский',
    'Боль при близости',
    'https://www.sextherapylondon.nhs.uk/sexual-difficulties/our-self-help-booklets/vulval-pain-during-sex/print',
  ),
];
const readingList = [
  (
    'ВОЗ · русский',
    'Менструальное здоровье',
    'https://www.who.int/ru/news-room/fact-sheets/detail/menstrual-health',
  ),
  (
    'NHS · английский',
    'Месячные и средства гигиены',
    'https://www.nhs.uk/conditions/periods/',
  ),
  (
    'NHS · английский',
    'ПМС и дневник симптомов',
    'https://www.nhs.uk/conditions/pre-menstrual-syndrome/',
  ),
  (
    'ЮНФПА · английский',
    'Вопросы и мифы о месячных',
    'https://www.unfpa.org/menstruationfaq',
  ),
  (
    'ЮНЕСКО · английский',
    'Половое созревание и гигиена',
    'https://unesdoc.unesco.org/ark:/48223/pf0000226792',
  ),
  (
    'WASH United · английский',
    'День менструальной гигиены',
    'https://menstrualhygieneday.org/',
  ),
  (
    'ВОЗ · английский',
    'Здоровье и право на приватность',
    'https://www.who.int/news/item/22-06-2022-who-statement-on-menstrual-health-and-rights',
  ),
  ...intimateReading,
];

const topics = [
  (
    Icons.forum_outlined,
    'Как начать разговор',
    'Выберите спокойное время. Сначала спросите, удобно ли сейчас говорить. Оставьте возможность вернуться к теме позже.',
    'Хочу рассказать, что мне помогает во время месячных. Сейчас удобно?',
    'Хочешь рассказать, как тебя лучше поддержать? Можно и в другой раз.',
  ),
  (
    Icons.shopping_bag_outlined,
    'Покупки и комфорт',
    'Если нужна помощь с покупками, уточните вид средства и размер упаковки. Договоритесь, что делать, если нужного товара нет.',
    'Я покажу упаковку. Если такой не будет, напиши мне перед покупкой.',
    'Что взять в магазине? Если хочешь, покажи упаковку, чтобы я не ошибся.',
  ),
  (
    Icons.volunteer_activism_outlined,
    'Самочувствие и границы',
    'Сформулируйте одну конкретную просьбу. Если ответ изменился, можно договориться заново. Не настаивайте на объяснениях.',
    'Мне нужен тихий вечер. Можешь сегодня заняться ужином?',
    'Тебе хочется побыть в одиночестве или посидеть вместе?',
  ),
  (
    Icons.chat_bubble_outline,
    'Как не спорить о ПМС',
    'Не объясняйте чувства другого человека фазой цикла. Спросите о самой ситуации и перескажите услышанное своими словами.',
    'Давай обсудим то, что меня задело, без предположений о цикле.',
    'Я не хочу додумывать за тебя. Что для тебя сейчас самое важное?',
  ),
];

class ConversationGuide extends StatelessWidget {
  const ConversationGuide({super.key, required this.partner});
  final bool partner;
  @override
  Widget build(BuildContext context) => Panel([
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.forum_outlined),
      title: const Text('Как поговорить о месячных'),
      subtitle: Text(
        '${topics.length} темы для разговора · материалы о здоровье',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ConversationPage(partner: partner)),
      ),
    ),
  ]);
}

class ConversationPage extends StatelessWidget {
  const ConversationPage({super.key, required this.partner});
  final bool partner;
  static const channel = MethodChannel('nearher/reading');
  static Future<void> open(BuildContext context, int index) async {
    try {
      if (await channel.invokeMethod<bool>('open', readingList[index].$3) ==
          true) {
        return;
      }
    } on MissingPluginException {
      // Other platforms can still use the address.
    } on PlatformException {
      // No browser available.
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Адрес материала'),
        content: SelectableText(tr(readingList[index].$3)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: const [HelpButton(HelpSection.care)],
      title: const Text('Разговор в паре'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              Panel([
                title('Как поговорить о месячных'),
                const Text(
                  'Выберите подходящую тему. Фразы можно менять под себя. Приложение их никому не отправляет.',
                ),
              ], tint: true),
              for (final (i, item) in topics.indexed)
                ExpansionTile(
                  key: PageStorageKey('talk-$i'),
                  initiallyExpanded: i == 0,
                  tilePadding: EdgeInsets.zero,
                  leading: Icon(item.$1),
                  title: Text(item.$2),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(item.$3),
                    gap,
                    Panel([
                      Text(
                        '«${partner ? item.$5 : item.$4}»',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ]),
                  ],
                ),
              gap,
              ExpansionTile(
                key: const PageStorageKey('reading-list'),
                tilePadding: EdgeInsets.zero,
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Проверенные материалы'),
                subtitle: Text(
                  'ВОЗ, NHS и другие · ${readingList.length} ссылок',
                ),
                children: [
                  const Text(
                    'Сайт откроется в браузере только после нажатия. К ссылкам не добавляются сведения из дневника.',
                  ),
                  for (final (i, entry) in readingList.indexed)
                    ListTile(
                      key: ValueKey('reading-$i'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(entry.$2),
                      subtitle: Text(entry.$1),
                      trailing: const Icon(Icons.open_in_new, size: 19),
                      onTap: () => open(context, i),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

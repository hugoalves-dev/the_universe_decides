// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get appTitle => 'The Universe Decides';

  @override
  String get navCoin => 'Монета';

  @override
  String get navDice => 'Кістки';

  @override
  String get navCards => 'Карти';

  @override
  String get navLists => 'Списки';

  @override
  String get navTarot => 'Таро';

  @override
  String get navAboutMe => 'Про додаток';

  @override
  String get coinEyebrow => 'Ритуальна печатка';

  @override
  String get coinTitle => 'Орел чи Решка';

  @override
  String get coinRitualSubtitle =>
      'Містична печатка спалахує, підтверджуючи: результат походить із чистого випадку.';

  @override
  String get coinHeads => 'ОРЕЛ';

  @override
  String get coinTails => 'РЕШКА';

  @override
  String get coinResultCaption => 'Рішення прийняв всесвіт — не процесор.';

  @override
  String get coinHint =>
      'Натисніть кнопку або перетягніть монету, щоб підкинути';

  @override
  String get coinHintDrag =>
      'Відпустіть, щоб підкинути — тягніть далі для більшої сили';

  @override
  String get coinDragHelper => 'або перетягніть і кидком підкиньте монету';

  @override
  String get coinButton => 'Підкинути монету';

  @override
  String get diceEyebrow => 'Ритуал Кісток';

  @override
  String get diceTitle => 'Кістки RPG';

  @override
  String get diceCountLabel => 'КІЛЬКІСТЬ';

  @override
  String get diceSidesLabel => 'ГРАНІ';

  @override
  String get diceRollButton => 'Кинути кістки';

  @override
  String diceTotal(int total) {
    return 'Разом: $total';
  }

  @override
  String get diceDetailsTitle => 'Деталі кидка';

  @override
  String get diceDetailsSumLabel => 'СУМА';

  @override
  String get diceDetailsClose => 'Закрити';

  @override
  String diceDetailsDie(int index, int value) {
    return 'Кубик $index: $value';
  }

  @override
  String get diceFetching => 'Звертаємося до всесвіту…';

  @override
  String get cardEyebrow => 'Ритуал Карт';

  @override
  String get cardTitle => 'Повна Колода';

  @override
  String get cardSubtitle => '52 карти. Одна доля на дотик.';

  @override
  String get cardDrawButton => 'Витягнути карту';

  @override
  String get listEyebrow => 'Ритуал Вибору';

  @override
  String get listTitle => 'Жеребкування Списку';

  @override
  String get listSubtitle => 'Додайте варіанти та дозвольте випадку вирішити.';

  @override
  String get listAddOptionHint => 'Новий варіант…';

  @override
  String get listChooseButton => 'Дозволити всесвіту обрати';

  @override
  String get listEmptyState => 'Додайте щонайменше два варіанти, щоб почати.';

  @override
  String get listChosenByUniverse => 'Обрано всесвітом';

  @override
  String get listReadyHint =>
      'Ваш список готовий. Натисніть кнопку вище, щоб обрати.';

  @override
  String get listModeClassic => 'Список';

  @override
  String get listModeWheel => 'Колесо';

  @override
  String get listWheelSpinButton => 'Крутити колесо';

  @override
  String get listWheelHint =>
      'Додайте щонайменше два варіанти, а тоді крутіть.';

  @override
  String get listWheelSpinAgainHint =>
      'Натисніть «крутити», щоб спробувати ще раз.';

  @override
  String get listDuplicateItem => 'Цей елемент вже є у списку.';

  @override
  String get listWeightIncrease => 'Збільшити вагу';

  @override
  String get listWeightDecrease => 'Зменшити вагу';

  @override
  String listWeightValue(int weight) {
    return 'Вага $weight';
  }

  @override
  String listDuplicateItemsDiscarded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Пропущено $count дубльованого елемента.',
      many: 'Пропущено $count дубльованих елементів.',
      few: 'Пропущено $count дубльовані елементи.',
      one: 'Пропущено 1 дубльований елемент.',
    );
    return '$_temp0';
  }

  @override
  String get tarotEyebrow => 'Ритуал Таро';

  @override
  String get tarotTitle => 'Розклад Таро';

  @override
  String get tarotSubtitle => 'Одна карта, розкрита чистим випадком.';

  @override
  String get tarotButton => 'Розкрити карту';

  @override
  String get tarotWaiting => 'Карта чекає';

  @override
  String get tarotTapReveal => 'Торкніться, щоб розкрити';

  @override
  String get tarotMajorArcana => 'Старші Аркани';

  @override
  String get tarotMinorArcana => 'Молодші Аркани';

  @override
  String tarotDeckPosition(int number) {
    return 'Карта $number із 78';
  }

  @override
  String get aboutEyebrow => 'Оракул';

  @override
  String get aboutTitle => 'Про мене';

  @override
  String get aboutBioFallback =>
      'Автор The Universe Decides, який використовує RANDOM.ORG за наявності та локальний захищений генератор офлайн.';

  @override
  String get aboutShortcutsTitle => 'Швидкі ярлики';

  @override
  String get aboutAddCoinButton => 'Додати монету';

  @override
  String get aboutDonationButton => 'Пригостіть мене кавою';

  @override
  String get aboutSoundEffectsTitle => 'Звукові ефекти';

  @override
  String get aboutSoundEffectsSubtitle =>
      'Відтворювати тихий звук, коли рішення прийнято.';

  @override
  String get aboutCardDeckTitle => 'Колода карт';

  @override
  String get aboutCardDeckSubtitle =>
      'Виберіть вигляд карт під час витягування.';

  @override
  String get cardDeckUniverse => 'Стиль «Всесвіт»';

  @override
  String get cardDeckPublicDomainBlue => 'Класичний (синя сорочка)';

  @override
  String get cardDeckPublicDomainRed => 'Класичний (червона сорочка)';

  @override
  String get aboutRandomnessCardTitle => 'Як працює випадковість';

  @override
  String get aboutRandomnessCardSubtitle =>
      'Відмінності між PRNG і захищеними генераторами';

  @override
  String get aboutHistoryCardTitle => 'Останні результати';

  @override
  String get aboutHistoryCardSubtitle => 'Перегляньте свої останні результати';

  @override
  String get aboutProfileLoadError => 'Наразі не вдалося завантажити профіль.';

  @override
  String get aboutRetryButton => 'Спробувати ще раз';

  @override
  String get historyTitle => 'Останні результати';

  @override
  String get historyEmptyState => 'Ваші останні результати з\'являться тут.';

  @override
  String get historyClearButton => 'Очистити історію';

  @override
  String get historyClearDialogTitle => 'Очистити історію?';

  @override
  String get historyClearDialogMessage =>
      'Це видалить усі останні результати з цього пристрою. Цю дію не можна скасувати.';

  @override
  String get historyClearDialogCancel => 'Скасувати';

  @override
  String get historyClearDialogConfirm => 'Очистити';

  @override
  String get historyClearedSnackbar => 'Історію очищено.';

  @override
  String get quickTileCoinAdded => 'Ярлик монети додано на панель.';

  @override
  String get quickTileCoinAlreadyAdded => 'Ярлик монети вже є на панелі.';

  @override
  String get quickTileCoinCancelled => 'Запит на ярлик монети скасовано.';

  @override
  String get quickTileCoinUnsupported =>
      'Ваша версія Android не може додати цей ярлик із застосунку.';

  @override
  String get randomnessSheetEyebrow => 'Що стоїть за випадковістю';

  @override
  String get randomnessSheetTitle =>
      'PRNG, захищені генератори й фізична ентропія';

  @override
  String get randomnessCard1Title => 'Три пов’язані, але різні поняття';

  @override
  String get randomnessCard1Body =>
      'PRNG створює детерміновану послідовність із початкового значення та внутрішнього стану. Він корисний для ігор і симуляцій, але не призначений для захисту від передбачення. CSPRNG (часто реалізований як DRBG) має ускладнювати передбачення й зазвичай використовує ентропію ОС. Фізичне джерело вимірює фізичний процес. Ці поняття пов\'язані, але не тотожні.';

  @override
  String get randomnessCard2Title => 'Що використовує застосунок';

  @override
  String get randomnessCard2Body =>
      'Коли доступно, застосунок запитує числа в RANDOM.ORG, який описує атмосферний радіошум як джерело ентропії. Дані можуть оброблятися та буферизуватися до запиту; ми самі цей процес не перевіряємо. Офлайн застосунок використовує Dart Random.secure(), якщо ОС надає захищене джерело. Якщо захищена випадковість не підтримується, застосунок використовує звичайний PRNG і позначає його як незахищений криптографічно.';

  @override
  String get randomnessCard3Title => 'Ентропія — не доказ';

  @override
  String get randomnessCard3Body =>
      'Ентропія описує невизначеність, але не доводить неупередженість чи незалежну перевірюваність конкретного результату. Обробка може зменшити упередження, але не створить відсутню ентропію. Статистичні тести виявляють деякі проблеми, але не доводять випадковість. Захищеному генератору не потрібен новий фізичний шум для кожного значення. API обмежених цілих чисел уникають модульного упередження. Операція остачі може віддавати перевагу деяким граням, якщо діапазон не ділиться порівну; обмежені API уникають такого модульного упередження.';

  @override
  String get randomnessSheetButton => 'Зрозуміло';

  @override
  String get randomOrgFallbackNotice =>
      'RANDOM.ORG недоступний. Використовується локальний захищений генератор (CSPRNG).';

  @override
  String get aboutTarotDeckTitle => 'Колода Таро';

  @override
  String get aboutTarotDeckSubtitle => 'Оберіть зображення для розкладів Таро.';

  @override
  String get tarotDeckRiderWaite => 'Райдер—Вейт';

  @override
  String get tarotDeckJeanDodal => 'Жан Додаль';

  @override
  String get tarotDeckVieville => 'В’євіль';

  @override
  String get tarotDeckSolaBusca => 'Сола—Буска';

  @override
  String get tarotDeckEtteilla => 'Етейлла I';

  @override
  String get tarotUpright => 'Пряма';

  @override
  String get tarotReversed => 'Перевернута';

  @override
  String get tarotMeaningTitle => 'Значення';

  @override
  String get secureRandomUnavailableNotice =>
      'RANDOM.ORG недоступний, захищений RNG не підтримується. Використовується локальний PRNG (не криптографічно захищений).';

  @override
  String get tarotAllowReversed => 'Дозволити перевернуті карти';

  @override
  String get tarotShowMeaning => 'Показувати значення карти';

  @override
  String get diceSkipAnimation => 'Пропустити анімацію';

  @override
  String dicePreviewCount(int shown, int total) {
    return 'Перегляд кубиків: $shown із $total';
  }

  @override
  String get diceAnimationUnavailable =>
      '3D-анімація недоступна. Показано статичний перегляд; повні результати наведено нижче.';

  @override
  String get diceAnimationTimeout =>
      '3D-анімація тривала надто довго. Показано статичний перегляд; повні результати наведено нижче.';
}

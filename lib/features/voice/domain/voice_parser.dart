import 'voice_intent.dart';

class _NameParts {
  final String? name;
  final String? plate;
  const _NameParts(this.name, this.plate);
}

/// Reads one Egyptian-Arabic sentence into a [VoiceIntent].
///
/// Deliberately a word list, not a model: it is free, it runs on the phone,
/// and when it is not sure it says so instead of guessing.
class VoiceParser {
  VoiceParser._();

  // ---------------------------------------------------------------- vocab

  static const List<String> _addVerbs = [
    'ضيف', 'اضيف', 'زود', 'سجل', 'حط', 'اعمل', 'سجللي', 'ضيفلي',
  ];
  static const List<String> _deleteVerbs = ['احذف', 'امسح', 'شيل', 'الغي'];
  static const List<String> _editVerbs = ['عدل', 'غير', 'تعدل'];
  static const List<String> _navVerbs = [
    'افتح', 'فتح', 'روح', 'وريني', 'انتقل', 'خدني', 'اذهب', 'وديني',
  ];
  static const List<String> _queryVerbs = ['كام', 'قد', 'باقي', 'رصيد'];

  static const List<String> _traderWords = ['تاجر', 'تجار', 'تاجره'];
  static const List<String> _weightWords = [
    'وزن', 'وزنه', 'اوزان', 'وزنات', 'كيلو', 'كجم', 'كيلوجرام', 'طن',
  ];
  static const List<String> _cageWords = [
    'اقفاص', 'قفص', 'قفاص', 'اقفاصه', 'صندوق', 'صناديق',
  ];
  static const List<String> _collectionWords = [
    'تحصيل', 'تحصيلات', 'قبض', 'سدد', 'دفع', 'استلمت',
  ];
  static const List<String> _outgoingWords = ['خارج', 'خوارج', 'مصروف', 'مصاريف'];
  static const List<String> _nameMarkers = ['اسمه', 'اسمها', 'باسم', 'اسم'];

  /// Words that start the car plate when he says "ورقم العربيه اربع اصفر".
  static const List<String> _plateMarkers = [
    'رقم', 'ارقام', 'لوحه', 'لوحة', 'العربيه', 'العربية', 'عربيه', 'عربية',
    'عربيته', 'السياره', 'السيارة', 'سياره', 'سيارة',
  ];

  /// Numbers as Egyptians say them. Longest forms first is not needed: the
  /// scan is a straight lookup per word.
  static const Map<String, double> _numberWords = {
    'واحد': 1, 'واحده': 1, 'اتنين': 2, 'اثنين': 2, 'تلاته': 3, 'ثلاثه': 3,
    'اربعه': 4, 'خمسه': 5, 'سته': 6, 'سبعه': 7, 'تمانيه': 8, 'تسعه': 9,
    'عشره': 10, 'عشرين': 20, 'تلاتين': 30, 'ثلاثين': 30, 'اربعين': 40,
    'خمسين': 50, 'ستين': 60, 'سبعين': 70, 'تمانين': 80, 'تسعين': 90,
    'ميه': 100, 'مايه': 100, 'مئه': 100, 'ميتين': 200, 'تلاتميه': 300,
    'ربعميه': 400, 'خمسميه': 500, 'ستميه': 600, 'سبعميه': 700,
    'تمانميه': 800, 'تسعميه': 900,
    'الف': 1000, 'الاف': 1000, 'الفين': 2000, 'مليون': 1000000,
    'نص': 0.5, 'ربع': 0.25,
  };

  // ---------------------------------------------------------------- public

  static VoiceIntent parse(
    String raw, {
    required List<VoiceTrader> traders,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final text = _normalize(raw);
    final words = text.isEmpty ? <String>[] : text.split(' ');

    if (words.isEmpty) {
      return VoiceIntent(
        type: VoiceIntentType.unknown,
        rawText: raw,
        problem: 'مسمعتش حاجة',
      );
    }

    final isAdd = words.any(_addVerbs.contains);
    final isDelete = words.any(_deleteVerbs.contains);
    final isEdit = words.any(_editVerbs.contains);
    final isNav = words.any(_navVerbs.contains);
    final isQuery = words.any(_queryVerbs.contains);

    // Anything that changes data but is not built yet is named, not ignored.
    if (isDelete) {
      return VoiceIntent(
        type: VoiceIntentType.unsupported,
        rawText: raw,
        problem: 'الحذف لسه مش شغال بالصوت',
      );
    }
    if (isEdit) {
      return VoiceIntent(
        type: VoiceIntentType.unsupported,
        rawText: raw,
        problem: 'التعديل لسه مش شغال بالصوت',
      );
    }

    if (isNav) {
      final target = _targetOf(text, words);
      final trader = _matchTrader(text, traders);
      if (target == VoiceTarget.addWeight ||
          target == VoiceTarget.addCollection ||
          target == VoiceTarget.addTrader ||
          target == VoiceTarget.addOutgoing) {
        // "افتح إضافة تاجر" is navigation to a form, no confirmation needed.
        return VoiceIntent(
          type: VoiceIntentType.navigate,
          rawText: raw,
          target: target,
          missing: const [],
        );
      }
      if (trader.matches.length == 1) {
        final t = trader.matches.first;
        return VoiceIntent(
          type: VoiceIntentType.openTrader,
          rawText: raw,
          traderName: t.name,
          traderId: t.id,
          traderNumber: t.displayNumber,
          remainingBefore: t.remaining,
          target: VoiceTarget.traders,
        );
      }
      if (target != null) {
        return VoiceIntent(
          type: VoiceIntentType.navigate,
          rawText: raw,
          target: target,
        );
      }
      return VoiceIntent(
        type: VoiceIntentType.unknown,
        rawText: raw,
        problem: 'مفهمتش تقصد أنهي شاشة',
      );
    }

    if (isQuery) {
      return VoiceIntent(
        type: VoiceIntentType.unsupported,
        rawText: raw,
        problem: 'الأسئلة بالصوت لسه جاية',
      );
    }

    final hasWeight = _hasWord(words, _weightWords);
    final hasCages = _hasWord(words, _cageWords);
    final hasCollection = words.any(_collectionWords.contains);
    final hasTraderWord = words.any(_traderWords.contains);
    final hasOutgoing = words.any(_outgoingWords.contains);
    final number = _numberIn(words);
    final trader = _matchTrader(text, traders);
    final date = _dateOf(words, today);

    // On the trader account screen the values are said on their own, with no
    // trader name and no add verb: "الأقفاص ٤". That fills the row he is
    // looking at, so it gets its own intent instead of opening a form.
    if (hasCages && !isAdd && !hasTraderWord) {
      final cages = _numberAfter(words, _cageWords);
      final weight = hasWeight ? _numberAfter(words, _weightWords) : null;
      return VoiceIntent(
        type: VoiceIntentType.setRow,
        rawText: raw,
        traderName:
            trader.matches.length == 1 ? trader.matches.first.name : null,
        traderId: trader.matches.length == 1 ? trader.matches.first.id : null,
        weightKg: weight,
        cageCount: cages?.round(),
        missing: <String>[if (cages == null) 'عدد الأقفاص'],
      );
    }

    if (isAdd || hasTraderWord || hasWeight || hasCollection) {
      // A name is required when the sentence is about a trader as a record.
      if (hasTraderWord && !hasWeight && !hasCollection) {
        final spoken = _nameAndPlate(words);
        final name = spoken.name ??
            (trader.matches.length == 1 ? trader.matches.first.name : null);
        if (name == null || name.isEmpty) {
          return VoiceIntent(
            type: VoiceIntentType.addTrader,
            rawText: raw,
            missing: const ['الاسم'],
            problem: 'محتاج اسم التاجر',
          );
        }
        return VoiceIntent(
          type: VoiceIntentType.addTrader,
          rawText: raw,
          traderName: name,
          vehicleNumber: spoken.plate,
        );
      }

      if (hasWeight) {
        final kg = number == null
            ? null
            : (words.contains('طن') ? number * 1000 : number);
        final missing = <String>[
          if (trader.matches.length != 1) 'التاجر',
          if (kg == null) 'الوزن',
        ];
        return VoiceIntent(
          type: VoiceIntentType.addWeight,
          rawText: raw,
          traderName: trader.matches.length == 1 ? trader.matches.first.name : null,
          traderId: trader.matches.length == 1 ? trader.matches.first.id : null,
          traderNumber:
              trader.matches.length == 1 ? trader.matches.first.displayNumber : null,
          remainingBefore: trader.matches.length == 1 && trader.matches.first.remaining > 0
              ? trader.matches.first.remaining
              : null,
          weightKg: kg,
          date: date,
          candidates: trader.matches.length > 1 ? trader.matches : const [],
          missing: missing,
        );
      }

      if (hasCollection) {
        final missing = <String>[
          if (number == null) 'المبلغ',
        ];
        return VoiceIntent(
          type: VoiceIntentType.addCollection,
          rawText: raw,
          traderName: trader.matches.length == 1 ? trader.matches.first.name : null,
          traderId: trader.matches.length == 1 ? trader.matches.first.id : null,
          traderNumber:
              trader.matches.length == 1 ? trader.matches.first.displayNumber : null,
          remainingBefore: trader.matches.length == 1 && trader.matches.first.remaining > 0
              ? trader.matches.first.remaining
              : null,
          amount: number,
          date: date,
          candidates: trader.matches.length > 1 ? trader.matches : const [],
          missing: missing,
        );
      }

      if (hasOutgoing) {
        return VoiceIntent(
          type: VoiceIntentType.addOutgoing,
          rawText: raw,
          amount: number,
          note: _noteAfter(words),
          date: date,
          missing: [if (number == null) 'المبلغ'],
        );
      }
    }

    return VoiceIntent(
      type: VoiceIntentType.unknown,
      rawText: raw,
      problem: 'مفهمتش الأمر ده',
    );
  }

  // ------------------------------------------------------------- internals

  static String _normalize(String input) {
    var t = input.trim().toLowerCase();
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      t = t.replaceAll(arabicDigits[i], '$i');
    }
    t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u06D6-\u06ED]'), '');
    t = t
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ئ', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ة', 'ه')
        .replaceAll('گ', 'ك')
        .replaceAll('ڤ', 'ف')
        .replaceAll('،', ' ')
        .replaceAll('؟', ' ')
        .replaceAll('!', ' ');
    // 1,000 must stay one number, not two.
    t = t.replaceAll(RegExp(r'(?<=\d)[,\u066C](?=\d)'), '');
    t = t.replaceAll(RegExp(r'[^\w\s\u0600-\u06FF]'), ' ');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t;
  }

  static VoiceTarget? _targetOf(String text, List<String> words) {
    // Substring matching on purpose: Egyptians say "للسجل", "ع التحصيل",
    // "الخوارج" and the prefix changes every time.
    bool has(String w) => text.contains(w);

    if (has('خوارج') || has('خارج') || has('خزنه') || has('مصروف') || has('مصاريف')) {
      return VoiceTarget.outgoings;
    }
    if (has('تحصيل')) return VoiceTarget.collections;
    if (has('سجل') || has('تاريخ')) return VoiceTarget.history;
    if (has('ملف') || has('حسابي') || has('بروفايل') || has('اعدادات')) {
      return VoiceTarget.profile;
    }
    if (has('تجار')) return VoiceTarget.traders;
    if (has('الرئيسيه') || has('هوم') || has('البدايه')) return VoiceTarget.home;
    if (text.contains('اضافه تاجر') || text.contains('تاجر جديد')) {
      return VoiceTarget.addTrader;
    }
    if (text.contains('اضافه تحصيل') || text.contains('تحصيل جديد')) {
      return VoiceTarget.addCollection;
    }
    if (text.contains('اضافه وزن') || text.contains('وزن جديد')) {
      return VoiceTarget.addWeight;
    }
    return null;
  }

  static _TraderMatch _matchTrader(String text, List<VoiceTrader> traders) {
    final found = <VoiceTrader>[];
    var bestLength = 0;
    for (final t in traders) {
      final name = _normalize(t.name);
      if (name.length < 2) continue;
      if (!text.contains(name)) continue;
      if (name.length > bestLength) {
        bestLength = name.length;
        found
          ..clear()
          ..add(t);
      } else if (name.length == bestLength) {
        found.add(t);
      }
    }
    if (found.isNotEmpty) return _TraderMatch(found);

    // He said one word of the name: "لأحمد" for "احمد وليد". Match on the
    // name words he actually said, and stay ambiguous if two traders fit.
    var bestHits = 0;
    final partial = <VoiceTrader>[];
    for (final t in traders) {
      final tokens = _normalize(t.name)
          .split(' ')
          .where((w) => w.length >= 3)
          .toList();
      var hits = 0;
      for (final token in tokens) {
        if (text.contains(token)) hits++;
      }
      if (hits == 0) continue;
      if (hits > bestHits) {
        bestHits = hits;
        partial
          ..clear()
          ..add(t);
      } else if (hits == bestHits) {
        partial.add(t);
      }
    }
    return _TraderMatch(partial);
  }

  /// Splits "اسمه محمد احمد ورقم العربيه اربع اصفر" into a name and a plate.
  /// The name stops where a plate marker starts, and the plate keeps only what
  /// he actually said after it.
  static _NameParts _nameAndPlate(List<String> words) {
    final markerIndex = words.indexWhere((w) => _nameMarkers.contains(w));
    if (markerIndex < 0) return const _NameParts(null, null);

    final nameWords = <String>[];
    final plateWords = <String>[];
    var inPlate = false;

    for (var i = markerIndex + 1; i < words.length; i++) {
      final w = words[i];
      if (w.isEmpty) continue;
      // "ورقم" is "رقم" with the joining و in front.
      final bare = (w.startsWith('و') && w.length > 2) ? w.substring(1) : w;
      final isMarker =
          _plateMarkers.contains(w) || _plateMarkers.contains(bare);
      if (!inPlate && isMarker) {
        inPlate = true;
        continue;
      }
      if (inPlate) {
        if (isMarker) continue;
        plateWords.add(bare);
      } else {
        nameWords.add(w);
      }
    }

    return _NameParts(
      nameWords.isEmpty ? null : nameWords.join(' '),
      plateWords.isEmpty ? null : plateWords.join(' '),
    );
  }

  static String? _noteAfter(List<String> words) {
    final i = words.indexWhere((w) => ['بند', 'سبب', 'عشان', 'علشان'].contains(w));
    if (i >= 0 && i + 1 < words.length) return words.sublist(i + 1).join(' ');
    return null;
  }

  static DateTime? _dateOf(List<String> words, DateTime now) {
    if (words.any((w) => ['النهارده', 'اليوم', 'دلوقتي'].contains(w))) {
      return DateTime(now.year, now.month, now.day);
    }
    if (words.any((w) => ['امبارح', 'امس'].contains(w))) {
      final y = now.subtract(const Duration(days: 1));
      return DateTime(y.year, y.month, y.day);
    }
    return null;
  }

  /// The word as it was said, and the same word without a leading و and
  /// without ال: "والأقفاص" has to find the entry "اقفاص".
  static Set<String> _forms(String word) {
    final forms = <String>{word};
    var s = word;
    if (s.length > 2 && s.startsWith('و')) {
      s = s.substring(1);
      forms.add(s);
    }
    if (s.length > 3 && s.startsWith('ال')) {
      forms.add(s.substring(2));
    }
    return forms;
  }

  static bool _matches(String word, List<String> list) =>
      _forms(word).any(list.contains);

  /// A word from [list], however he attached the و or the ال to it.
  static bool _hasWord(List<String> words, List<String> list) =>
      words.any((w) => _matches(w, list));

  /// The number said right after [key], falling back to the first number in
  /// the sentence when the number came before the word.
  static double? _numberAfter(List<String> words, List<String> key) {
    final i = words.indexWhere((w) => _matches(w, key));
    if (i >= 0 && i + 1 < words.length) {
      final after = _numberIn(words.sublist(i + 1));
      if (after != null) return after;
    }
    return _numberIn(words);
  }

  /// Digits first, then the spoken-number scan.
  static double? _numberIn(List<String> words) {
    for (final w in words) {
      final cleaned = w.replaceAll(',', '');
      final v = double.tryParse(cleaned);
      if (v != null) return v;
    }
    var total = 0.0;
    var current = 0.0;
    var sawAny = false;
    for (final w in words) {
      // "مية وخمسين": the conjunction is glued to the second number.
      var v = _numberWords[w];
      if (v == null && w.length > 2 && w.startsWith('و')) {
        v = _numberWords[w.substring(1)];
      }
      if (v == null) continue;
      sawAny = true;
      if (v >= 1000) {
        total += (current == 0 ? 1 : current) * v;
        current = 0;
      } else {
        current += v;
      }
    }
    if (!sawAny) return null;
    return total + current;
  }
}

class _TraderMatch {
  final List<VoiceTrader> matches;
  const _TraderMatch(this.matches);
}

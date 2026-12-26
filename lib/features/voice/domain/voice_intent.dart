/// The result of reading one spoken sentence.
///
/// The parser never invents a value: anything it could not read stays null and
/// is listed in [missing], so the UI can ask instead of guessing.
enum VoiceIntentType {
  addTrader,
  addWeight,
  addCollection,
  addOutgoing,
  navigate,
  openTrader,

  /// Row values said on the trader account screen ("الوزن ٢٥٠", "الأقفاص ٤").
  setRow,
  unsupported, // delete / edit / questions in stage 1
  unknown,
}

/// A destination the user asked for.
enum VoiceTarget {
  home,
  outgoings,
  collections,
  history,
  profile,
  traders,
  addTrader,
  addCollection,
  addOutgoing,
  addWeight,
}

/// A trader as the parser needs to see it.
class VoiceTrader {
  final String id;
  final String name;
  final int displayNumber;
  final double remaining;

  const VoiceTrader({
    required this.id,
    required this.name,
    this.displayNumber = 0,
    this.remaining = 0,
  });
}

class VoiceIntent {
  final VoiceIntentType type;

  /// Exactly what the recogniser produced, shown back to the user untouched.
  final String rawText;

  final String? traderName;
  final String? traderId;
  final int? traderNumber;
  final double? remainingBefore;

  /// Money in EGP.
  final double? amount;

  /// Weight in kilograms.
  final double? weightKg;

  /// Crates count on one account row.
  final int? cageCount;

  /// Free text (the reason on an outgoing, for example).
  final String? note;

  /// The car plate, when he says it with the trader's name. Kept apart from
  /// [traderName] so the name field never swallows it.
  final String? vehicleNumber;

  final VoiceTarget? target;
  final DateTime? date;

  /// Filled when more than one trader matched: the user picks one.
  final List<VoiceTrader> candidates;

  /// Slot names still needed before this can be confirmed.
  final List<String> missing;

  /// Why an [VoiceIntentType.unsupported] or [VoiceIntentType.unknown] result
  /// came back, in the user's language.
  final String? problem;

  const VoiceIntent({
    required this.type,
    required this.rawText,
    this.traderName,
    this.traderId,
    this.traderNumber,
    this.remainingBefore,
    this.amount,
    this.weightKg,
    this.cageCount,
    this.note,
    this.vehicleNumber,
    this.target,
    this.date,
    this.candidates = const [],
    this.missing = const [],
    this.problem,
  });

  bool get isActionable =>
      type != VoiceIntentType.unknown && type != VoiceIntentType.unsupported;

  /// Navigation has no side effect, so it does not need a confirmation step.
  /// Everything that writes does.
  bool get needsConfirmation =>
      isActionable &&
      type != VoiceIntentType.navigate &&
      type != VoiceIntentType.openTrader;

  /// On a screen that already knows the record (a trader's own account), the
  /// sentence does not have to name it: bind it to the trader whose screen it
  /// is. If he clearly named a different trader, say so instead of guessing.
  VoiceIntent bindToTrader(VoiceTrader trader) {
    if (type != VoiceIntentType.addWeight &&
        type != VoiceIntentType.addCollection &&
        type != VoiceIntentType.setRow) {
      return this;
    }
    if (traderId != null && traderId != trader.id) {
      return copyWith(
        missing: const ['التاجر'],
        problem: 'الأمر بيقول تاجر تاني، وأنت في حساب ${trader.name}',
      );
    }
    return copyWith(
      traderId: trader.id,
      traderName: trader.name,
      traderNumber: trader.displayNumber,
      missing: missing.where((m) => m != 'التاجر').toList(),
    );
  }

  bool get isComplete =>
      isActionable && missing.isEmpty && candidates.length <= 1;

  VoiceIntent copyWith({
    VoiceIntentType? type,
    String? traderName,
    String? traderId,
    int? traderNumber,
    double? remainingBefore,
    double? amount,
    double? weightKg,
    int? cageCount,
    String? note,
    String? vehicleNumber,
    VoiceTarget? target,
    DateTime? date,
    List<VoiceTrader>? candidates,
    List<String>? missing,
    String? problem,
  }) {
    return VoiceIntent(
      type: type ?? this.type,
      rawText: rawText,
      traderName: traderName ?? this.traderName,
      traderId: traderId ?? this.traderId,
      traderNumber: traderNumber ?? this.traderNumber,
      remainingBefore: remainingBefore ?? this.remainingBefore,
      amount: amount ?? this.amount,
      weightKg: weightKg ?? this.weightKg,
      cageCount: cageCount ?? this.cageCount,
      note: note ?? this.note,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      target: target ?? this.target,
      date: date ?? this.date,
      candidates: candidates ?? this.candidates,
      missing: missing ?? this.missing,
      problem: problem ?? this.problem,
    );
  }
}

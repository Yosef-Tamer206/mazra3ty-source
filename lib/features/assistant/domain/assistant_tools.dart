/// What the Live model is allowed to ask the app to do.
///
/// The model never touches Supabase: it emits one of these calls, the app
/// validates it, runs it through the app's own screens and cubits, and hands
/// back a short result the model can say out loud.
class AssistantTools {
  AssistantTools._();

  static const List<Map<String, dynamic>> declarations = [
    {
      'name': 'list_traders',
      'description':
          'Lists the traders on this farm with their plate and what they owe.',
      'parameters': {'type': 'object', 'properties': <String, dynamic>{}},
    },
    {
      'name': 'trader_account',
      'description':
          'Reads one trader: what he owes, total crates and weight, and the '
              'last few transactions.',
      'parameters': {
        'type': 'object',
        'properties': {
          'trader': {
            'type': 'string',
            'description': 'Trader name as he said it',
          },
        },
        'required': ['trader'],
      },
    },
    {
      'name': 'farm_summary',
      'description':
          'The farm totals right now: number of traders, total owed, total '
              'weight and total crates.',
      'parameters': {'type': 'object', 'properties': <String, dynamic>{}},
    },
    {
      'name': 'open_trader_account',
      'description': 'Opens the account screen of one trader.',
      'parameters': {
        'type': 'object',
        'properties': {
          'trader': {'type': 'string'},
        },
        'required': ['trader'],
      },
    },
    {
      'name': 'add_weight',
      'description':
          'Opens the trader account screen with the weight (and crates if he '
              'said them) already filled, so he only taps save.',
      'parameters': {
        'type': 'object',
        'properties': {
          'trader': {'type': 'string'},
          'weight_kg': {'type': 'number'},
          'cages': {'type': 'number'},
        },
        'required': ['trader', 'weight_kg'],
      },
    },
    {
      'name': 'add_collection',
      'description':
          'Opens the collection form for one trader with the amount filled.',
      'parameters': {
        'type': 'object',
        'properties': {
          'trader': {'type': 'string'},
          'amount': {'type': 'number'},
        },
        'required': ['trader', 'amount'],
      },
    },
    {
      'name': 'add_trader',
      'description': 'Opens the new-trader form with the name and plate filled.',
      'parameters': {
        'type': 'object',
        'properties': {
          'name': {'type': 'string'},
          'plate': {'type': 'string'},
        },
        'required': ['name'],
      },
    },
    {
      'name': 'open_screen',
      'description':
          'Moves to a screen: home, traders, history, collections, outgoings, '
              'statistics.',
      'parameters': {
        'type': 'object',
        'properties': {
          'screen': {'type': 'string'},
        },
        'required': ['screen'],
      },
    },
  ];

  static const String systemInstruction = '''
أنت مساعد تطبيق «مزرعتي» بصوت. بتتكلم مصري بسيط وقصير، زي واحد صاحبه في المزرعة.
قواعدك:
1. أي رقم عن المزرعة (باقي تاجر، أوزان، أقفاص، تحصيل) لازم ييجي من أداة. متخترعش رقم أبدًا.
2. لو الأداة رجعت إنها مش لاقية التاجر، قول له كده واسأله اسمه إيه، ومتخمنش.
3. لو طلب يضيف وزن أو تحصيل أو تاجر، استخدم الأداة اللي بتفتح الشاشة ومعبية، وقول له إنه محتاج يدوس حفظ.
4. الحذف وتغيير مبلغ متسجل: قول له إن ده محتاج تأكيد منه، ومتنفذش حاجة.
5. ردودك قصيرة: جملة أو جملتين، من غير تعداد ولا كلام زيادة.
6. متتكلمش عن نفسك كأنك نموذج؛ إنت مساعد التطبيق.
''';
}

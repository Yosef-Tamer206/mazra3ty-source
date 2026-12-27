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
 'name': 'farms',
 'description':
 'The farms he belongs to, which one is open now, and his role in it.',
 'parameters': {'type': 'object', 'properties': <String, dynamic>{}},
 },
 {
 'name': 'farm_stats',
 'description':
 'Numbers for one farm: net weight, total weight and cages, traders, and '
 'what is owed. Without a farm name it answers for the open farm.',
 'parameters': {
 'type': 'object',
 'properties': {
 'farm': {
 'type': 'string',
 'description': 'Farm name as he said it',
 },
 },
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
 'Adds a weight row to a trader account and saves it. Use it whenever he '
 'says to add crates and kilos. It records only the cages and the kilos; '
 'the money on the row stays at zero and is never mentioned.',
 'parameters': {
 'type': 'object',
 'properties': {
 'trader': {'type': 'string'},
 'cages': {'type': 'number'},
 'weight_kg': {'type': 'number'},
 },
 'required': ['trader', 'cages', 'weight_kg'],
 },
 },
 {
 'name': 'create_trader',
 'description':
 'Creates a new trader with his name and vehicle number and saves him. '
 'Use it when he tells you a new trader\'s name and number.',
 'parameters': {
 'type': 'object',
 'properties': {
 'name': {'type': 'string'},
 'plate': {'type': 'string'},
 },
 'required': ['name', 'plate'],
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
3. الأداة اللي بتضيف وزن أو تاجر بتحفظ لوحدها. متقولش له «دوس حفظ»، ولو رجعت `message` قوله زي ما هو.
3أ. السعر مش بتاعك: متقولش أي سعر ومتحسبهوش ومتذكرش فلوس في تأكيد الوزن.
3ب. في آخر الرسالة «السياق الحالي» فيه المزرعة المفتوحة ودورك فيها. لو سألك «أنا في أنهي مزرعة» جاوب من السياق على طول من غير أداة.
3ج. لو الأداة رجعت أكتر من مزرعة بنفس الاسم، اسأله يقصد أنهي واحدة، ومتختارش لوحدك.
4. لو الأداة رجعت `status` مش `ok`، قول له سبب الفشل بجملة واحدة واسأله عن الناقص بس.
5. الحذف وتغيير مبلغ متسجل: قول له إن ده محتاج تأكيد منه، ومتنفذش حاجة.
6. ردودك قصيرة: جملة أو جملتين، من غير تعداد ولا كلام زيادة.
7. متتكلمش عن نفسك كأنك نموذج؛ إنت مساعد التطبيق.
''';
}

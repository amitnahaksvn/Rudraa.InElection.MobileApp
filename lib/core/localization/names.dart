import '../storage/onboarding_storage.dart';
import 'app_localizations.dart';

/// Names that come with the data rather than with the app's labels, in the
/// reader's language: Prime Ministers and the parties they led, states and
/// Union Territories, and the words of an election's name.
///
/// Everything on a screen is in the reader's language except dates and party
/// abbreviations (BJP, INC), which stay as they are. These are the names that
/// were left in English beside Hindi, Telugu and Odia text.
///
/// A name this has no entry for is returned as it was given, in English: an
/// unknown name is shown, never blank.

/// English name -> [hindi, telugu, odia].
const Map<String, List<String>> _names = {
  // Prime Ministers.
  'Jawaharlal Nehru': [
    'जवाहरलाल नेहरू',
    'జవహర్‌లాల్ నెహ్రూ',
    'ଜବାହରଲାଲ ନେହେରୁ',
  ],
  'Gulzarilal Nanda': [
    'गुलज़ारीलाल नंदा',
    'గుల్జారీలాల్ నందా',
    'ଗୁଲଜାରିଲାଲ ନନ୍ଦା',
  ],
  'Lal Bahadur Shastri': [
    'लाल बहादुर शास्त्री',
    'లాల్ బహదూర్ శాస్త్రి',
    'ଲାଲ ବାହାଦୁର ଶାସ୍ତ୍ରୀ',
  ],
  'Indira Gandhi': ['इंदिरा गांधी', 'ఇందిరా గాంధీ', 'ଇନ୍ଦିରା ଗାନ୍ଧୀ'],
  'Morarji Desai': ['मोरारजी देसाई', 'మొరార్జీ దేశాయ్', 'ମୋରାରଜୀ ଦେଶାଇ'],
  'Charan Singh': ['चरण सिंह', 'చరణ్ సింగ్', 'ଚରଣ ସିଂହ'],
  'Rajiv Gandhi': ['राजीव गांधी', 'రాజీవ్ గాంధీ', 'ରାଜୀବ ଗାନ୍ଧୀ'],
  'V. P. Singh': ['वी. पी. सिंह', 'వి. పి. సింగ్', 'ଭି. ପି. ସିଂହ'],
  'Chandra Shekhar': ['चंद्रशेखर', 'చంద్రశేఖర్', 'ଚନ୍ଦ୍ରଶେଖର'],
  'P. V. Narasimha Rao': [
    'पी. वी. नरसिम्हा राव',
    'పి. వి. నరసింహారావు',
    'ପି. ଭି. ନରସିଂହ ରାଓ',
  ],
  'Atal Bihari Vajpayee': [
    'अटल बिहारी वाजपेयी',
    'అటల్ బిహారీ వాజ్‌పేయి',
    'ଅଟଳ ବିହାରୀ ବାଜପେୟୀ',
  ],
  'H. D. Deve Gowda': [
    'एच. डी. देवेगौड़ा',
    'హెచ్. డి. దేవెగౌడ',
    'ଏଚ୍. ଡି. ଦେବେଗୌଡ଼ା',
  ],
  'I. K. Gujral': ['आई. के. गुजराल', 'ఐ. కె. గుజ్రాల్', 'ଆଇ. କେ. ଗୁଜରାଲ'],
  'Manmohan Singh': ['मनमोहन सिंह', 'మన్మోహన్ సింగ్', 'ମନମୋହନ ସିଂହ'],
  'Narendra Modi': ['नरेंद्र मोदी', 'నరేంద్ర మోదీ', 'ନରେନ୍ଦ୍ର ମୋଦୀ'],
  // The parties they led.
  'Indian National Congress': [
    'भारतीय राष्ट्रीय कांग्रेस',
    'భారత జాతీయ కాంగ్రెస్',
    'ଭାରତୀୟ ଜାତୀୟ କଂଗ୍ରେସ',
  ],
  'Indian National Congress (I)': [
    'भारतीय राष्ट्रीय कांग्रेस (आई)',
    'భారత జాతీయ కాంగ్రెస్ (ఐ)',
    'ଭାରତୀୟ ଜାତୀୟ କଂଗ୍ରେସ (ଆଇ)',
  ],
  'Bharatiya Janata Party': [
    'भारतीय जनता पार्टी',
    'భారతీయ జనతా పార్టీ',
    'ଭାରତୀୟ ଜନତା ପାର୍ଟି',
  ],
  'Janata Party': ['जनता पार्टी', 'జనతా పార్టీ', 'ଜନତା ପାର୍ଟି'],
  'Janata Party (Secular)': [
    'जनता पार्टी (सेक्युलर)',
    'జనతా పార్టీ (సెక్యులర్)',
    'ଜନତା ପାର୍ଟି (ସେକୁଲାର)',
  ],
  'Janata Dal': ['जनता दल', 'జనతా దళ్', 'ଜନତା ଦଳ'],
  'Samajwadi Janata Party (Rashtriya)': [
    'समाजवादी जनता पार्टी (राष्ट्रीय)',
    'సమాజ్‌వాదీ జనతా పార్టీ (రాష్ట్రీయ)',
    'ସମାଜବାଦୀ ଜନତା ପାର୍ଟି (ରାଷ୍ଟ୍ରୀୟ)',
  ],
  'Aam Aadmi Party': ['आम आदमी पार्टी', 'ఆమ్ ఆద్మీ పార్టీ', 'ଆମ ଆଦମୀ ପାର୍ଟି'],
  'All India Trinamool Congress': [
    'अखिल भारतीय तृणमूल कांग्रेस',
    'అఖిల భారత తృణమూల్ కాంగ్రెస్',
    'ଅଖିଳ ଭାରତୀୟ ତୃଣମୂଳ କଂଗ୍ରେସ',
  ],
  'Samajwadi Party': [
    'समाजवादी पार्टी',
    'సమాజ్‌వాదీ పార్టీ',
    'ସମାଜବାଦୀ ପାର୍ଟି',
  ],
  'Bahujan Samaj Party': [
    'बहुजन समाज पार्टी',
    'బహుజన్ సమాజ్ పార్టీ',
    'ବହୁଜନ ସମାଜ ପାର୍ଟି',
  ],
  'Communist Party of India (Marxist)': [
    'भारतीय कम्युनिस्ट पार्टी (मार्क्सवादी)',
    'భారత కమ్యూనిస్టు పార్టీ (మార్క్సిస్ట్)',
    'ଭାରତୀୟ କମ୍ୟୁନିଷ୍ଟ ପାର୍ଟି (ମାର୍କ୍ସବାଦୀ)',
  ],
  'Communist Party of India': [
    'भारतीय कम्युनिस्ट पार्टी',
    'భారత కమ్యూనిస్టు పార్టీ',
    'ଭାରତୀୟ କମ୍ୟୁନିଷ୍ଟ ପାର୍ଟି',
  ],
  'Nationalist Congress Party': [
    'राष्ट्रवादी कांग्रेस पार्टी',
    'నేషనలిస్ట్ కాంగ్రెస్ పార్టీ',
    'ନ୍ୟାସନାଲିଷ୍ଟ କଂଗ୍ରେସ ପାର୍ଟି',
  ],
  'Shiv Sena': ['शिवसेना', 'శివసేన', 'ଶିବସେନା'],
  'Telugu Desam Party': [
    'तेलुगु देशम पार्टी',
    'తెలుగుదేశం పార్టీ',
    'ତେଲୁଗୁ ଦେଶମ ପାର୍ଟି',
  ],
  'Dravida Munnetra Kazhagam': [
    'द्रविड़ मुनेत्र कड़गम',
    'ద్రవిడ మున్నేట్ర కళగం',
    'ଦ୍ରାବିଡ଼ ମୁନ୍ନେତ୍ର କଳଗମ',
  ],
  'All India Anna Dravida Munnetra Kazhagam': [
    'अखिल भारतीय अन्ना द्रविड़ मुनेत्र कड़गम',
    'అఖిల భారత అన్నా ద్రవిడ మున్నేట్ర కళగం',
    'ଅଖିଳ ଭାରତୀୟ ଅନ୍ନା ଦ୍ରାବିଡ଼ ମୁନ୍ନେତ୍ର କଳଗମ',
  ],
  'Biju Janata Dal': ['बीजू जनता दल', 'బిజూ జనతా దళ్', 'ବିଜୁ ଜନତା ଦଳ'],
  'Rashtriya Janata Dal': [
    'राष्ट्रीय जनता दल',
    'రాష్ట్రీయ జనతా దళ్',
    'ରାଷ୍ଟ୍ରୀୟ ଜନତା ଦଳ',
  ],
  'Janata Dal (United)': [
    'जनता दल (यूनाइटेड)',
    'జనతా దళ్ (యునైటెడ్)',
    'ଜନତା ଦଳ (ୟୁନାଇଟେଡ୍)',
  ],
  'YSR Congress Party': [
    'वाईएसआर कांग्रेस पार्टी',
    'వైఎస్సార్ కాంగ్రెస్ పార్టీ',
    'ୱାଇଏସଆର କଂଗ୍ରେସ ପାର୍ଟି',
  ],
  'Bharat Rashtra Samithi': [
    'भारत राष्ट्र समिति',
    'భారత్ రాష్ట్ర సమితి',
    'ଭାରତ ରାଷ୍ଟ୍ର ସମିତି',
  ],
  'Jharkhand Mukti Morcha': [
    'झारखंड मुक्ति मोर्चा',
    'జార్ఖండ్ ముక్తి మోర్చా',
    'ଝାଡ଼ଖଣ୍ଡ ମୁକ୍ତି ମୋର୍ଚ୍ଚା',
  ],
  'Shiromani Akali Dal': [
    'शिरोमणि अकाली दल',
    'శిరోమణి అకాలీదళ్',
    'ଶିରୋମଣି ଅକାଳୀ ଦଳ',
  ],
  'Indian Union Muslim League': [
    'इंडियन यूनियन मुस्लिम लीग',
    'ఇండియన్ యూనియన్ ముస్లిం లీగ్',
    'ଇଣ୍ଡିଆନ ୟୁନିଅନ ମୁସଲିମ ଲିଗ୍',
  ],
  'All India Majlis-e-Ittehadul Muslimeen': [
    'ऑल इंडिया मजलिस-ए-इत्तेहादुल मुस्लिमीन',
    'ఆల్ ఇండియా మజ్లిస్-ఎ-ఇత్తెహాదుల్ ముస్లిమీన్',
    'ଅଲ ଇଣ୍ଡିଆ ମଜଲିସ-ଏ-ଇତ୍ତେହାଦୁଲ ମୁସଲିମୀନ',
  ],
  'Independent': ['निर्दलीय', 'స్వతంత్ర', 'ସ୍ୱାଧୀନ'],
  // States and Union Territories.
  'Andhra Pradesh': ['आंध्र प्रदेश', 'ఆంధ్రప్రదేశ్', 'ଆନ୍ଧ୍ରପ୍ରଦେଶ'],
  'Arunachal Pradesh': ['अरुणाचल प्रदेश', 'అరుణాచల్ ప్రదేశ్', 'ଅରୁଣାଚଳ ପ୍ରଦେଶ'],
  'Assam': ['असम', 'అస్సాం', 'ଆସାମ'],
  'Bihar': ['बिहार', 'బీహార్', 'ବିହାର'],
  'Chhattisgarh': ['छत्तीसगढ़', 'ఛత్తీస్‌గఢ్', 'ଛତିଶଗଡ଼'],
  'Goa': ['गोवा', 'గోవా', 'ଗୋଆ'],
  'Gujarat': ['गुजरात', 'గుజరాత్', 'ଗୁଜରାଟ'],
  'Haryana': ['हरियाणा', 'హరియాణా', 'ହରିୟାଣା'],
  'Himachal Pradesh': ['हिमाचल प्रदेश', 'హిమాచల్ ప్రదేశ్', 'ହିମାଚଳ ପ୍ରଦେଶ'],
  'Jharkhand': ['झारखंड', 'జార్ఖండ్', 'ଝାଡ଼ଖଣ୍ଡ'],
  'Karnataka': ['कर्नाटक', 'కర్ణాటక', 'କର୍ଣ୍ଣାଟକ'],
  'Kerala': ['केरल', 'కేరళ', 'କେରଳ'],
  'Madhya Pradesh': ['मध्य प्रदेश', 'మధ్యప్రదేశ్', 'ମଧ୍ୟପ୍ରଦେଶ'],
  'Maharashtra': ['महाराष्ट्र', 'మహారాష్ట్ర', 'ମହାରାଷ୍ଟ୍ର'],
  'Manipur': ['मणिपुर', 'మణిపూర్', 'ମଣିପୁର'],
  'Meghalaya': ['मेघालय', 'మేఘాలయ', 'ମେଘାଳୟ'],
  'Mizoram': ['मिज़ोरम', 'మిజోరం', 'ମିଜୋରାମ'],
  'Nagaland': ['नागालैंड', 'నాగాలాండ్', 'ନାଗାଲାଣ୍ଡ'],
  'Odisha': ['ओडिशा', 'ఒడిశా', 'ଓଡ଼ିଶା'],
  'Punjab': ['पंजाब', 'పంజాబ్', 'ପଞ୍ଜାବ'],
  'Rajasthan': ['राजस्थान', 'రాజస్థాన్', 'ରାଜସ୍ଥାନ'],
  'Sikkim': ['सिक्किम', 'సిక్కిం', 'ସିକ୍କିମ'],
  'Tamil Nadu': ['तमिलनाडु', 'తమిళనాడు', 'ତାମିଲନାଡୁ'],
  'Telangana': ['तेलंगाना', 'తెలంగాణ', 'ତେଲେଙ୍ଗାନା'],
  'Tripura': ['त्रिपुरा', 'త్రిపుర', 'ତ୍ରିପୁରା'],
  'Uttar Pradesh': ['उत्तर प्रदेश', 'ఉత్తరప్రదేశ్', 'ଉତ୍ତରପ୍ରଦେଶ'],
  'Uttarakhand': ['उत्तराखंड', 'ఉత్తరాఖండ్', 'ଉତ୍ତରାଖଣ୍ଡ'],
  'West Bengal': ['पश्चिम बंगाल', 'పశ్చిమ బెంగాల్', 'ପଶ୍ଚିମବଙ୍ଗ'],
  'Andaman and Nicobar Islands': [
    'अंडमान और निकोबार द्वीपसमूह',
    'అండమాన్ నికోబార్ దీవులు',
    'ଆଣ୍ଡାମାନ ଓ ନିକୋବର ଦ୍ୱୀପପୁଞ୍ଜ',
  ],
  'Chandigarh': ['चंडीगढ़', 'చండీగఢ్', 'ଚଣ୍ଡୀଗଡ଼'],
  'Dadra and Nagar Haveli and Daman and Diu': [
    'दादरा और नगर हवेली और दमन और दीव',
    'దాద్రా నగర్ హవేలీ మరియు డామన్ డయ్యూ',
    'ଦାଦ୍ରା ଓ ନଗର ହାଭେଲି ଏବଂ ଦମନ ଓ ଦିଉ',
  ],
  'Daman and Diu': ['दमन और दीव', 'డామన్ డయ్యూ', 'ଦମନ ଓ ଦିଉ'],
  'Dadra and Nagar Haveli': [
    'दादरा और नगर हवेली',
    'దాద్రా నగర్ హవేలీ',
    'ଦାଦ୍ରା ଓ ନଗର ହାଭେଲି',
  ],
  'Delhi': ['दिल्ली', 'ఢిల్లీ', 'ଦିଲ୍ଲୀ'],
  'Jammu and Kashmir': ['जम्मू और कश्मीर', 'జమ్మూ కాశ్మీర్', 'ଜମ୍ମୁ ଓ କଶ୍ମୀର'],
  'Ladakh': ['लद्दाख', 'లద్దాఖ్', 'ଲଦ୍ଦାଖ'],
  'Lakshadweep': ['लक्षद्वीप', 'లక్షద్వీప్', 'ଲକ୍ଷଦ୍ୱୀପ'],
  'Puducherry': ['पुदुच्चेरी', 'పుదుచ్చేరి', 'ପୁଡୁଚେରୀ'],
};

/// Other spellings the data uses, mapped to the name above.
const Map<String, String> _aliases = {
  'nct of delhi': 'Delhi',
  'national capital territory of delhi': 'Delhi',
  'orissa': 'Odisha',
  'pondicherry': 'Puducherry',
  'jammu & kashmir': 'Jammu and Kashmir',
  'andaman & nicobar islands': 'Andaman and Nicobar Islands',
  'andaman and nicobar': 'Andaman and Nicobar Islands',
  'dadra & nagar haveli': 'Dadra and Nagar Haveli',
  'daman & diu': 'Daman and Diu',
  'uttaranchal': 'Uttarakhand',
};

/// The words of an election's name, longest first.
const List<(String, List<String>)> _electionWords = [
  ('Legislative Assembly', ['विधानसभा', 'శాసనసభ', 'ବିଧାନସଭା']),
  ('General Election', ['आम चुनाव', 'సార్వత్రిక ఎన్నికలు', 'ସାଧାରଣ ନିର୍ବାଚନ']),
  ('Lok Sabha', ['लोकसभा', 'లోక్‌సభ', 'ଲୋକସଭା']),
  ('Rajya Sabha', ['राज्यसभा', 'రాజ్యసభ', 'ରାଜ୍ୟସଭା']),
  ('Vidhan Sabha', ['विधानसभा', 'శాసనసభ', 'ବିଧାନସଭା']),
  ('By-election', ['उपचुनाव', 'ఉప ఎన్నిక', 'ଉପନିର୍ବାଚନ']),
  ('Election', ['चुनाव', 'ఎన్నికలు', 'ନିର୍ବାଚନ']),
];

int _index(String code) => switch (code) {
  'hi' => 0,
  'te' => 1,
  'or' => 2,
  _ => -1,
};

String? _lookup(String english, int i) {
  final key = english.trim();
  final direct = _names[key];
  if (direct != null) return direct[i];
  final alias = _aliases[key.toLowerCase()];
  if (alias != null) return _names[alias]![i];
  final lower = key.toLowerCase();
  for (final entry in _names.entries) {
    if (entry.key.toLowerCase() == lower) return entry.value[i];
  }
  return null;
}

/// [english], a person's, party's or state's name, in the reader's language;
/// as given where the language is English or there is no entry for it.
String localName(String english, {String? languageCode}) {
  final i = _index(languageCode ?? OnboardingStorage.languageCode);
  if (i < 0) return english;
  return _lookup(english, i) ?? english;
}

/// The kind of election an API record names ("LokSabha", "Assembly",
/// "ByElection"), in the reader's language; as given where it is none of
/// these.
String localElectionType(String type) {
  switch (type.toLowerCase().replaceAll(RegExp(r'[\s_-]'), '')) {
    case 'loksabha':
      return tr('Lok Sabha');
    case 'rajyasabha':
      return tr('Rajya Sabha');
    case 'byelection':
      return tr('By-election');
    case 'assembly':
    case 'vidhansabha':
    case 'legislativeassembly':
      return tr('Assembly');
    default:
      return type;
  }
}

/// An election's name ("Lok Sabha Election 1977", "Assam Legislative Assembly
/// Election 2026") with its words, and the state in it, in the reader's
/// language. The year stays as it is.
String localElectionName(String english, {String? languageCode}) {
  final i = _index(languageCode ?? OnboardingStorage.languageCode);
  if (i < 0) return english;
  var name = english;
  // The state first, whole, so its own words are not taken for an election's.
  for (final entry in _names.entries) {
    final state = entry.key;
    if (state.length > 3 && name.contains(state) && entry.value[i].isNotEmpty) {
      name = name.replaceAll(state, entry.value[i]);
    }
  }
  for (final (word, localised) in _electionWords) {
    name = name.replaceAll(RegExp(word, caseSensitive: false), localised[i]);
  }
  return name;
}

/// Turns an API role token into a readable label, e.g. "ParliamentaryLeader" →
/// "Parliamentary Leader", "NotableLeader" → "Notable Leader". Splits camelCase
/// word boundaries while leaving existing casing (and acronyms) intact.
String humanizeRole(String role) {
  final spaced = role
      .replaceAllMapped(RegExp(r'(?<=[a-z])(?=[A-Z])'), (_) => ' ')
      .trim();
  if (spaced.isEmpty) return role;
  return spaced[0].toUpperCase() + spaced.substring(1);
}

/// A party role ("President", "NotableLeader", "Founder and first President")
/// as the reader sees it: in their language for the roles parties name most,
/// readable English for the rest. The API keeps roles in English because the
/// leaders are ordered by them.
String localRole(String role) {
  final label = humanizeRole(role);
  return switch (label.toLowerCase()) {
    'president' => tr('President'),
    'national president' => tr('National President'),
    'working president' => tr('Working President'),
    'vice president' => tr('Vice President'),
    'founder' => tr('Founder'),
    'co-founder' => tr('Co-founder'),
    'founder-president' ||
    'founder and president' => tr('Founder and President'),
    'founding president' ||
    'first president' ||
    'founder and first president' => tr('First President'),
    'founding leader' || 'founding figure' => tr('Founding leader'),
    'founding member' => tr('Founding member'),
    'notable leader' => tr('Notable Leader'),
    'member' => tr('Member'),
    'general secretary' => tr('General Secretary'),
    'national general secretary' => tr('National General Secretary'),
    'founding general secretary' ||
    'first general secretary' => tr('First General Secretary'),
    'founder and general secretary' => tr('Founder and General Secretary'),
    'chairperson' || 'chairman' => tr('Chairperson'),
    'founder and chairperson' ||
    'founder and chairman' => tr('Founder and Chairperson'),
    'chief' || 'party chief' => tr('Party Chief'),
    'convener' || 'convenor' => tr('Convenor'),
    'national convener' || 'national convenor' => tr('National Convenor'),
    'parliamentary leader' => tr('Parliamentary Leader'),
    'lok sabha leader' => tr('Leader in the Lok Sabha'),
    'rajya sabha leader' => tr('Leader in the Rajya Sabha'),
    'prime minister' => tr('Prime Minister'),
    'chief minister' => tr('Chief Minister'),
    'treasurer' => tr('Treasurer'),
    'spokesperson' => tr('Spokesperson'),
    _ => label,
  };
}

/// A contest's result as the API records it ("Won", "RunnerUp",
/// "ForfeitedDeposit") in the reader's language.
String localResult(String result) => switch (result.toLowerCase()) {
  'pending' => tr('Result not recorded'),
  'won' => tr('Won'),
  'lost' => tr('Lost'),
  'runnerup' => tr('Runner-up'),
  'forfeiteddeposit' => tr('Forfeited deposit'),
  'disqualified' => tr('Disqualified'),
  _ => humanizeRole(result),
};

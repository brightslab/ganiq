/// Words people say or type for each unit and currency. The parser and the
/// Windows speech grammar both read these lists.
library;

/// Shows Whisper the style and the rarer words to expect.
const speechHint =
    'Unit and currency conversions. 5 kilometres to miles. 2 lakh rupees to '
    'dollars. 10 tola to grams. 1 bigha to acres. 3 guntha to square feet. '
    '5 feet 10 inches to centimetres. 1 crore rupees to dirhams. '
    'Half a kilo to pounds. 2 kanal to marla. Home loan. '
    '2.5 grams of gold. 22 karat gold 1 tola. 8 grams of silver.';

/// Dimension id used for money, which has no [UnitDimension].
const currencyDimension = 'currency';

/// Dimension id → unit id → names, singular first. Plurals and the
/// -re/-er spellings are added by [spellings].
const Map<String, Map<String, List<String>>> unitWords = {
  'length': {
    'mm': ['millimetre'],
    'cm': ['centimetre'],
    'm': ['metre'],
    'km': ['kilometre'],
    'in': ['inch', 'inches'],
    'ft': ['foot', 'feet'],
    'yd': ['yard'],
    'mi': ['mile'],
    'nmi': ['nautical mile'],
  },
  'area': {
    'sqm': ['square metre'],
    'sqft': ['square foot', 'square feet'],
    'sqyd': ['square yard', 'gaj'],
    'acre': ['acre'],
    'hectare': ['hectare'],
    'sqcm': ['square centimetre'],
    'sqin': ['square inch', 'square inches'],
    'sqkm': ['square kilometre'],
    'sqmi': ['square mile'],
    'guntha': ['guntha', 'gunta'],
    'cent': ['cent'],
    'ground': ['ground'],
    'bigha_up': ['bigha', 'up bigha', 'bihar bigha', 'rajasthan bigha'],
    'bigha_wb': ['bengal bigha', 'west bengal bigha'],
    'bigha_as': ['assam bigha'],
    'bigha_gj': ['gujarat bigha'],
    'biswa': ['biswa'],
    'katha_wb': ['katha', 'bengal katha', 'west bengal katha'],
    'katha_br': ['bihar katha'],
    'kanal': ['kanal'],
    'marla': ['marla'],
  },
  'volume': {
    'ml': ['millilitre'],
    'l': ['litre'],
    'm3': ['cubic metre'],
    'cm3': ['cubic centimetre'],
    'gal_us': ['gallon', 'us gallon'],
    'qt_us': ['quart'],
    'cup_us': ['cup'],
    'floz_us': ['fluid ounce', 'ounce'],
    'gal_uk': ['uk gallon', 'imperial gallon'],
    'pt_uk': ['pint'],
    'ft3': ['cubic foot', 'cubic feet'],
    'in3': ['cubic inch', 'cubic inches'],
  },
  'weight': {
    'mg': ['milligram'],
    'g': ['gram'],
    'kg': ['kilogram', 'kilo'],
    'quintal': ['quintal'],
    'tonne': ['tonne', 'ton', 'metric ton'],
    'oz': ['ounce'],
    'lb': ['pound'],
    'st': ['stone'],
    'tola': ['tola'],
    'ozt': ['troy ounce'],
    'sovereign': ['sovereign', 'pavan'],
    'carat': ['carat'],
    'masha': ['masha'],
    'ratti': ['ratti'],
  },
  'speed': {
    'kmh': ['kilometre per hour', 'kilometres per hour', 'kilometres an hour'],
    'mph': ['mile per hour', 'miles per hour', 'miles an hour'],
    'mps': ['metre per second', 'metres per second'],
    'fps': ['foot per second', 'feet per second'],
    'knot': ['knot'],
    'min_km': ['minute per kilometre', 'minutes per kilometre'],
    'min_mi': ['minute per mile', 'minutes per mile'],
    's_100m': ['seconds per hundred metres', 'seconds per 100 metres'],
  },
  'data': {
    'bit': ['bit'],
    'byte': ['byte'],
    'kb': ['kilobyte'],
    'mb': ['megabyte'],
    'gb': ['gigabyte'],
    'tb': ['terabyte'],
    'kib': ['kibibyte'],
    'mib': ['mebibyte'],
    'gib': ['gibibyte'],
    'tib': ['tebibyte'],
  },
  'temperature': {
    'c': ['celsius', 'degree celsius', 'degrees celsius', 'centigrade'],
    'f': ['fahrenheit', 'degree fahrenheit', 'degrees fahrenheit'],
    'k': ['kelvin'],
  },
};

/// Short forms that are typed, or that phones write when they hear the word.
const Map<String, Map<String, List<String>>> unitShortForms = {
  'length': {
    'km': ['kms'],
    'm': ['mtr'],
    'in': ['"'],
    'ft': ["'"],
  },
  'area': {
    'sqm': ['sqm', 'sq m', 'sq metre', 'm2'],
    'sqft': ['sqft', 'sq ft', 'sq feet', 'sq foot', 'ft2'],
    'sqyd': ['sqyd', 'sq yd', 'sq yard', 'yd2'],
    'sqcm': ['sqcm', 'sq cm', 'cm2'],
    'sqin': ['sqin', 'sq in', 'sq inch', 'in2'],
    'sqkm': ['sqkm', 'sq km', 'km2'],
    'sqmi': ['sqmi', 'sq mi', 'sq mile', 'mi2'],
    'bigha_up': ['biga', 'beegha', 'beega', 'bhiga'],
    'guntha': ['gunda', 'guntas'],
    'katha_wb': ['kattha', 'cottah'],
    'marla': ['marlah'],
    'kanal': ['canal'],
  },
  'volume': {
    'm3': ['cu m', 'm3'],
    'cm3': ['cc', 'cm3'],
    'gal_us': ['us gal'],
    'gal_uk': ['uk gal'],
    'pt_uk': ['pt'],
    'ft3': ['cu ft', 'cubic ft', 'ft3'],
    'in3': ['cu in', 'in3'],
  },
  'weight': {
    'g': ['gm', 'gms'],
    'kg': ['kgs'],
    'lb': ['lbs'],
    'tola': ['tolla', 'thola', 'tolah'],
  },
  'speed': {
    'kmh': ['kmph', 'kph', 'km per hour', 'km an hour'],
    'mps': ['mps'],
    'fps': ['fps', 'ft per second'],
    'min_km': ['minutes per km', 'min per km'],
    'min_mi': ['min per mile'],
  },
  'temperature': {
    'c': ['degree c', 'degrees c'],
    'f': ['degree f', 'degrees f'],
  },
};

/// Everyday names. A bare "dollar" or "rupee" means the first match here;
/// the answer always names the currency it used.
const Map<String, List<String>> currencyWords = {
  'USD': ['dollar', 'us dollar', 'american dollar'],
  'INR': ['rupee', 'indian rupee'],
  'EUR': ['euro'],
  'GBP': ['pound', 'british pound', 'pound sterling', 'pounds sterling'],
  'JPY': ['yen', 'japanese yen'],
  'AED': ['dirham', 'uae dirham', 'dubai dirham'],
  'AUD': ['australian dollar'],
  'BDT': ['taka', 'bangladeshi taka'],
  'BHD': ['bahraini dinar', 'bahrain dinar'],
  'BRL': ['brazilian real'],
  'CAD': ['canadian dollar'],
  'CHF': ['franc', 'swiss franc'],
  'CNY': ['yuan', 'chinese yuan', 'renminbi'],
  'CZK': ['czech koruna'],
  'DKK': ['danish krone'],
  'EGP': ['egyptian pound'],
  'HKD': ['hong kong dollar'],
  'HUF': ['forint', 'hungarian forint'],
  'IDR': ['rupiah', 'indonesian rupiah'],
  'ILS': ['shekel', 'israeli shekel'],
  'KES': ['kenyan shilling'],
  'KRW': ['won', 'korean won', 'south korean won'],
  'KWD': ['dinar', 'kuwaiti dinar', 'kuwait dinar'],
  'LKR': ['sri lankan rupee'],
  'MXN': ['peso', 'mexican peso'],
  'MYR': ['ringgit', 'malaysian ringgit'],
  'NGN': ['naira', 'nigerian naira'],
  'NOK': ['norwegian krone'],
  'NPR': ['nepalese rupee', 'nepali rupee'],
  'NZD': ['new zealand dollar'],
  'OMR': ['omani rial', 'oman rial'],
  'PHP': ['philippine peso'],
  'PKR': ['pakistani rupee', 'pakistan rupee'],
  'PLN': ['zloty', 'polish zloty'],
  'QAR': ['qatari riyal', 'qatar riyal'],
  'RUB': ['rouble', 'ruble', 'russian rouble', 'russian ruble'],
  'SAR': ['riyal', 'saudi riyal'],
  'SEK': ['swedish krona'],
  'SGD': ['singapore dollar'],
  'THB': ['baht', 'thai baht'],
  'TRY': ['lira', 'turkish lira'],
  'TWD': ['taiwan dollar'],
  'VND': ['dong', 'vietnamese dong'],
  'ZAR': ['rand', 'south african rand'],
};

const Map<String, String> currencySymbols = {
  r'$': 'usd',
  '₹': 'inr',
  '€': 'eur',
  '£': 'gbp',
  '¥': 'jpy',
};

/// [word] with its plural, in British and American spelling.
Set<String> spellings(String word) {
  final out = {word};
  if (!word.endsWith('s') &&
      !word.contains(' per ') &&
      !RegExp(r'(foot|feet|inch|celsius|fahrenheit)$').hasMatch(word)) {
    out.add('${word}s');
  }
  return {
    for (final w in out) ...[
      w,
      w
          .replaceAll(RegExp(r'metre'), 'meter')
          .replaceAll(RegExp(r'litre'), 'liter'),
    ],
  };
}

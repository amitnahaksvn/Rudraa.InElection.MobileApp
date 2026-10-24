import 'package:intl/intl.dart' show DateFormat;

/// A [DateFormat] for [pattern] that always writes English: "24 Oct 2026",
/// "Thursday", whatever language the reader has chosen.
///
/// Dates are shown in English in every language of the app. Left to the app's
/// default locale, a Hindi, Telugu or Odia reader got the month and weekday
/// names of their own language ("24 अक्तू० 2026"), which sat in the middle of
/// English layout and read differently from one screen to the next.
DateFormat englishDate(String pattern) => DateFormat(pattern, 'en_US');

/// [DateFormat.yMMMd] in English; see [englishDate].
DateFormat englishYearMonthDay() => DateFormat.yMMMd('en_US');
